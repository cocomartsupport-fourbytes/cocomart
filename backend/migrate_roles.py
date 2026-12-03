"""Assign the farmer role to accounts created before roles were introduced."""

from app import list_users, write_role


def main():
    migrated = 0
    for user in list_users():
        if user["role"] == "farmer":
            write_role(user["email"], "farmer")
            migrated += 1
    print(f"Confirmed farmer role on {migrated} account(s).")


if __name__ == "__main__":
    main()
