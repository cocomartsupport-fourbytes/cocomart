import unittest
from unittest.mock import patch

from app import app, auth_attempts


class RegistrationPasswordTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        auth_attempts.clear()

    def test_weak_passwords_never_create_account(self):
        weak = ["Short1!", "alllowercase123!", "ALLUPPERCASE123!",
                "NoNumbersHere!", "NoSymbolsHere123", "Valid But Space123!",
                "Aa1!" * 33]
        with patch("app.too_many_attempts", return_value=False), \
                patch("app.read_user") as read_user, patch("app.write_user") as write_user:
            for password in weak:
                with self.subTest(password=password):
                    response = self.client.post("/api/register", json={
                        "name": "Farmer", "email": "farmer@example.com",
                        "password": password, "role": "farmer"})
                    self.assertEqual(response.status_code, 400)
                    self.assertIn("12-128", response.json["error"])
            read_user.assert_not_called()
            write_user.assert_not_called()

    def test_strong_password_is_hashed_in_pending_challenge(self):
        with patch("app.read_user", return_value=None), patch("app.write_user") as write_user, \
                patch("app.read_otp_row", return_value=None), \
                patch("app.conditional_otp_put", return_value="revision") as put, \
                patch("app.claim_otp_rate", return_value=True), \
                patch("app.otp_secret_ready", return_value=True), \
                patch("app.send_otp_email"):
            response = self.client.post("/api/register", json={
                "name": "Farmer", "email": "farmer@example.com",
                "password": "StrongPassword123!", "role": "farmer"})
        self.assertEqual(response.status_code, 202)
        self.assertNotEqual(put.call_args.args[2]["password_hash"], "StrongPassword123!")
        write_user.assert_not_called()


if __name__ == "__main__":
    unittest.main()
