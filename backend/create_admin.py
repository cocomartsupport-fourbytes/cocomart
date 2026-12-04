"""Create or reset the local admin account without storing a plaintext password."""

import argparse
import uuid
from getpass import getpass

from app import (EMAIL_RE, PASSWORD_MESSAGE, read_user, strong_password,
                 write_account_fields, write_user)
from werkzeug.security import generate_password_hash


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--email", required=True, help="Email address for the administrator")
    parser.add_argument("--reset", action="store_true", help="Reset an existing admin password")
    args = parser.parse_args()
    email = args.email.strip().lower()
    if len(email) > 254 or not EMAIL_RE.fullmatch(email):
        raise SystemExit("Enter a valid administrator email address.")

    existing = read_user(email)
    if existing and (not args.reset or existing["role"] != "admin"):
        raise SystemExit("Account already exists. An existing non-admin account cannot be promoted here.")
    if not existing and args.reset:
        raise SystemExit("Admin account does not exist yet. Run without --reset.")

    password = getpass("Admin password: ")
    if not strong_password(password):
        raise SystemExit(PASSWORD_MESSAGE)
    password_hash = generate_password_hash(password)
    if existing:
        write_account_fields(email, {"password_hash": password_hash,
                                     "session_version": uuid.uuid4().hex})
    else:
        write_user("CocoMart Administrator", email, password_hash, role="admin")
    print(f"Admin account {'updated' if existing else 'created'}: {email}")


if __name__ == "__main__":
    main()
