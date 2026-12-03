import smtplib
import unittest
import uuid
from unittest.mock import patch

from app import app, signer, otp_row_key, otp_digest, claim_otp_rate, conditional_otp_put, decode_cells, send_otp_email


class EmailVerificationTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.user = {"name": "Ana", "email": "ana@example.com", "role": "farmer",
                     "verification_status": "unverified", "email_verified": False,
                     "email_verified_at": ""}
        self.rows = {}
        self.clock = 1_800_000_000
        self.sent_codes = []
        self.patches = [
            patch("app.read_user", side_effect=self.read_user),
            patch("app.read_otp_row", side_effect=self.read_row),
            patch("app.conditional_otp_put", side_effect=self.cas_row),
            patch("app.write_account_fields", side_effect=self.write_fields),
            patch("app.send_otp_email", side_effect=self.send),
            patch("app.otp_secret_ready", return_value=True),
            patch("app.OTP_HMAC_SECRET", "test-otp-hmac-secret-with-more-than-32-characters"),
            patch("app.claim_otp_rate", return_value=True),
            patch("app.time.time", side_effect=lambda: self.clock),
        ]
        for item in self.patches:
            item.start()
        self.addCleanup(lambda: [item.stop() for item in reversed(self.patches)])

    def read_user(self, email):
        return self.user if email == self.user["email"] else None

    def read_row(self, key):
        return dict(self.rows[key]) if key in self.rows else None

    def cas_row(self, key, revision, fields):
        old = self.rows.get(key, {})
        if old.get("revision", "") != revision:
            return None
        new_revision = uuid.uuid4().hex
        self.rows[key] = {**old, **{name: str(value) for name, value in fields.items()},
                          "revision": new_revision}
        return new_revision

    def write_fields(self, email, fields):
        self.assertEqual(email, self.user["email"])
        self.user.update(fields)
        self.user["email_verified"] = fields["email_verified"] == "true"

    def send(self, user, code):
        self.assertEqual(user["email"], self.user["email"])
        self.sent_codes.append(code)

    def headers(self):
        return {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}

    def request_code(self, route="request"):
        return self.client.post(f"/api/email-verification/{route}", json={}, headers=self.headers())

    def verify(self, code):
        return self.client.post("/api/email-verification/verify", json={"code": code}, headers=self.headers())

    def test_delivery_and_one_time_verification_persist_in_user_record(self):
        sent = self.request_code()
        self.assertEqual(sent.status_code, 202)
        self.assertEqual(len(self.sent_codes), 1)
        code = self.sent_codes[0]
        self.assertRegex(code, r"^[0-9]{6}$")
        row = self.rows[otp_row_key(self.user["email"])]
        self.assertNotIn(code, repr(row))
        self.assertEqual(row["digest"], otp_digest(self.user["email"], row["nonce"], code))
        confirmed = self.verify(code)
        self.assertEqual(confirmed.status_code, 200)
        self.assertTrue(self.user["email_verified"])
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["state"], "consumed")
        self.assertEqual(self.verify(code).status_code, 409)
        status = self.client.get("/api/email-verification/status", headers=self.headers())
        self.assertTrue(status.json["email_verified"])
        self.assertEqual(status.json["identity_verification_status"], "unverified")

    def test_wrong_codes_are_limited_to_five_and_then_blocked(self):
        self.request_code()
        wrong = "000000" if self.sent_codes[0] != "000000" else "999999"
        responses = [self.verify(wrong) for _ in range(5)]
        self.assertEqual([response.status_code for response in responses], [400, 400, 400, 400, 429])
        self.assertEqual(self.verify(self.sent_codes[0]).status_code, 410)
        self.assertFalse(self.user["email_verified"])

    def test_expired_code_and_resend_invalidate_old_code(self):
        self.request_code()
        old_code = self.sent_codes[0]
        self.assertEqual(self.request_code("resend").status_code, 429)
        self.clock += 61
        self.assertEqual(self.request_code("resend").status_code, 202)
        self.assertEqual(self.verify(old_code).status_code, 400)
        self.clock += 301
        self.assertEqual(self.verify(self.sent_codes[-1]).status_code, 410)
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["state"], "expired")

    def test_unauthorized_invalid_code_and_missing_configuration(self):
        self.assertEqual(self.client.post("/api/email-verification/request", json={}).status_code, 401)
        self.assertEqual(self.client.get("/api/email-verification/status").status_code, 401)
        self.assertEqual(self.verify("123").status_code, 400)
        with patch("app.otp_secret_ready", return_value=False):
            self.assertEqual(self.request_code().status_code, 503)

    def test_smtp_failure_invalidates_code_and_does_not_verify(self):
        with patch("app.send_otp_email", side_effect=smtplib.SMTPException("private detail")):
            response = self.request_code()
        self.assertEqual(response.status_code, 503)
        self.assertNotIn("private detail", response.get_data(as_text=True))
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["state"], "delivery_failed")
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["digest"], "")
        self.assertFalse(self.user["email_verified"])

    def test_smtp_authentication_failure_returns_safe_error(self):
        failure = smtplib.SMTPAuthenticationError(535, b"private authentication detail")
        with patch("app.send_otp_email", side_effect=failure):
            response = self.request_code()
        self.assertEqual(response.status_code, 503)
        self.assertNotIn("private authentication detail", response.get_data(as_text=True))
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["state"], "delivery_failed")

    def test_smtp_network_failure_invalidates_code(self):
        with patch("app.send_otp_email", side_effect=OSError("private network detail")):
            response = self.request_code()
        self.assertEqual(response.status_code, 503)
        self.assertNotIn("private network detail", response.get_data(as_text=True))
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["state"], "delivery_failed")
        self.assertEqual(self.rows[otp_row_key(self.user["email"])]["digest"], "")

    def test_rate_limit_and_legacy_account_defaults(self):
        self.user.pop("email_verified")
        status = self.client.get("/api/email-verification/status", headers=self.headers())
        self.assertFalse(status.json["email_verified"])
        with patch("app.claim_otp_rate", return_value=False):
            self.assertEqual(self.request_code().status_code, 429)

    def test_persisted_rate_counter_resets_after_window(self):
        self.assertTrue(claim_otp_rate("test-account", self.user["email"], 2, 60))
        self.assertTrue(claim_otp_rate("test-account", self.user["email"], 2, 60))
        self.assertFalse(claim_otp_rate("test-account", self.user["email"], 2, 60))
        self.clock += 61
        self.assertTrue(claim_otp_rate("test-account", self.user["email"], 2, 60))

    def test_hbase_compare_and_put_payload_uses_revision_check(self):
        with patch("app.requests.put") as put:
            put.return_value.status_code = 200
            revision = conditional_otp_put("otp-test", "old-revision", {"state": "consumed"})
        self.assertEqual(len(revision), 32)
        self.assertIn("?check=put", put.call_args.args[0])
        cells = decode_cells(put.call_args.kwargs["json"]["Row"][0]["Cell"])
        self.assertEqual(cells["data:revision"], "old-revision")
        self.assertEqual(cells["data:state"], "consumed")

    def test_another_account_cannot_redeem_code(self):
        self.request_code()
        code = self.sent_codes[0]
        second = {"name": "Ben", "email": "ben@example.com", "role": "buyer", "email_verified": False}
        with patch("app.read_user", return_value=second):
            response = self.client.post("/api/email-verification/verify", json={"code": code},
                                        headers={"Authorization": f"Bearer {signer.dumps(second['email'])}"})
        self.assertEqual(response.status_code, 410)
        self.assertFalse(self.user["email_verified"])

    def test_smtp_message_uses_starttls_and_plain_html_parts(self):
        settings = {"SMTP_HOST": "smtp.gmail.com", "SMTP_PORT": "587",
                    "SMTP_USER": "sender@gmail.com", "SMTP_PASS": "test-app-password",
                    "SMTP_FROM_NAME": "CocoMart", "SMTP_FROM_EMAIL": "sender@gmail.com"}
        with patch.dict("app.os.environ", settings), patch("app.smtplib.SMTP") as smtp:
            send_otp_email(self.user, "123456")
        connection = smtp.return_value.__enter__.return_value
        smtp.assert_called_once_with("smtp.gmail.com", 587, timeout=10)
        connection.starttls.assert_called_once()
        connection.login.assert_called_once_with("sender@gmail.com", "test-app-password")
        message = connection.send_message.call_args.args[0]
        self.assertEqual(message["To"], "ana@example.com")
        self.assertIn("123456", message.get_body(preferencelist=("plain",)).get_content())
        self.assertIn("123456", message.get_body(preferencelist=("html",)).get_content())


if __name__ == "__main__":
    unittest.main()
