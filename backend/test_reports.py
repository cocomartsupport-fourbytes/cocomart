import unittest
from unittest.mock import patch

from app import app, signer


class ReportTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        audit = patch("app.write_audit")
        audit.start()
        self.addCleanup(audit.stop)
        self.user = {"name": "Ana", "email": "ana@example.com", "role": "farmer"}
        self.admin = {"name": "Admin", "email": "admin@example.com", "role": "admin"}

    def headers(self, user):
        return {"Authorization": f"Bearer {signer.dumps(user['email'])}"}

    def test_report_requires_real_listing_and_description(self):
        body = {"listing_id": "a" * 32, "category": "misleading_price", "description": "The price in this listing appears false."}
        with patch("app.read_user", return_value=self.user), patch("app.read_listing", return_value=None), patch("app.write_report") as write:
            response = self.client.post("/api/reports", json=body, headers=self.headers(self.user))
        self.assertEqual(response.status_code, 404)
        write.assert_not_called()
        with patch("app.read_user", return_value=self.user), patch("app.read_listing", return_value={"owner_email": "other@example.com", "title": "Copra"}), patch("app.write_report") as write:
            response = self.client.post("/api/reports", json=body, headers=self.headers(self.user))
        self.assertEqual(response.status_code, 201)
        write.assert_called_once()

    def test_user_sees_only_own_report_without_admin_notes(self):
        reports = [{"id": "1", "reporter_email": self.user["email"], "admin_note": "private", "reported_email": "other@example.com"},
                   {"id": "2", "reporter_email": "someone@example.com", "admin_note": "private"}]
        with patch("app.read_user", return_value=self.user), patch("app.list_reports", return_value=reports):
            response = self.client.get("/api/reports/mine", headers=self.headers(self.user))
        self.assertEqual(len(response.json["reports"]), 1)
        self.assertNotIn("admin_note", response.json["reports"][0])
        self.assertNotIn("reported_email", response.json["reports"][0])

    def test_nonadmin_cannot_resolve(self):
        with patch("app.read_user", return_value=self.user), patch("app.write_report") as write:
            response = self.client.patch("/api/admin/reports/1", json={"status": "resolved", "note": "Reviewed"}, headers=self.headers(self.user))
        self.assertEqual(response.status_code, 403)
        write.assert_not_called()

    def test_admin_resolves_report_with_private_note(self):
        report = {"id": "abc", "status": "pending", "reporter_email": self.user["email"]}
        with patch("app.read_user", return_value=self.admin), patch("app.list_reports", return_value=[report]), patch("app.write_report") as write:
            response = self.client.patch("/api/admin/reports/abc", json={"status": "resolved", "note": "Checked listing details"}, headers=self.headers(self.admin))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(write.call_args.args[0]["admin_note"], "Checked listing details")


if __name__ == "__main__":
    unittest.main()
