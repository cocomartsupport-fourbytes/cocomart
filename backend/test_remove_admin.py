import unittest
from unittest.mock import patch

from remove_admin import check_admin_removal, remove_admin


class RemoveAdminTests(unittest.TestCase):
    old = {"email": "old@example.com", "role": "admin", "account_status": "active"}
    newer = {"email": "new@example.com", "role": "admin", "account_status": "active"}

    def test_refuses_to_remove_last_active_admin(self):
        with patch("remove_admin.read_user", return_value=self.old), \
                patch("remove_admin.list_users", return_value=[self.old]):
            with self.assertRaisesRegex(ValueError, "last active"):
                check_admin_removal(self.old["email"])

    def test_refuses_related_marketplace_records(self):
        with patch("remove_admin.read_user", return_value=self.old), \
                patch("remove_admin.list_users", return_value=[self.old, self.newer]), \
                patch("remove_admin.list_listings", return_value=[{"owner_email": self.old["email"]}]):
            with self.assertRaisesRegex(ValueError, "owns marketplace"):
                check_admin_removal(self.old["email"])

    def test_deletes_only_after_exact_confirmation(self):
        with patch("remove_admin.read_user", side_effect=[self.old, self.old, None]), \
                patch("remove_admin.list_users", return_value=[self.old, self.newer]), \
                patch("remove_admin.list_listings", return_value=[]), \
                patch("remove_admin.list_reports", return_value=[]), \
                patch("remove_admin.requests.delete") as delete:
            with self.assertRaisesRegex(ValueError, "Confirmation"):
                remove_admin(self.old["email"], "wrong@example.com")
            delete.assert_not_called()
            remove_admin(self.old["email"], self.old["email"])
            delete.assert_called_once()


if __name__ == "__main__":
    unittest.main()
