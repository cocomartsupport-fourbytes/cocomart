import unittest
from unittest.mock import patch

from werkzeug.security import generate_password_hash
from app import app, signer, social_onboarding_signer, verified_social_identity, claim_social_index


class SocialAuthTests(unittest.TestCase):
    def setUp(self):
        self.client = app.test_client()
        self.identity = {"email": "person@gmail.com", "subject": "google-sub-123",
                         "name": "Person", "email_verified": True}
        self.user = {"email": self.identity["email"], "name": "Person",
                     "role": "farmer", "account_status": "active",
                     "social_google_sub": self.identity["subject"],
                     "session_version": "0", "email_verified": True}
        self.token = "provider-token-placeholder-1234567890"
        self.pending = social_onboarding_signer.dumps({"provider": "google",
            "subject": self.identity["subject"], "email": self.identity["email"],
            "name": "Person", "email_verified": True})

    def body(self, **extra):
        return {"provider": "google", "token": self.token, **extra}

    def test_first_sign_in_returns_onboarding_without_account(self):
        with patch("app.verified_social_identity", return_value=(self.identity, None)), \
                patch("app.find_user_by_social", return_value=None), \
                patch("app.read_user", return_value=None), \
                patch("app.write_user") as write:
            missing = self.client.post("/api/social-auth", json=self.body())
        self.assertEqual(missing.status_code, 202)
        self.assertIn("onboarding_token", missing.json)
        self.assertNotIn("token", missing.json)
        write.assert_not_called()

    def test_completion_creates_passwordless_account_after_privacy_ack(self):
        with patch("app.find_user_by_social", return_value=None), \
                patch("app.claim_social_index", return_value=True), \
                patch("app.read_user", side_effect=[None, None, self.user]), \
                patch("app.write_user") as write:
            response = self.client.post("/api/social-register/complete", json={
                "onboarding_token": self.pending, "role": "farmer", "name": "Person",
                "email": "person@gmail.com", "privacy_accepted": True})
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["user"]["role"], "farmer")
        self.assertIn("token", response.json)
        self.assertEqual(write.call_args.args[2], "")
        self.assertEqual(write.call_args.kwargs["profile"]["social_google_sub"],
                         self.identity["subject"])

    def test_admin_and_missing_privacy_ack_cannot_complete(self):
        base = {"onboarding_token": self.pending, "email": "person@gmail.com",
                "name": "Person", "privacy_accepted": True}
        admin = self.client.post("/api/social-register/complete", json={**base, "role": "admin"})
        no_notice = self.client.post("/api/social-register/complete", json={
            **base, "role": "farmer", "privacy_accepted": False})
        self.assertEqual(admin.status_code, 400)
        self.assertEqual(no_notice.status_code, 400)

    def test_existing_email_cannot_be_auto_linked_or_reassigned(self):
        existing = {**self.user, "social_google_sub": ""}
        with patch("app.verified_social_identity", return_value=(self.identity, None)), \
                patch("app.find_user_by_social", return_value=None), \
                patch("app.read_user", return_value=existing), \
                patch("app.write_account_fields") as write:
            response = self.client.post("/api/social-auth", json=self.body())
        self.assertEqual(response.status_code, 409)
        write.assert_not_called()

    def test_link_requires_matching_email_and_authenticated_owner(self):
        headers = {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}
        wrong = {**self.identity, "email": "other@gmail.com"}
        existing = {**self.user, "social_google_sub": "",
                    "password_hash": generate_password_hash("real-password")}
        with patch("app.read_user", return_value=existing), \
                patch("app.verified_social_identity", return_value=(wrong, None)), \
                patch("app.write_account_fields") as write:
            mismatch = self.client.post("/api/me/social-link", json=self.body(), headers=headers)
        self.assertEqual(mismatch.status_code, 409)
        write.assert_not_called()
        with patch("app.read_user", return_value=existing), \
                patch("app.verified_social_identity", return_value=(self.identity, None)), \
                patch("app.find_user_by_social", return_value=None), \
                patch("app.claim_social_index", return_value=True), \
                patch("app.write_account_fields") as write:
            denied = self.client.post("/api/me/social-link", json=self.body(), headers=headers)
            linked = self.client.post("/api/me/social-link", json=self.body(password="real-password"), headers=headers)
        self.assertEqual(denied.status_code, 403)
        self.assertEqual(linked.status_code, 200)
        self.assertEqual(write.call_count, 1)
        self.assertEqual(write.call_args.args[1]["social_google_sub"], self.identity["subject"])

    def test_bad_provider_input_and_suspended_account_are_rejected(self):
        invalid = self.client.post("/api/social-auth", json={"provider": [], "token": self.token})
        self.assertEqual(invalid.status_code, 400)
        with patch("app.verified_social_identity", return_value=(self.identity, None)), \
                patch("app.find_user_by_social", return_value={**self.user, "account_status": "suspended"}):
            blocked = self.client.post("/api/social-auth", json=self.body())
        self.assertEqual(blocked.status_code, 403)

    def test_returning_user_is_found_by_provider_subject_even_if_email_changes(self):
        with patch("app.verified_social_identity", return_value=({**self.identity, "email": "new@gmail.com"}, None)), \
                patch("app.find_user_by_social", return_value=self.user):
            response = self.client.post("/api/social-auth", json=self.body())
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json["user"]["email"], "person@gmail.com")

    def test_social_only_account_cannot_unlink_final_method(self):
        headers = {"Authorization": f"Bearer {signer.dumps(self.user['email'])}"}
        with patch("app.read_user", return_value=self.user), \
                patch("app.write_account_fields") as write:
            response = self.client.post("/api/me/social-unlink", json={"provider": "google"}, headers=headers)
        self.assertEqual(response.status_code, 403)
        write.assert_not_called()

    def test_facebook_without_email_requires_otp_before_account_creation(self):
        pending = social_onboarding_signer.dumps({"provider": "facebook",
            "subject": "fb-123", "email": "", "name": "Person",
            "email_verified": False})
        with patch("app.read_user", return_value=None), \
                patch("app.find_user_by_social", return_value=None), \
                patch("app.otp_secret_ready", return_value=True), \
                patch("app.claim_otp_rate", return_value=True), \
                patch("app.read_otp_row", return_value={}), \
                patch("app.conditional_otp_put", return_value="rev"), \
                patch("app.send_otp_email") as send, \
                patch("app.write_user") as write:
            response = self.client.post("/api/social-register/complete", json={
                "onboarding_token": pending, "role": "buyer", "name": "Person",
                "email": "person@gmail.com", "privacy_accepted": True})
        self.assertEqual(response.status_code, 202)
        self.assertTrue(response.json["email_verification_required"])
        send.assert_called_once()
        write.assert_not_called()

    def test_hbase_identity_claim_rejects_another_accounts_provider_id(self):
        with patch("app.read_social_index", return_value={
                "email": "other@gmail.com", "revision": "old", "claimed_at": "0"}), \
                patch("app.read_user", return_value={
                    "email": "other@gmail.com", "social_google_sub": "google-sub-123"}), \
                patch("app.requests.put") as write:
            allowed = claim_social_index("google", "google-sub-123", "person@gmail.com")
        self.assertFalse(allowed)
        write.assert_not_called()

    def test_google_token_must_verify_for_configured_audience(self):
        with patch.dict("app.os.environ", {"GOOGLE_CLIENT_ID": "cocomart-client"}), \
                patch("app.google_id_token.verify_oauth2_token",
                      side_effect=ValueError("bad token")) as verify:
            identity, problem = verified_social_identity("google", self.token)
        self.assertIsNone(identity)
        self.assertIn("could not verify", problem)
        self.assertEqual(verify.call_args.args[2], "cocomart-client")

    def test_facebook_token_must_belong_to_configured_app(self):
        debug = {"data": {"is_valid": True, "app_id": "another-app", "user_id": "123"}}
        with patch.dict("app.os.environ", {"FACEBOOK_APP_ID": "cocomart-app",
                                           "FACEBOOK_APP_SECRET": "server-only-secret"}), \
                patch("app.requests.get") as get:
            get.return_value.json.return_value = debug
            identity, problem = verified_social_identity("facebook", self.token)
        self.assertIsNone(identity)
        self.assertIn("could not verify", problem)
        get.assert_called_once()


if __name__ == "__main__":
    unittest.main()
