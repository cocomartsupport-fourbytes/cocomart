import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from app import app


class RemoteWebTests(unittest.TestCase):
    def test_web_and_api_share_origin_with_refresh_fallback(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "index.html").write_text("<html>CocoMart app</html>", encoding="utf-8")
            (root / "main.dart.js").write_text("// bundle", encoding="utf-8")
            with patch("app.WEB_BUILD_DIR", root):
                client = app.test_client()
                for path in ("/", "/admin"):
                    response = client.get(path)
                    self.assertEqual(response.status_code, 200)
                    self.assertIn("CocoMart app", response.text)
                    response.close()
                response = client.get("/main.dart.js")
                self.assertEqual(response.text, "// bundle")
                response.close()
                self.assertEqual(client.get("/missing.js").status_code, 404)
                self.assertEqual(client.get("/api/not-a-route").status_code, 404)
                self.assertEqual(client.get("/api/health").status_code, 200)


if __name__ == "__main__":
    unittest.main()
