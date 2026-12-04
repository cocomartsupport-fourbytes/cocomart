"""Create the administrator audit table if it does not already exist."""

import requests

from app import HBASE_URL


def main():
    url = f"{HBASE_URL}/app_admin_audit/schema"
    headers = {"Accept": "application/json"}
    current = requests.get(url, headers=headers, timeout=10)
    if current.status_code == 200:
        families = {family["name"] for family in current.json().get("ColumnSchema", [])}
        if "data" not in families:
            raise SystemExit("app_admin_audit exists but lacks the data column family; inspect it manually.")
        print("app_admin_audit already exists with data family.")
        return
    if current.status_code != 404:
        current.raise_for_status()
    created = requests.put(url, headers=headers,
                           json={"name": "app_admin_audit", "ColumnSchema": [{"name": "data"}]},
                           timeout=15)
    created.raise_for_status()
    confirmed = requests.get(url, headers=headers, timeout=10)
    confirmed.raise_for_status()
    families = {family["name"] for family in confirmed.json().get("ColumnSchema", [])}
    if "data" not in families:
        raise SystemExit("Audit table creation was not confirmed; inspect the HBase schema.")
    print("Created app_admin_audit with data family.")


if __name__ == "__main__":
    main()
