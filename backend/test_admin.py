import unittest
from unittest.mock import patch

from app import app, signer, auth_attempts, write_role, decode_cells


class AdminApiTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        auth_attempts.clear()
        audit = patch("app.write_audit")
        audit.start()
        self.addCleanup(audit.stop)

    def test_admin_can_list_accounts_without_password_hashes(self):
        user = {"name": "Admin", "email": "copramart@gmail.com", "role": "admin"}
        account = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer"}
        token = signer.dumps(user["email"])
        with patch("app.read_user", return_value=user), patch("app.list_users", return_value=[account]):
            response = self.client.get("/api/admin/users", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json, {"users": [account]})
        self.assertNotIn("password_hash", response.get_data(as_text=True))

    def test_regular_user_and_anonymous_cannot_list_accounts(self):
        user = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer"}
        token = signer.dumps(user["email"])
        with patch("app.read_user", return_value=user):
            response = self.client.get("/api/admin/users", headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(response.status_code, 403)
        self.assertEqual(self.client.get("/api/admin/users").status_code, 401)

    def test_registration_does_not_accept_admin_role(self):
        with patch("app.read_user", return_value=None), patch("app.write_user") as write_user:
            response = self.client.post("/api/register", json={
                "name": "Farmer", "email": "farmer@example.com",
                "password": "StrongPassword123!", "role": "admin",
            })
        self.assertEqual(response.status_code, 400)
        write_user.assert_not_called()

    def test_buyer_registration_stores_buyer_role(self):
        with patch("app.read_user", return_value=None), patch("app.write_user") as write_user, \
                patch("app.read_otp_row", return_value=None), \
                patch("app.conditional_otp_put", return_value="revision") as put, \
                patch("app.claim_otp_rate", return_value=True), \
                patch("app.otp_secret_ready", return_value=True), \
                patch("app.send_otp_email"):
            response = self.client.post("/api/register", json={
                "name": "Buyer", "email": "buyer@example.com",
                "password": "StrongPassword123!", "role": "buyer",
            })
        self.assertEqual(response.status_code, 202)
        self.assertEqual(put.call_args.args[2]["role"], "buyer")
        write_user.assert_not_called()

    def test_admin_can_change_a_role(self):
        admin = {"name": "Admin", "email": "copramart@gmail.com", "role": "admin"}
        target = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer"}
        token = signer.dumps(admin["email"])
        with patch("app.read_user", side_effect=[admin, target]), patch("app.write_role") as write_role:
            response = self.client.patch("/api/admin/users/role",
                json={"email": target["email"], "role": "buyer"},
                headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(response.status_code, 200)
        write_role.assert_called_once_with(target["email"], "buyer")

    def test_admin_cannot_remove_own_role(self):
        admin = {"name": "Admin", "email": "copramart@gmail.com", "role": "admin"}
        token = signer.dumps(admin["email"])
        with patch("app.read_user", return_value=admin), patch("app.write_role") as write_role:
            response = self.client.patch("/api/admin/users/role",
                json={"email": admin["email"], "role": "farmer"},
                headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(response.status_code, 400)
        write_role.assert_not_called()

    def test_regular_user_cannot_change_roles(self):
        farmer = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer"}
        token = signer.dumps(farmer["email"])
        with patch("app.read_user", return_value=farmer), patch("app.write_role") as write_role:
            response = self.client.patch("/api/admin/users/role",
                json={"email": farmer["email"], "role": "admin"},
                headers={"Authorization": f"Bearer {token}"})
        self.assertEqual(response.status_code, 403)
        write_role.assert_not_called()

    def test_hauler_registration_and_password_hash(self):
        with patch("app.read_user", return_value=None), patch("app.write_user") as write_user, \
                patch("app.read_otp_row", return_value=None), \
                patch("app.conditional_otp_put", return_value="revision") as put, \
                patch("app.claim_otp_rate", return_value=True), \
                patch("app.otp_secret_ready", return_value=True), \
                patch("app.send_otp_email"):
            response = self.client.post("/api/register", json={
                "name": "Driver", "email": "driver@example.com", "password": "Long-password-123", "role": "hauler",
            })
        self.assertEqual(response.status_code, 202)
        self.assertNotEqual(put.call_args.args[2]["password_hash"], "Long-password-123")
        self.assertEqual(put.call_args.args[2]["role"], "hauler")
        write_user.assert_not_called()

    def test_suspended_account_cannot_use_existing_token(self):
        user = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer", "account_status": "suspended"}
        with patch("app.read_user", return_value=user):
            response = self.client.get("/api/me", headers={"Authorization": f"Bearer {signer.dumps(user['email'])}"})
        self.assertEqual(response.status_code, 403)

    def test_role_change_clears_prior_verification(self):
        with patch("app.requests.put") as put:
            put.return_value.raise_for_status.return_value = None
            write_role("farmer@example.com", "buyer")
        cells = decode_cells(put.call_args.kwargs["json"]["Row"][0]["Cell"])
        self.assertEqual(cells["account:role"], "buyer")
        self.assertEqual(cells["account:verification_status"], "unverified")

    def test_login_rate_limit(self):
        with patch("app.read_user", return_value=None):
            responses = [self.client.post("/api/login", json={"email": "blocked@example.com", "password": "wrong"}) for _ in range(11)]
        self.assertTrue(all(response.status_code == 401 for response in responses[:10]))
        self.assertEqual(responses[-1].status_code, 429)


if __name__ == "__main__":
    unittest.main()
