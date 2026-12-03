"""Read-only live smoke check for the local admin login and account list."""

from getpass import getpass

from app import app


def main():
    client = app.test_client()
    response = client.post("/api/login", json={
        "email": "copramart@gmail.com", "password": getpass("Admin password: "),
    })
    if response.status_code != 200:
        raise SystemExit(f"Admin login failed: HTTP {response.status_code}")
    headers = {"Authorization": f"Bearer {response.json['token']}"}
    me = client.get("/api/me", headers=headers)
    accounts = client.get("/api/admin/users", headers=headers)
    if me.status_code != 200 or me.json.get("role") != "admin":
        raise SystemExit(f"Admin identity check failed: HTTP {me.status_code}")
    if accounts.status_code != 200:
        raise SystemExit(f"Admin account list failed: HTTP {accounts.status_code}")
    if "password_hash" in accounts.get_data(as_text=True):
        raise SystemExit("Account list exposed a password hash")
    print(f"Admin login OK; {len(accounts.json['users'])} account(s) visible; no password hashes returned.")


if __name__ == "__main__":
    main()
