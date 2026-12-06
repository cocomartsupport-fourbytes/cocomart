import unittest
from unittest.mock import patch

from app import app, signer, validate_listing


class ListingApiTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.farmer = {"name": "Ana", "email": "ana@example.com", "role": "farmer"}
        self.buyer = {"name": "Ben", "email": "ben@example.com", "role": "buyer"}

    def headers(self, user):
        return {"Authorization": f"Bearer {signer.dumps(user['email'])}"}

    def test_product_requires_farmer_and_valid_quantity(self):
        body = {"type": "product", "title": "Copra", "quantity": "50",
                "unit": "kg", "price": "42", "location": "Barangay A"}
        with patch("app.read_user", return_value=self.buyer), patch("app.write_listing") as write:
            self.assertEqual(self.client.post("/api/listings", json=body, headers=self.headers(self.buyer)).status_code, 403)
            write.assert_not_called()
        with patch("app.read_user", return_value=self.farmer), patch("app.write_listing") as write:
            response = self.client.post("/api/listings", json=body, headers=self.headers(self.farmer))
            self.assertEqual(response.status_code, 201)
            self.assertEqual(response.json["listing"]["owner_email"], self.farmer["email"])
            write.assert_called_once()
        body["quantity"] = "-1"
        with patch("app.read_user", return_value=self.farmer):
            self.assertEqual(self.client.post("/api/listings", json=body, headers=self.headers(self.farmer)).status_code, 400)

    def test_only_owner_or_admin_can_change_listing(self):
        item = {"id": "abc", "type": "product", "owner_email": self.farmer["email"]}
        with patch("app.read_user", return_value=self.buyer), patch("app.read_listing", return_value=item), patch("app.write_listing") as write:
            self.assertEqual(self.client.patch("/api/listings/abc", json={}, headers=self.headers(self.buyer)).status_code, 403)
            write.assert_not_called()

    def test_owner_can_update_and_delete_listing(self):
        item = {"id": "a" * 32, "type": "product", "owner_email": self.farmer["email"], "owner_name": "Ana",
                "title": "Copra", "quantity": "10", "unit": "kg", "price": "40", "location": "Barangay A"}
        body = {"title": "Copra", "quantity": "20", "unit": "kg", "price": "45", "location": "Barangay A", "status": "reserved"}
        with patch("app.read_user", return_value=self.farmer), patch("app.read_listing", return_value=item.copy()), patch("app.write_listing") as write:
            response = self.client.patch("/api/listings/" + item["id"], json=body, headers=self.headers(self.farmer))
        self.assertEqual(response.status_code, 200)
        self.assertEqual(write.call_args.args[0]["status"], "reserved")
        with patch("app.read_user", return_value=self.farmer), patch("app.read_listing", return_value=item), patch("app.requests.delete") as delete:
            delete.return_value.raise_for_status.return_value = None
            response = self.client.delete("/api/listings/" + item["id"], headers=self.headers(self.farmer))
        self.assertEqual(response.status_code, 200)
        delete.assert_called_once()

    def test_buyer_and_hauler_can_edit_and_delete_only_own_listings(self):
        scenarios = [
            ({"name": "Buyer", "email": "buyer@example.com", "role": "buyer"},
             "demand", {"title": "Need copra", "quantity": "20", "unit": "kg",
                        "location": "Barangay A", "status": "open"}),
            ({"name": "Hauler", "email": "hauler@example.com", "role": "hauler"},
             "hauling", {"title": "Small truck", "capacity": "500",
                         "rate_basis": "trip", "rate": "200", "location": "Barangay A",
                         "status": "available"}),
        ]
        for user, kind, body in scenarios:
            with self.subTest(kind=kind):
                item = {"id": "b" * 32, "type": kind, "owner_email": user["email"],
                        "owner_name": user["name"], **body}
                updated = {**body, "title": "Updated listing"}
                with patch("app.read_user", return_value=user), \
                        patch("app.read_listing", return_value=item.copy()), \
                        patch("app.write_listing") as write:
                    response = self.client.patch("/api/listings/" + item["id"],
                                                 json=updated, headers=self.headers(user))
                self.assertEqual(response.status_code, 200)
                self.assertEqual(write.call_args.args[0]["title"], "Updated listing")
                with patch("app.read_user", return_value=self.farmer), \
                        patch("app.read_listing", return_value=item), \
                        patch("app.requests.delete") as delete:
                    denied = self.client.delete("/api/listings/" + item["id"],
                                                headers=self.headers(self.farmer))
                self.assertEqual(denied.status_code, 403)
                delete.assert_not_called()
                with patch("app.read_user", return_value=user), \
                        patch("app.read_listing", return_value=item), \
                        patch("app.requests.delete") as delete:
                    delete.return_value.raise_for_status.return_value = None
                    response = self.client.delete("/api/listings/" + item["id"],
                                                  headers=self.headers(user))
                self.assertEqual(response.status_code, 200)
                delete.assert_called_once()

    def test_browse_hides_other_users_email(self):
        item = {"id": "abc", "type": "product", "owner_email": self.farmer["email"], "owner_name": "Ana"}
        with patch("app.read_user", return_value=self.buyer), patch("app.list_listings", return_value=[item]), patch("app.list_users", return_value=[]):
            response = self.client.get("/api/listings?type=product", headers=self.headers(self.buyer))
        self.assertEqual(response.status_code, 200)
        self.assertNotIn("owner_email", response.json["listings"][0])
        self.assertFalse(response.json["listings"][0]["is_owner"])

    def test_sack_weight_validation(self):
        body = {"title": "Coconut", "quantity": "10", "unit": "sack",
                "price": "300", "location": "Barangay A", "sack_weight_kg": "0"}
        self.assertIsNotNone(validate_listing(body, "product")[1])
        body["sack_weight_kg"] = "45"
        self.assertIsNone(validate_listing(body, "product")[1])

    def test_edited_optional_fields_clear_old_hbase_cells(self):
        product = {"title": "Coconut", "quantity": "10", "unit": "kg", "price": "300", "location": "Barangay A", "sack_weight_kg": "45"}
        fields, problem = validate_listing(product, "product")
        self.assertIsNone(problem)
        self.assertEqual(fields["sack_weight_kg"], "")
        demand = {"title": "Copra", "quantity": "10", "unit": "kg", "location": "Barangay A", "price": ""}
        fields, problem = validate_listing(demand, "demand")
        self.assertIsNone(problem)
        self.assertEqual(fields["price"], "")

    def test_negotiable_hauling_rate_may_be_empty(self):
        hauling = {"title": "Truck", "capacity": "1000", "rate_basis": "negotiable", "rate": "", "location": "Barangay A"}
        fields, problem = validate_listing(hauling, "hauling")
        self.assertIsNone(problem)
        self.assertEqual(fields["rate"], "")

    def test_coordinates_are_paired_and_rounded(self):
        body = {"title": "Copra", "quantity": "50", "unit": "kg", "price": "42", "location": "Barangay A",
                "latitude": "12.345678", "longitude": "123.45678"}
        fields, problem = validate_listing(body, "product")
        self.assertIsNone(problem)
        self.assertEqual((fields["latitude"], fields["longitude"]), ("12.35", "123.46"))
        del body["longitude"]
        self.assertIsNotNone(validate_listing(body, "product")[1])


if __name__ == "__main__":
    unittest.main()
