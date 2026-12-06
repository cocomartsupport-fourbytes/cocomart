import io
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from PIL import Image

from app import app, signer, user_key


class ProfileTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.user = {"name": "Ana Farmer", "email": "ana@example.com", "role": "farmer",
                     "account_status": "active", "session_version": "0",
                     "verification_status": "unverified", "email_verified": True}
        self.headers = {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}

    def test_profile_update_cannot_change_privileges_or_another_account(self):
        with patch("app.read_user", return_value=self.user), patch("app.write_account_fields") as write:
            for body in ({"role": "admin"}, {"profile": {"verification_status": "verified"}},
                         {"profile": {"profile_photo": "fake.jpg"}},
                         {"profile": {"marketplace_latitude": "13.1"}},
                         {"profile": {"business_name": "Other role"}}):
                response = self.client.patch("/api/me", json=body, headers=self.headers)
                self.assertEqual(response.status_code, 400)
            response = self.client.patch("/api/me", json={"profile": {
                "first_name": "Ana", "last_name": "Farmer", "contact_number": "+639123456789",
                "contact_visibility": "private", "province": "Quezon"}}, headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(write.call_args.args[0], self.user["email"])
        self.assertEqual(write.call_args.args[1]["name"], "Ana Farmer")
        self.assertNotIn("role", write.call_args.args[1])

    def test_public_profile_respects_contact_visibility(self):
        target = {**self.user, "contact_number": "+639123456789", "contact_visibility": "private",
                  "bio": "I grow coconuts", "password_hash": "secret-hash"}
        with patch("app.read_user", return_value=self.user), patch("app.read_user_by_id", return_value=target):
            response = self.client.get(f"/api/profiles/{user_key(self.user['email'])}", headers=self.headers)
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["profile"]["bio"], "I grow coconuts")
        self.assertNotIn("contact_number", response.json["profile"])
        self.assertNotIn("password_hash", response.json)

    def test_photo_content_is_validated_and_reencoded(self):
        with tempfile.TemporaryDirectory() as temporary:
            with patch("app.read_user", return_value=self.user), \
                    patch("app.PROFILE_UPLOAD_DIR", Path(temporary)), \
                    patch("app.write_account_fields") as write:
                bad = self.client.post("/api/me/photos/avatar", data={"image": (
                    io.BytesIO(b"not an image"), "photo.jpg")}, headers=self.headers)
                self.assertEqual(bad.status_code, 400)
                write.assert_not_called()
                for kind in ("avatar", "cover"):
                    image = Image.new("RGB", (16, 16), "green")
                    contents = io.BytesIO()
                    image.save(contents, format="PNG")
                    contents.seek(0)
                    good = self.client.post(f"/api/me/photos/{kind}", data={"image": (
                        contents, "photo.png")}, headers=self.headers)
                    self.assertEqual(good.status_code, 200)
                    saved = Path(temporary) / good.json["photo"]
                    self.assertTrue(saved.is_file())
                    self.assertEqual(saved.read_bytes()[:3], b"\xff\xd8\xff")
                    self.assertEqual(write.call_args.args[0], self.user["email"])


if __name__ == "__main__":
    unittest.main()
