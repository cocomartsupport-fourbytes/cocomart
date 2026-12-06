import unittest
from unittest.mock import patch

from app import app, decode_cells, email_is_verified, encode, list_users, signer, write_audit


class AdminManagementTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.admin = {"name": "Administrator", "email": "admin@example.com", "role": "admin"}
        self.farmer = {"name": "Farmer", "email": "farmer@example.com", "role": "farmer",
                       "account_status": "active"}

    def headers(self, user):
        return {"Authorization": f"Bearer {signer.dumps(user['email'])}"}

    def test_suspension_requires_reason_and_records_action(self):
        with patch("app.read_user", side_effect=[self.admin, self.farmer]), \
                patch("app.write_account_fields") as write, patch("app.write_audit") as audit:
            missing = self.client.patch("/api/admin/users/status", json={
                "email": self.farmer["email"], "status": "suspended"}, headers=self.headers(self.admin))
        self.assertEqual(missing.status_code, 400)
        write.assert_not_called()
        audit.assert_not_called()
        with patch("app.read_user", side_effect=[self.admin, self.farmer]), \
                patch("app.write_account_fields") as write, patch("app.write_audit") as audit:
            changed = self.client.patch("/api/admin/users/status", json={
                "email": self.farmer["email"], "status": "suspended",
                "reason": "Repeated false listings"}, headers=self.headers(self.admin))
        self.assertEqual(changed.status_code, 200)
        self.assertEqual(write.call_args.args[0], self.farmer["email"])
        self.assertEqual(write.call_args.args[1]["account_status"], "suspended")
        self.assertTrue(write.call_args.args[1]["session_version"])
        self.assertEqual(audit.call_args.args[1:4], ("account_suspended", "user", self.farmer["email"]))

    def test_moderation_hides_listing_and_rejects_nonadmin(self):
        listing = {"id": "a" * 32, "type": "product", "owner_email": self.farmer["email"],
                   "title": "Copra", "status": "available"}
        path = f"/api/admin/listings/{listing['id']}/moderation"
        with patch("app.read_user", return_value=self.farmer), patch("app.write_listing") as write:
            denied = self.client.patch(path, json={"action": "deactivate", "reason": "False price"},
                                       headers=self.headers(self.farmer))
        self.assertEqual(denied.status_code, 403)
        write.assert_not_called()
        with patch("app.read_user", return_value=self.admin), patch("app.read_listing", return_value=listing.copy()), \
                patch("app.write_listing") as write, patch("app.write_audit") as audit:
            changed = self.client.patch(path, json={"action": "deactivate", "reason": "False price"},
                                        headers=self.headers(self.admin))
        self.assertEqual(changed.status_code, 200)
        self.assertEqual(write.call_args.args[0]["moderation_status"], "inactive")
        audit.assert_called_once()
        with patch("app.read_user", return_value={"name": "Buyer", "email": "buyer@example.com", "role": "buyer"}), \
                patch("app.list_listings", return_value=[write.call_args.args[0]]), \
                patch("app.list_users", return_value=[self.farmer]):
            browse = self.client.get("/api/listings", headers=self.headers({"email": "buyer@example.com"}))
        self.assertEqual(browse.json["listings"], [])

    def test_dashboard_counts_use_records_and_activity_is_admin_only(self):
        users = [
            {"name": "Admin", "email": self.admin["email"], "role": "admin", "account_status": "active",
             "email_verified": True, "verification_status": "unverified", "created_at": "2026-12-01T00:00:00Z"},
            {"name": "Farmer", "email": self.farmer["email"], "role": "farmer", "account_status": "suspended",
             "email_verified": False, "verification_status": "verified", "created_at": "2026-12-02T00:00:00Z"},
        ]
        listings = [{"type": "product", "status": "available"}, {"type": "demand", "status": "open"}]
        reports = [{"status": "pending", "category": "fake_account"}]
        with patch("app.read_user", return_value=self.admin), patch("app.list_users", return_value=users), \
                patch("app.list_listings", return_value=listings), patch("app.list_reports", return_value=reports):
            response = self.client.get("/api/admin/summary", headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["email_verified_accounts"], 1)
        self.assertEqual(response.json["identity_verified_accounts"], 1)
        self.assertEqual(response.json["open_buyer_demands"], 1)
        self.assertEqual(response.json["registration_by_month"], {"2026-12": 2})
        with patch("app.read_user", return_value=self.farmer), patch("app.list_audit") as audit:
            denied = self.client.get("/api/admin/activity", headers=self.headers(self.farmer))
        self.assertEqual(denied.status_code, 403)
        audit.assert_not_called()

    def test_hbase_email_status_and_legacy_account_defaults_reconcile(self):
        def row(email, role, extra):
            fields = {"account:name": email.split("@")[0], "account:email": email,
                      "account:role": role, **extra}
            return {"Cell": [{"column": encode(key), "$": encode(value), "timestamp": 10}
                             for key, value in fields.items()]}
        rows = [
            row("verified@example.com", "farmer", {"account:email_verified": "true",
                "account:email_verified_at": "2026-12-03T03:42:20Z",
                "account:account_status": "active", "account:created_at": "2026-12-03T00:00:00Z"}),
            row("legacy@example.com", "admin", {}),
            row("new@example.com", "buyer", {"account:email_verified": "false",
                "account:account_status": "active"}),
        ]
        with patch("app.requests.get") as get:
            get.return_value.status_code = 200
            get.return_value.json.return_value = {"Row": rows}
            users = list_users()
        self.assertEqual(sum(user["email_verified"] for user in users), 1)
        self.assertEqual(sum(user["account_status"] == "active" for user in users), 3)
        self.assertEqual(next(user for user in users if user["email_verified"])["email_verified_at"],
                         "2026-12-03T03:42:20Z")
        with patch("app.read_user", return_value=self.admin), patch("app.list_users", return_value=users), \
                patch("app.list_listings", return_value=[]), patch("app.list_reports", return_value=[]):
            summary = self.client.get("/api/admin/summary", headers=self.headers(self.admin))
        self.assertEqual(summary.json["total_users"], 3)
        self.assertEqual(summary.json["active_accounts"], 3)
        self.assertEqual(summary.json["email_verified_accounts"], 1)
        self.assertEqual(summary.json["undated_accounts"], 2)
        self.assertEqual(sum(summary.json["users_by_role"].values()), 3)

    def test_newest_hbase_cell_version_wins(self):
        values = decode_cells([
            {"column": encode("account:email_verified"), "$": encode("true"), "timestamp": 20},
            {"column": encode("account:email_verified"), "$": encode("false"), "timestamp": 10},
        ])
        self.assertEqual(values["account:email_verified"], "true")
        self.assertIsNone(email_is_verified({"account:email_verified": "corrupt"}))

    def test_verified_email_matches_profile_admin_list_and_detail(self):
        verified = {**self.farmer, "email_verified": True,
                    "email_verified_at": "2026-12-03T03:42:20Z", "verification_status": "unverified",
                    "created_at": ""}
        with patch("app.read_user", return_value=verified):
            profile = self.client.get("/api/me", headers=self.headers(verified))
        self.assertEqual(profile.status_code, 200)
        self.assertTrue(profile.json["email_verified"])
        with patch("app.read_user", return_value=self.admin), patch("app.list_users", return_value=[verified]):
            listed = self.client.get("/api/admin/users", headers=self.headers(self.admin))
        self.assertEqual(listed.status_code, 200)
        self.assertTrue(listed.json["users"][0]["email_verified"])
        self.assertEqual(listed.json["users"][0]["email_verified_at"], verified["email_verified_at"])
        with patch("app.read_user", side_effect=[self.admin, verified]), \
                patch("app.list_listings", return_value=[]), patch("app.list_reports", return_value=[]):
            detail = self.client.get("/api/admin/users/farmer@example.com", headers=self.headers(self.admin))
        self.assertEqual(detail.status_code, 200)
        self.assertTrue(detail.json["user"]["email_verified"])
        self.assertEqual(detail.json["user"]["email_verified_at"], verified["email_verified_at"])

    def test_audit_row_contains_action_without_credentials(self):
        with patch("app.requests.put") as put:
            put.return_value.raise_for_status.return_value = None
            write_audit(self.admin, "account_suspended", "user", self.farmer["email"], "False listings")
        cells = decode_cells(put.call_args.kwargs["json"]["Row"][0]["Cell"])
        self.assertEqual(cells["data:action"], "account_suspended")
        self.assertNotIn("password", repr(cells).lower())
        self.assertNotIn("token", repr(cells).lower())

    def test_admin_health_reports_real_dependency_state_without_secrets(self):
        with patch("app.read_user", return_value=self.farmer), patch("app.requests.get") as get:
            denied = self.client.get("/api/admin/health", headers=self.headers(self.farmer))
        self.assertEqual(denied.status_code, 403)
        get.assert_not_called()
        with patch("app.read_user", return_value=self.admin), patch("app.requests.get") as get, \
                patch("app.otp_secret_ready", return_value=False):
            get.return_value.raise_for_status.return_value = None
            response = self.client.get("/api/admin/health", headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["hbase"], "operational")
        self.assertEqual(response.json["email"], "unknown")
        self.assertEqual(get.call_count, 7)

    def test_user_detail_excludes_password_and_requires_admin(self):
        target = {**self.farmer, "password_hash": "private-hash", "email_verified": False,
                  "verification_status": "pending", "verification_note": "Farming activity",
                  "verification_reason": "", "created_at": "2026-12-03T00:00:00Z"}
        url = "/api/admin/users/farmer@example.com"
        with patch("app.read_user", return_value=self.farmer):
            denied = self.client.get(url, headers=self.headers(self.farmer))
        self.assertEqual(denied.status_code, 403)
        with patch("app.read_user", side_effect=[self.admin, target]), \
                patch("app.list_listings", return_value=[]), patch("app.list_reports", return_value=[]):
            response = self.client.get(url, headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["user"]["email"], target["email"])
        self.assertNotIn("password_hash", response.get_data(as_text=True))


if __name__ == "__main__":
    unittest.main()
