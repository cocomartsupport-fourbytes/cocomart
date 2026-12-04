import unittest
from unittest.mock import patch

from app import app, signer


class VerificationTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        audit = patch("app.write_audit")
        audit.start()
        self.addCleanup(audit.stop)
        self.farmer = {"name": "Ana", "email": "ana@example.com", "role": "farmer", "verification_status": "unverified"}
        self.admin = {"name": "Admin", "email": "admin@example.com", "role": "admin"}

    def headers(self, user):
        return {"Authorization": f"Bearer {signer.dumps(user['email'])}"}

    def test_user_can_submit_verification_note(self):
        with patch("app.read_user", return_value=self.farmer), patch("app.write_account_fields") as write:
            response = self.client.post("/api/verification", json={"note": "I grow coconuts in our barangay."}, headers=self.headers(self.farmer))
        self.assertEqual(response.status_code, 201)
        self.assertEqual(write.call_args.args[0], self.farmer["email"])

    def test_nonadmin_cannot_approve(self):
        with patch("app.read_user", return_value=self.farmer), patch("app.write_account_fields") as write:
            response = self.client.patch("/api/admin/verifications/ana@example.com", json={"decision": "verified"}, headers=self.headers(self.farmer))
        self.assertEqual(response.status_code, 403)
        write.assert_not_called()

    def test_rejection_requires_reason(self):
        with patch("app.read_user", side_effect=[self.admin, {**self.farmer, "verification_status": "pending"}]), patch("app.write_account_fields") as write:
            response = self.client.patch("/api/admin/verifications/ana@example.com", json={"decision": "rejected"}, headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 400)
        write.assert_not_called()

    def test_admin_approves_pending_request(self):
        with patch("app.read_user", side_effect=[self.admin, {**self.farmer, "verification_status": "pending"}]), patch("app.write_account_fields") as write:
            response = self.client.patch("/api/admin/verifications/ana@example.com", json={"decision": "verified"}, headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(write.call_args.args[1]["verification_status"], "verified")


if __name__ == "__main__":
    unittest.main()
