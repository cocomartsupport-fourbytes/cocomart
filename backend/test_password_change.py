import unittest
from unittest.mock import patch

from werkzeug.security import check_password_hash, generate_password_hash

from app import app, auth_attempts, signer


class PasswordChangeTests(unittest.TestCase):
    def setUp(self):
        auth_attempts.clear()
        self.client = app.test_client()
        self.user = {"name": "Administrator", "email": "admin@example.com", "role": "admin",
                     "password_hash": generate_password_hash("CurrentPassword123!"),
                     "account_status": "active", "session_version": "0"}
        self.patches = [
            patch("app.read_user", side_effect=lambda email: self.user if email == self.user["email"] else None),
            patch("app.write_account_fields", side_effect=self.user_update),
            patch("app.write_audit"),
        ]
        for item in self.patches:
            item.start()
        self.addCleanup(lambda: [item.stop() for item in reversed(self.patches)])

    def user_update(self, email, fields):
        self.assertEqual(email, self.user["email"])
        self.user.update(fields)

    def test_password_change_requires_current_and_strong_new_password_and_revokes_old_token(self):
        old_token = signer.dumps(self.user["email"])
        headers = {"Authorization": f"Bearer {old_token}"}
        wrong = self.client.post("/api/account/password", headers=headers, json={
            "current_password": "wrong", "new_password": "NewPassword123!"})
        self.assertEqual(wrong.status_code, 401)
        weak = self.client.post("/api/account/password", headers=headers, json={
            "current_password": "CurrentPassword123!", "new_password": "weak"})
        self.assertEqual(weak.status_code, 400)
        changed = self.client.post("/api/account/password", headers=headers, json={
            "current_password": "CurrentPassword123!", "new_password": "NewPassword123!"})
        self.assertEqual(changed.status_code, 200)
        self.assertTrue(check_password_hash(self.user["password_hash"], "NewPassword123!"))
        self.assertEqual(self.client.get("/api/me", headers=headers).status_code, 401)
        self.assertEqual(self.client.get("/api/me", headers={
            "Authorization": f"Bearer {changed.json['token']}"}).status_code, 200)


if __name__ == "__main__":
    unittest.main()
