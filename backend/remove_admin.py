"""Permanently remove a specific obsolete administrator after safety checks."""

import argparse

import requests

from app import (EMAIL_RE, list_listings, list_reports, list_users, read_user,
                 row_url)


def check_admin_removal(email):
    target = read_user(email)
    if target is None or target.get("role") != "admin":
        raise ValueError("That email is not an administrator account.")
    other_active_admins = [user for user in list_users()
                           if user["email"] != email and user["role"] == "admin"
                           and user["account_status"] == "active"]
    if not other_active_admins:
        raise ValueError("Cannot remove the last active administrator.")
    if any(item.get("owner_email") == email for item in list_listings()):
        raise ValueError("This administrator owns marketplace listings. Review them first.")
    if any(item.get("reported_email") == email or item.get("reporter_email") == email
           for item in list_reports()):
        raise ValueError("This administrator is linked to reports. Review them first.")


def remove_admin(email, typed_confirmation):
    check_admin_removal(email)
    if typed_confirmation != email:
        raise ValueError("Confirmation did not match. No account was removed.")
    response = requests.delete(row_url(email), timeout=5)
    response.raise_for_status()
    if read_user(email) is not None:
        raise RuntimeError("The delete request returned success but the account still exists.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--email", required=True, help="Exact email of the old admin")
    parser.add_argument("--permanent", action="store_true",
                        help="Permanently delete the account after confirmation")
    args = parser.parse_args()
    email = args.email.strip().lower()
    if len(email) > 254 or not EMAIL_RE.fullmatch(email):
        parser.error("Enter a valid email address.")
    try:
        check_admin_removal(email)
        if not args.permanent:
            print(f"Preflight passed for {email}. Add --permanent to delete it.")
            return
        typed = input(f"Type {email} to permanently delete this account: ").strip().lower()
        remove_admin(email, typed)
    except (ValueError, requests.RequestException, RuntimeError) as error:
        raise SystemExit(str(error)) from error
    print(f"Removed administrator account: {email}")


if __name__ == "__main__":
    main()
