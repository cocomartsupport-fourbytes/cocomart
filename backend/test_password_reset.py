import unittest
import uuid
from unittest.mock import patch

from werkzeug.security import check_password_hash, generate_password_hash

from app import app, auth_attempts, password_reset_row_key, signer


class PasswordResetTests(unittest.TestCase):
    def setUp(self):
        auth_attempts.clear()
        self.client = app.test_client()
        self.user = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer",
                     "password_hash": generate_password_hash("OriginalPassword123!"),
                     "account_status": "active", "session_version": "0"}
        self.rows = {}
        self.sent = []
        self.clock = 1_800_000_000
        patches = [
            patch("app.read_user", side_effect=lambda email: self.user if email == self.user["email"] else None),
            patch("app.read_otp_row", side_effect=lambda key: dict(self.rows[key]) if key in self.rows else None),
            patch("app.conditional_otp_put", side_effect=self.cas),
            patch("app.write_account_fields", side_effect=self.write_fields),
            patch("app.send_otp_email", side_effect=lambda user, code, purpose: self.sent.append((code, purpose))),
            patch("app.otp_secret_ready", return_value=True),
            patch("app.OTP_HMAC_SECRET", "test-reset-secret-more-than-32-characters"),
            patch("app.claim_otp_rate", return_value=True),
            patch("app.time.time", side_effect=lambda: self.clock),
            patch("app.write_audit"),
        ]
        for item in patches:
            item.start()
        self.addCleanup(lambda: [item.stop() for item in reversed(patches)])

    def cas(self, key, expected, fields):
        old = self.rows.get(key, {})
        if old.get("revision", "") != expected:
            return None
        revision = uuid.uuid4().hex
        self.rows[key] = {**old, **{name: str(value) for name, value in fields.items()},
                          "revision": revision}
        return revision

    def write_fields(self, email, fields):
        self.assertEqual(email, self.user["email"])
        self.user.update(fields)

    def request_code(self, email="farmer@example.com"):
        return self.client.post("/api/password-reset/request", json={"email": email})

    def confirm(self, code, password="NewStrongPassword123!"):
        return self.client.post("/api/password-reset/confirm", json={
            "email": self.user["email"], "code": code, "new_password": password})

    def test_unknown_email_has_same_response_but_no_code(self):
        known = self.request_code()
        self.assertEqual(known.status_code, 202)
        unknown = self.request_code("nobody@example.com")
        self.assertEqual(unknown.status_code, 202)
        self.assertEqual(known.json, unknown.json)
        self.assertEqual(len(self.sent), 1)
        self.assertEqual(self.sent[0][1], "password_reset")

    def test_one_time_reset_revokes_existing_session(self):
        old_token = signer.dumps({"email": self.user["email"], "v": "0"})
        self.assertEqual(self.request_code().status_code, 202)
        code = self.sent[0][0]
        row = self.rows[password_reset_row_key(self.user["email"])]
        self.assertNotIn(code, repr(row))
        self.assertEqual(self.confirm("000000" if code != "000000" else "999999").status_code, 400)
        self.assertEqual(self.confirm(code).status_code, 200)
        self.assertTrue(check_password_hash(self.user["password_hash"], "NewStrongPassword123!"))
        self.assertEqual(self.confirm(code).status_code, 400)
        self.assertEqual(self.client.get("/api/me", headers={
            "Authorization": f"Bearer {old_token}"}).status_code, 401)

    def test_expiry_and_weak_password_rejected(self):
        self.request_code()
        code = self.sent[0][0]
        self.assertEqual(self.confirm(code, "weak").status_code, 400)
        self.clock += 301
        self.assertEqual(self.confirm(code).status_code, 400)
        self.assertTrue(check_password_hash(self.user["password_hash"], "OriginalPassword123!"))

    def test_logout_invalidates_token(self):
        token = signer.dumps({"email": self.user["email"], "v": "0"})
        headers = {"Authorization": f"Bearer {token}"}
        self.assertEqual(self.client.post("/api/logout", headers=headers).status_code, 200)
        self.assertEqual(self.client.get("/api/me", headers=headers).status_code, 401)


if __name__ == "__main__":
    unittest.main()
