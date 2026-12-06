import unittest
from unittest.mock import patch

from app import app, signer, public_location, distance_km, user_key


class LocationTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.user = {"name": "Farmer", "email": "farmer@example.com",
                     "role": "farmer", "account_status": "active",
                     "session_version": "0", "email_verified": True}
        self.headers = {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}

    def test_public_coordinates_require_sharing_and_are_rounded(self):
        source = {"marketplace_latitude": "13.123456", "marketplace_longitude": "121.987654",
                  "location_visibility": "private", "location_type": "farm",
                  "location_description": "Potentially precise address"}
        self.assertIsNone(public_location(source))
        source["location_visibility"] = "approximate"
        self.assertEqual(public_location(source)["latitude"], 13.12)
        self.assertEqual(public_location(source)["longitude"], 121.99)
        self.assertEqual(public_location(source)["description"], "")
        source["location_visibility"] = "exact"
        self.assertEqual(public_location(source)["latitude"], 13.123456)
        self.assertEqual(public_location(source)["description"], "Potentially precise address")

    def test_exact_location_needs_explicit_confirmation_and_own_account(self):
        body = {"latitude": "13.123456", "longitude": "121.987654",
                "type": "pickup_point", "visibility": "exact"}
        with patch("app.read_user", return_value=self.user), \
                patch("app.write_account_fields") as write:
            self.assertEqual(self.client.put("/api/locations/me", json=body,
                                             headers=self.headers).status_code, 400)
            write.assert_not_called()
            body["confirm_exact"] = True
            response = self.client.put("/api/locations/me", json=body,
                                       headers=self.headers)
            private_farm = self.client.put("/api/locations/me", json={**body, "type": "farm"},
                                           headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(private_farm.status_code, 400)
        self.assertEqual(write.call_args.args[0], self.user["email"])
        self.assertEqual(write.call_args.args[1]["location_visibility"], "exact")

    def test_nearby_is_sorted_and_excludes_private_suspended_and_inactive(self):
        users = [
            {"email": "buyer@example.com", "name": "Coprahan", "role": "buyer",
             "account_status": "active", "verification_status": "verified",
             "marketplace_latitude": "13.00000", "marketplace_longitude": "122.00000",
             "location_visibility": "approximate", "location_type": "coprahan"},
            {"email": "farmer@example.com", "name": "Farmer", "role": "farmer",
             "account_status": "active", "verification_status": "unverified",
             "location_visibility": "private"},
            {"email": "hauler@example.com", "name": "Hauler", "role": "hauler",
             "account_status": "active", "verification_status": "verified",
             "marketplace_latitude": "13.04", "marketplace_longitude": "122.00",
             "location_visibility": "approximate", "location_type": "service_base",
             "service_areas": "Nearby towns"},
            {"email": "hidden@example.com", "name": "Hidden", "role": "buyer",
             "account_status": "active", "location_visibility": "private"},
            {"email": "suspended@example.com", "name": "Suspended", "role": "buyer",
             "account_status": "suspended", "location_visibility": "exact",
             "marketplace_latitude": "13", "marketplace_longitude": "122"},
        ]
        listings = [
            {"id": "product-1", "owner_email": "farmer@example.com", "type": "product",
             "status": "available", "moderation_status": "active", "title": "Copra",
             "latitude": "13.02", "longitude": "122.00"},
            {"id": "product-2", "owner_email": "farmer@example.com", "type": "product",
             "status": "sold", "moderation_status": "active", "title": "Sold",
             "latitude": "13.01", "longitude": "122.00"},
            {"id": "haul-1", "owner_email": "hauler@example.com", "type": "hauling",
             "status": "available", "moderation_status": "active", "title": "Truck",
             "rate": "200", "rate_basis": "trip", "capacity": "500"},
        ]
        with patch("app.read_user", return_value=self.user), \
                patch("app.list_location_users", return_value=users), \
                patch("app.list_listings", return_value=listings):
            response = self.client.post("/api/nearby", json={
                "latitude": "13", "longitude": "122", "radius_km": "10"},
                headers=self.headers)
            hauling = self.client.post("/api/nearby", json={
                "latitude": "13", "longitude": "122", "radius_km": "10",
                "category": "hauler"}, headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual([row["role"] for row in response.json["results"]],
                         ["buyer", "farmer", "hauler"])
        self.assertEqual(response.json["results"][2]["rate"], "200")
        self.assertEqual([row["role"] for row in hauling.json["results"]], ["hauler"])
        self.assertNotIn("marketplace_latitude", str(response.json))
        self.assertNotIn("email", str(response.json))

    def test_invalid_radius_and_distance(self):
        self.assertAlmostEqual(distance_km((0, 0), (0, 1)), 111.195, places=2)
        with patch("app.read_user", return_value=self.user):
            response = self.client.get("/api/nearby?latitude=13&longitude=122&radius_km=100",
                                       headers=self.headers)
        self.assertEqual(response.status_code, 400)

    def test_approximate_listing_never_uses_exact_account_description(self):
        seller = {"email": "seller@example.com", "name": "Seller", "role": "farmer",
                  "account_status": "active", "verification_status": "verified",
                  "location_visibility": "exact", "location_type": "pickup_point",
                  "marketplace_latitude": "13", "marketplace_longitude": "122",
                  "location_description": "Precise pickup address",
                  "profile_photo": "avatar.jpg"}
        listing = {"id": "product-1", "owner_email": seller["email"],
                   "type": "product", "status": "available", "title": "Copra",
                   "latitude": "13.01", "longitude": "122.01",
                   "location": "Barangay A", "updated_at": "2026-12-05T00:00:00Z"}
        with patch("app.read_user", return_value=self.user), \
                patch("app.list_location_users", return_value=[seller]), \
                patch("app.list_listings", return_value=[listing]):
            response = self.client.post("/api/nearby", json={
                "latitude": "13", "longitude": "122", "radius_km": "10"},
                headers=self.headers)
        self.assertEqual(response.status_code, 200)
        result = response.json["results"][0]
        self.assertEqual(result["visibility"], "approximate")
        self.assertEqual(result["location_description"], "Barangay A")
        self.assertNotIn("Precise pickup address", str(response.json))
        self.assertEqual(result["updated_at"], listing["updated_at"])

    def test_public_profile_never_returns_legacy_or_private_coordinates(self):
        target = {**self.user, "profile_latitude": "13.123456",
                  "profile_longitude": "121.987654",
                  "marketplace_latitude": "13.123456",
                  "marketplace_longitude": "121.987654",
                  "location_visibility": "private"}
        with patch("app.read_user", return_value=self.user), \
                patch("app.read_user_by_id", return_value=target):
            response = self.client.get(f"/api/profiles/{user_key(self.user['email'])}",
                                       headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertNotIn("profile_latitude", response.json["profile"])
        self.assertNotIn("marketplace_location", response.json["profile"])
        self.assertNotIn("13.123456", str(response.json))

    def test_admin_location_review_rejects_regular_user(self):
        with patch("app.read_user", return_value=self.user):
            response = self.client.get("/api/admin/locations", headers=self.headers)
        self.assertEqual(response.status_code, 403)

    def test_public_location_list_excludes_private_and_suspended(self):
        users = [
            {"email": "one@example.com", "name": "One", "role": "buyer",
             "account_status": "active", "verification_status": "unverified",
             "marketplace_latitude": "13.123456", "marketplace_longitude": "122.123456",
             "location_visibility": "approximate"},
            {"email": "two@example.com", "name": "Two", "role": "farmer",
             "account_status": "active", "location_visibility": "private"},
            {"email": "three@example.com", "name": "Three", "role": "buyer",
             "account_status": "suspended", "marketplace_latitude": "13",
             "marketplace_longitude": "122", "location_visibility": "exact"},
        ]
        with patch("app.read_user", return_value=self.user), \
                patch("app.list_location_users", return_value=users):
            response = self.client.get("/api/locations/public", headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["total"], 1)
        self.assertEqual(response.json["locations"][0]["location"]["latitude"], 13.12)


if __name__ == "__main__":
    unittest.main()
