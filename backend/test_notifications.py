import unittest
from unittest.mock import patch

from app import app, signer


class NotificationTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.user = {"name": "Ana", "email": "ana@example.com", "role": "farmer"}
        self.headers = {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}

    def test_notifications_require_login_and_return_only_recipient_rows(self):
        self.assertEqual(self.client.get("/api/notifications").status_code, 401)
        with patch("app.read_user", return_value=self.user), patch("app.requests.get") as get:
            get.return_value.status_code = 200
            from app import encode
            def row(email, item_id):
                return {"Cell": [
                    {"column": encode("data:recipient_email"), "$": encode(email)},
                    {"column": encode("data:id"), "$": encode(item_id)},
                    {"column": encode("data:title"), "$": encode("Update")},
                ]}
            get.return_value.json.return_value = {"Row": [row(self.user["email"], "mine"),
                                                          row("other@example.com", "private")]}
            response = self.client.get("/api/notifications", headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual([item["id"] for item in response.json["notifications"]], ["mine"])
        self.assertNotIn("recipient_email", response.json["notifications"][0])

    def test_notification_read_cannot_change_another_users_row(self):
        with patch("app.read_user", return_value=self.user), patch("app.requests.get") as get, \
                patch("app.requests.put") as put:
            from app import encode
            get.return_value.status_code = 200
            get.return_value.json.return_value = {"Row": [{"Cell": [
                {"column": encode("data:recipient_email"), "$": encode("other@example.com")}] }]}
            response = self.client.patch(f"/api/notifications/{'a' * 32}/read",
                                         json={}, headers=self.headers)
        self.assertEqual(response.status_code, 404)
        put.assert_not_called()

    def test_security_incident_enters_admin_report_queue(self):
        with patch("app.read_user", return_value=self.user), patch("app.write_report") as write, \
                patch("app.record_security_event"):
            response = self.client.post("/api/security/incidents",
                                        json={"description": "A suspicious sign in alert appeared."},
                                        headers=self.headers)
        self.assertEqual(response.status_code, 201)
        self.assertEqual(write.call_args.args[0]["report_type"], "security_incident")
        self.assertEqual(write.call_args.args[0]["status"], "pending")

    def test_unread_count_and_bulk_read_are_scoped_to_signed_in_user(self):
        items = [{"id": "a" * 32, "read": "false"},
                 {"id": "b" * 32, "read": "true"},
                 {"id": "c" * 32, "read": "false"}]
        with patch("app.read_user", return_value=self.user), \
                patch("app.list_notifications", return_value=items), \
                patch("app.mark_notification_read", return_value=True) as mark:
            response = self.client.get("/api/notifications", headers=self.headers)
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.json["unread_count"], 2)
            bulk = self.client.post("/api/notifications/read-all", headers=self.headers)
        self.assertEqual(bulk.status_code, 200)
        self.assertEqual(bulk.json["marked_read"], 2)
        self.assertEqual(mark.call_count, 2)
        self.assertEqual([call.args[1] for call in mark.call_args_list],
                         [self.user["email"], self.user["email"]])


if __name__ == "__main__":
    unittest.main()
