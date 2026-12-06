"""Create the CocoMart notification table without changing existing rows."""

import requests

from app import HBASE_URL


def main():
    url = f"{HBASE_URL}/app_notifications/schema"
    headers = {"Accept": "application/json"}
    current = requests.get(url, headers=headers, timeout=10)
    if current.status_code == 200:
        families = {family["name"] for family in current.json().get("ColumnSchema", [])}
        if "data" not in families:
            raise SystemExit("app_notifications lacks the data family; inspect manually.")
        print("app_notifications already exists with data family.")
        return
    if current.status_code != 404:
        current.raise_for_status()
    created = requests.put(url, headers=headers,
                           json={"name": "app_notifications", "ColumnSchema": [{"name": "data"}]},
                           timeout=15)
    created.raise_for_status()
    confirmed = requests.get(url, headers=headers, timeout=10)
    confirmed.raise_for_status()
    if "data" not in {family["name"] for family in confirmed.json().get("ColumnSchema", [])}:
        raise SystemExit("Notification table creation was not confirmed.")
    print("Created app_notifications with data family.")


if __name__ == "__main__":
    main()
