import smtplib
import unittest
import uuid
from unittest.mock import patch

from app import app, auth_attempts, registration_otp_row_key, DatabaseUnavailable


class RegistrationEmailTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        auth_attempts.clear()
        self.rows = {}
        self.users = {}
        self.sent = []
        self.clock = 1_800_000_000
        patches = [
            patch("app.read_user", side_effect=lambda email: self.users.get(email)),
            patch("app.write_user", side_effect=self.write_user),
            patch("app.read_otp_row", side_effect=lambda key: dict(self.rows[key]) if key in self.rows else None),
            patch("app.conditional_otp_put", side_effect=self.cas),
            patch("app.send_otp_email", side_effect=lambda user, code: self.sent.append(code)),
            patch("app.otp_secret_ready", return_value=True),
            patch("app.OTP_HMAC_SECRET", "test-registration-secret-more-than-32-characters"),
            patch("app.claim_otp_rate", return_value=True),
            patch("app.time.time", side_effect=lambda: self.clock),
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

    def write_user(self, name, email, password_hash, **fields):
        self.users[email] = {"name": name, "password_hash": password_hash, **fields}

    def register(self, email="farmer@example.com"):
        return self.client.post("/api/register", json={"name": "Farmer", "email": email,
            "password": "StrongPassword123!", "role": "farmer"})

    def verify(self, code, email="farmer@example.com"):
        return self.client.post("/api/register/verify", json={"email": email, "code": code})

    def test_account_exists_only_after_correct_emailed_code(self):
        self.assertEqual(self.register().status_code, 202)
        self.assertEqual(self.users, {})
        row = self.rows[registration_otp_row_key("farmer@example.com")]
        self.assertNotIn(self.sent[0], repr(row))
        self.assertNotIn("StrongPassword123!", repr(row))
        self.assertEqual(self.verify("000000" if self.sent[0] != "000000" else "999999").status_code, 400)
        self.assertEqual(self.users, {})
        self.assertEqual(self.verify(self.sent[0]).status_code, 201)
        self.assertTrue(self.users["farmer@example.com"]["email_verified"])
        self.assertEqual(self.users["farmer@example.com"]["role"], "farmer")
        self.assertEqual(self.verify(self.sent[0]).status_code, 410)

    def test_failed_delivery_never_creates_account(self):
        with patch("app.send_otp_email", side_effect=smtplib.SMTPException("failed")):
            response = self.register("missing@example.com")
        self.assertEqual(response.status_code, 503)
        self.assertEqual(self.users, {})
        self.assertEqual(self.rows[registration_otp_row_key("missing@example.com")]["state"], "delivery_failed")

    def test_expired_code_never_creates_account(self):
        self.assertEqual(self.register().status_code, 202)
        self.clock += 301
        self.assertEqual(self.verify(self.sent[0]).status_code, 410)
        self.assertEqual(self.users, {})

    def test_database_failure_does_not_burn_valid_code(self):
        self.assertEqual(self.register().status_code, 202)
        with patch("app.write_user", side_effect=DatabaseUnavailable):
            self.assertEqual(self.verify(self.sent[0]).status_code, 503)
        self.assertEqual(self.rows[registration_otp_row_key("farmer@example.com")]["state"],
                         "registration_pending")
        self.assertEqual(self.verify(self.sent[0]).status_code, 201)

    def test_role_profile_is_saved_only_after_email_verification(self):
        cases = [("farmer", "farm_name", "Green Grove", "farm"),
                 ("buyer", "business_name", "Town Trading", "coprahan"),
                 ("hauler", "service_name", "Local Hauling", "service_base")]
        for role, field, value, location_type in cases:
            email = f"{role}@example.com"
            response = self.client.post("/api/register", json={
                "name": "Temporary Name", "email": email,
                "password": "StrongPassword123!", "role": role,
                "profile": {"first_name": "Ava", "last_name": "Cruz",
                            "province": "Quezon", field: value},
                "location": {"latitude": "13.123456", "longitude": "121.987654",
                             "type": location_type, "visibility": "private"}})
            self.assertEqual(response.status_code, 202)
            self.assertNotIn(email, self.users)
            self.assertEqual(self.verify(self.sent[-1], email).status_code, 201)
            self.assertEqual(self.users[email]["name"], "Ava Cruz")
            self.assertEqual(self.users[email]["profile"][field], value)
            self.assertEqual(self.users[email]["profile"]["province"], "Quezon")
            self.assertEqual(self.users[email]["profile"]["location_visibility"], "private")


if __name__ == "__main__":
    unittest.main()
