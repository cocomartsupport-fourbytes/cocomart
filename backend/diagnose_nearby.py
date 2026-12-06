"""Print aggregate, read-only reasons why Explore Nearby may be empty."""

from collections import Counter

from app import list_listings, list_location_users, public_location, valid_point


def main():
    users = list_location_users()
    listings = list_listings()
    active = [user for user in users if user.get("account_status") == "active"]
    eligible = [item for item in listings
                if item.get("moderation_status", "active") == "active"
                and (item.get("type"), item.get("status")) in {
                    ("product", "available"), ("demand", "open"),
                    ("hauling", "available")
                }]
    print("Accounts:", len(users), "active:", len(active))
    print("Active shared account pins:", sum(public_location(user) is not None for user in active))
    print("Active accounts without a shared pin:", sum(public_location(user) is None for user in active))
    print("Eligible listings by type:", dict(Counter(item["type"] for item in eligible)))
    print("Eligible listings with coordinates:", sum(valid_point(item.get("latitude"),
                                                            item.get("longitude")) is not None
                                                     for item in eligible))
    print("Eligible listings whose owner is active:", sum(
        any(user["email"] == item.get("owner_email") for user in active)
        for item in eligible))


if __name__ == "__main__":
    main()
