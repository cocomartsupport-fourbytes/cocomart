"""Create or reset the local admin account without storing a plaintext password."""

import argparse
from getpass import getpass

from app import read_user, write_user
from werkzeug.security import generate_password_hash


ADMIN_EMAIL = "copramart@gmail.com"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--reset", action="store_true", help="Reset an existing admin password")
    args = parser.parse_args()

    existing = read_user(ADMIN_EMAIL)
    if existing and (not args.reset or existing["role"] != "admin"):
        raise SystemExit("Account already exists. An existing non-admin account cannot be promoted here.")
    if not existing and args.reset:
        raise SystemExit("Admin account does not exist yet. Run without --reset.")

    password = getpass("Admin password: ")
    if len(password) < 8:
        raise SystemExit("Password must have at least 8 characters.")
    write_user(existing["name"] if existing else "Copramart Admin", ADMIN_EMAIL,
               generate_password_hash(password), role="admin")
    print(f"Admin account {'updated' if existing else 'created'}: {ADMIN_EMAIL}")


if __name__ == "__main__":
    main()
