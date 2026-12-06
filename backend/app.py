"""Local Flask authentication API backed by HBase Stargate."""

import base64
import hashlib
import hmac
import html
import io
import json
import math
import os
from pathlib import Path
import re
import secrets
import smtplib
import ssl
import threading
import time
import uuid
import warnings
from collections import deque
from datetime import datetime, timezone
from email.message import EmailMessage
from email.utils import formataddr
from urllib.parse import quote

import requests
from google.auth.exceptions import GoogleAuthError
from google.auth.transport.requests import Request as GoogleAuthRequest
from google.oauth2 import id_token as google_id_token
from flask import Flask, jsonify, request, send_from_directory, make_response
from flask_cors import CORS
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer
from werkzeug.security import check_password_hash, generate_password_hash
from werkzeug.datastructures import MultiDict
from werkzeug.exceptions import NotFound
from PIL import Image, ImageOps, UnidentifiedImageError

try:
    from dotenv import load_dotenv

    load_dotenv()
except ImportError:
    pass


HBASE_URL = os.getenv("HBASE_REST_URL", "http://127.0.0.1:8080").rstrip("/")
WEB_BUILD_DIR = Path(os.getenv("COCOMART_WEB_DIR", Path(__file__).resolve().parents[1] / "build" / "web")).resolve()
PROFILE_UPLOAD_DIR = Path(__file__).resolve().parent / ".uploads" / "profiles"
SECRET_KEY = os.getenv("FLASK_SECRET_KEY", "")
if len(SECRET_KEY) < 32 or SECRET_KEY == "change-me" or SECRET_KEY.startswith("replace-"):
    raise RuntimeError("Set FLASK_SECRET_KEY to a long random value in backend/.env")

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 4 * 1024 * 1024


@app.before_request
def limit_json_body():
    if request.is_json and request.content_length and request.content_length > 64 * 1024:
        return error("Request is too large.", 413)
# Flutter chooses an ephemeral port when `flutter run` omits --web-port.
# Keep the default restricted to local browser origins; deployments can set
# an explicit comma-separated list with CORS_ORIGINS.
CORS_ORIGINS = [origin.strip() for origin in os.getenv("CORS_ORIGINS", "").split(",") if origin.strip()]
if not CORS_ORIGINS:
    CORS_ORIGINS = [r"^http://(?:localhost|127\.0\.0\.1):\d+$"]
CORS(app, resources={r"/api/*": {"origins": CORS_ORIGINS}})


@app.after_request
def security_headers(response):
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    response.headers["X-Frame-Options"] = "DENY"
    if request.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
    return response


signer = URLSafeTimedSerializer(SECRET_KEY, salt="copramart-auth-v1")
social_onboarding_signer = URLSafeTimedSerializer(SECRET_KEY, salt="copramart-social-onboarding-v1")
registration_lock = threading.Lock()
rate_limit_lock = threading.Lock()
auth_attempts = {}
EMAIL_RE = re.compile(r"^[^\s@]+@[^\s@]+\.[^\s@]+$")
PASSWORD_MESSAGE = "Use 12-128 characters with uppercase and lowercase letters, a number, a symbol, and no spaces."
PROFILE_LIMITS = {
    "first_name": 60, "middle_name": 60, "last_name": 60, "suffix": 20,
    "display_name": 80, "bio": 300, "contact_number": 25,
    "alternative_contact": 25, "preferred_language": 40,
    "province": 80, "municipality": 80, "barangay": 80,
    "profile_latitude": 24, "profile_longitude": 24,
    "farm_name": 100, "farm_description": 300, "products_produced": 200,
    "supply_capacity": 100, "cooperative": 100, "selling_arrangements": 160,
    "business_name": 100, "business_description": 300, "buyer_type": 60,
    "products_purchased": 200, "purchasing_preferences": 200,
    "service_name": 100, "service_description": 300, "vehicle_types": 120,
    "service_areas": 180, "operating_hours": 100, "capacity_note": 100,
    "preferred_contact_method": 30, "contact_visibility": 20,
    "notify_marketplace": 5, "notify_reports": 5,
    "profile_photo": 160, "cover_photo": 160,
    "marketplace_latitude": 24, "marketplace_longitude": 24,
    "location_visibility": 20, "location_type": 30,
    "location_description": 160, "location_source": 20,
    "location_accuracy": 30, "location_updated_at": 40,
}
PUBLIC_PROFILE_FIELDS = ("display_name", "bio", "province", "municipality",
                         "barangay",
                         "farm_name", "farm_description", "products_produced",
                         "business_name", "business_description", "buyer_type",
                         "service_name", "service_description", "vehicle_types",
                         "service_areas", "profile_photo", "cover_photo")
LOCATION_PROFILE_FIELDS = {"marketplace_latitude", "marketplace_longitude",
                           "location_visibility", "location_type", "location_description",
                           "location_source", "location_accuracy", "location_updated_at"}
PROFILE_LOCKED_FIELDS = {"profile_photo", "cover_photo"} | LOCATION_PROFILE_FIELDS
ROLE_PROFILE_FIELDS = {
    "farmer": {"farm_name", "farm_description", "products_produced", "supply_capacity", "cooperative", "selling_arrangements"},
    "buyer": {"business_name", "business_description", "buyer_type", "products_purchased", "purchasing_preferences"},
    "hauler": {"service_name", "service_description", "vehicle_types", "service_areas", "operating_hours", "capacity_note"},
    "admin": set(),
}
ALL_ROLE_PROFILE_FIELDS = set().union(*ROLE_PROFILE_FIELDS.values())


def strong_password(password):
    return (12 <= len(password) <= 128 and
            re.search(r"[a-z]", password) is not None and
            re.search(r"[A-Z]", password) is not None and
            re.search(r"[0-9]", password) is not None and
            re.search(r"[^A-Za-z0-9\s]", password) is not None and
            re.search(r"\s", password) is None)
TOKEN_MAX_AGE = 3600
ROLES = {"farmer", "buyer", "hauler", "admin"}
PUBLIC_ROLES = {"farmer", "buyer", "hauler"}
LISTING_ROLES = {"product": "farmer", "demand": "buyer", "hauling": "hauler"}
LISTING_STATUSES = {
    "product": {"available", "reserved", "sold"},
    "demand": {"open", "fulfilled", "closed"},
    "hauling": {"available", "unavailable"},
}
REPORT_CATEGORIES = {"fake_account", "suspicious_buyer", "misleading_price",
                     "incorrect_product", "incorrect_purchasing_requirements",
                     "false_transport", "incorrect_location", "inappropriate_listing",
                     "suspicious_activity", "general_feedback", "other"}
REQUIRED_TABLES = ("app_users", "app_listings", "app_reports", "app_email_otps",
                   "app_email_rate_limits", "app_admin_audit", "app_notifications")
OTP_TTL_SECONDS = 300
OTP_RESEND_SECONDS = 60
OTP_HMAC_SECRET = os.getenv("OTP_HMAC_SECRET", "")


class DatabaseUnavailable(Exception):
    pass


def encode(value):
    return base64.b64encode(value.encode("utf-8")).decode("ascii")


def user_key(email):
    return hashlib.sha256(email.encode("utf-8")).hexdigest()


def row_url(email):
    return f"{HBASE_URL}/app_users/{quote(user_key(email), safe='')}"


def decode_cells(cells):
    # Stargate may return multiple versions of a qualifier. Select the newest
    # version explicitly instead of relying on the order of the Cell array.
    latest = {}
    for cell in cells:
        column = base64.b64decode(cell["column"], validate=True).decode("utf-8")
        value = base64.b64decode(cell["$"], validate=True).decode("utf-8")
        stamp = int(cell.get("timestamp", 0))
        if column not in latest or stamp >= latest[column][0]:
            latest[column] = (stamp, value)
    return {column: value for column, (_, value) in latest.items()}


def account_status(values):
    status = values.get("account:account_status", "active").strip().lower()
    return status if status in {"active", "suspended"} else "unknown"


def email_is_verified(values):
    value = values.get("account:email_verified", "false").strip().lower()
    if value == "true":
        return True
    if value == "false":
        return False
    return None


def registration_month(value):
    if not value:
        return None
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return parsed.strftime("%Y-%m")


def account_role(values):
    role = values.get("account:role", "farmer")
    return role if role in ROLES else "farmer"


def profile_from_cells(values):
    return {field: values.get(f"account:{field}", "") for field in PROFILE_LIMITS}


def user_from_cells(values):
    return {
        "name": values["account:name"],
        "email": values["account:email"],
        "password_hash": values.get("account:password_hash", ""),
        "role": account_role(values),
        "verification_status": values.get("account:verification_status", "unverified"),
        "verification_note": values.get("account:verification_note", ""),
        "verification_reason": values.get("account:verification_reason", ""),
        "account_status": account_status(values),
        "email_verified": email_is_verified(values),
        "email_verified_at": values.get("account:email_verified_at", ""),
        "created_at": values.get("account:created_at", ""),
        "session_version": values.get("account:session_version", "0"),
        "social_google_sub": values.get("account:social_google_sub", ""),
        "social_facebook_id": values.get("account:social_facebook_id", ""),
        "social_google_linked_at": values.get("account:social_google_linked_at", ""),
        "social_facebook_linked_at": values.get("account:social_facebook_linked_at", ""),
        **profile_from_cells(values),
    }


def validate_profile_fields(data, *, registration=False, role=None):
    allowed = set(PROFILE_LIMITS) - PROFILE_LOCKED_FIELDS
    incoming = {key: value for key, value in data.items() if key in allowed}
    if role and any(key in ALL_ROLE_PROFILE_FIELDS - ROLE_PROFILE_FIELDS[role] for key in incoming):
        return None, "This profile field does not match your account type."
    if any(key in PROFILE_LOCKED_FIELDS for key in data):
        return None, "Photos and marketplace locations use separate controls."
    for key, value in incoming.items():
        if not isinstance(value, str) or len(value.strip()) > PROFILE_LIMITS[key]:
            return None, f"Enter a valid {key.replace('_', ' ')}."
        incoming[key] = value.strip()
    for key in ("notify_marketplace", "notify_reports"):
        if key in incoming and incoming[key] not in {"true", "false"}:
            return None, "Choose valid notification preferences."
    if "contact_visibility" in incoming and incoming["contact_visibility"] not in {"private", "public"}:
        return None, "Choose a valid contact visibility."
    if "preferred_contact_method" in incoming and incoming["preferred_contact_method"] not in {"", "phone", "email", "app"}:
        return None, "Choose a valid contact method."
    for key in ("contact_number", "alternative_contact"):
        if key in incoming and incoming[key] and not re.fullmatch(r"[+0-9() -]{7,25}", incoming[key]):
            return None, "Enter a valid contact number."
    for key, low, high in (("profile_latitude", -90, 90), ("profile_longitude", -180, 180)):
        if key in incoming and incoming[key]:
            try:
                number = float(incoming[key])
            except ValueError:
                return None, "Enter valid approximate map coordinates."
            if not math.isfinite(number) or not low <= number <= high:
                return None, "Enter valid approximate map coordinates."
    if registration and (not incoming.get("first_name") or not incoming.get("last_name")):
        return None, "Enter your first and last name."
    return incoming, None


LOCATION_TYPES = {
    "farmer": {"farm", "selling_point", "pickup_point"},
    "buyer": {"coprahan", "buying_station", "business"},
    "hauler": {"service_base", "contact_point"},
}


def valid_point(latitude, longitude):
    try:
        lat, lon = float(latitude), float(longitude)
    except (TypeError, ValueError):
        return None
    if not (math.isfinite(lat) and math.isfinite(lon) and -90 <= lat <= 90 and -180 <= lon <= 180):
        return None
    return lat, lon


def validate_marketplace_location(data, role):
    if role not in LOCATION_TYPES or not isinstance(data, dict):
        return None, "Choose a valid marketplace location."
    allowed = {"latitude", "longitude", "visibility", "type", "description",
               "source", "accuracy_m", "confirm_exact"}
    if set(data) - allowed:
        return None, "Choose valid location fields."
    point = valid_point(data.get("latitude"), data.get("longitude"))
    if point is None:
        return None, "Choose a valid latitude between -90 and 90."
    visibility = data.get("visibility", "private")
    if visibility not in {"private", "approximate", "exact"}:
        return None, "Choose private, approximate, or exact visibility."
    if visibility == "exact" and data.get("confirm_exact") is not True:
        return None, "Confirm that this is a public business or pickup point before sharing exact coordinates."
    location_type = data.get("type")
    if location_type not in LOCATION_TYPES[role]:
        return None, "Choose a location type for your account."
    if role == "farmer" and location_type == "farm" and visibility == "exact":
        return None, "Share a farm only as an approximate area. Use a public selling or pickup point for exact sharing."
    description = data.get("description", "")
    if not isinstance(description, str) or len(description.strip()) > 160:
        return None, "Enter a location description under 160 characters."
    source = data.get("source", "manual")
    if source not in {"manual", "device"}:
        return None, "Choose a valid location source."
    accuracy = data.get("accuracy_m", "")
    if accuracy != "":
        try:
            accuracy = float(accuracy)
            if not math.isfinite(accuracy) or not 0 <= accuracy <= 100000:
                raise ValueError
        except (TypeError, ValueError):
            return None, "Enter a valid location accuracy."
    return {
        "marketplace_latitude": f"{point[0]:.6f}",
        "marketplace_longitude": f"{point[1]:.6f}",
        "location_visibility": visibility, "location_type": location_type,
        "location_description": description.strip(), "location_source": source,
        "location_accuracy": str(accuracy),
        "location_updated_at": datetime.now(timezone.utc).isoformat(),
    }, None


def public_location(user):
    visibility = user.get("location_visibility", "private")
    if visibility not in {"approximate", "exact"}:
        return None
    point = valid_point(user.get("marketplace_latitude"), user.get("marketplace_longitude"))
    if point is None:
        return None
    decimals = 2 if visibility == "approximate" else 6
    return {"latitude": round(point[0], decimals), "longitude": round(point[1], decimals),
            "visibility": visibility, "type": user.get("location_type", ""),
            "description": user.get("location_description", "") if visibility == "exact" else ""}


def distance_km(first, second):
    lat1, lon1 = first
    lat2, lon2 = second
    dlat = math.radians(lat2 - lat1)
    dlon = math.radians(lon2 - lon1)
    a = math.sin(dlat / 2) ** 2 + math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(dlon / 2) ** 2
    return 6371.0 * 2 * math.atan2(math.sqrt(a), math.sqrt(max(0, 1 - a)))


def read_user(email):
    try:
        response = requests.get(row_url(email), headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        cells = response.json()["Row"][0]["Cell"]
        values = decode_cells(cells)
        return user_from_cells(values)
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def read_user_by_id(profile_id):
    try:
        response = requests.get(f"{HBASE_URL}/app_users/{profile_id}",
                                headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        return user_from_cells(decode_cells(response.json()["Row"][0]["Cell"]))
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def write_user(name, email, password_hash, role="farmer", *,
               email_verified=False, email_verified_at="", profile=None):
    cells = [
        {"column": encode(column), "$": encode(value)}
        for column, value in (
            ("account:name", name),
            ("account:email", email),
            ("account:password_hash", password_hash),
            ("account:role", role),
            ("account:verification_status", "unverified"),
            ("account:account_status", "active"),
            ("account:email_verified", "true" if email_verified else "false"),
            ("account:email_verified_at", email_verified_at),
            ("account:created_at", datetime.now(timezone.utc).isoformat()),
            ("account:session_version", "0"),
        )
    ]
    for key, value in (profile or {}).items():
        cells.append({"column": encode(f"account:{key}"), "$": encode(value)})
    payload = {"Row": [{"key": encode(user_key(email)), "Cell": cells}]}
    try:
        response = requests.put(
            row_url(email), json=payload,
            headers={"Accept": "application/json"}, timeout=5,
        )
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def write_role(email, role):
    payload = {"Row": [{"key": encode(user_key(email)), "Cell": [
        {"column": encode("account:role"), "$": encode(role)},
        {"column": encode("account:verification_status"), "$": encode("unverified")},
        {"column": encode("account:verification_note"), "$": encode("")},
        {"column": encode("account:verification_reason"), "$": encode("")},
        {"column": encode("account:session_version"), "$": encode(uuid.uuid4().hex)},
    ]}]}
    try:
        response = requests.put(row_url(email), json=payload,
                                headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def write_account_fields(email, fields):
    payload = {"Row": [{"key": encode(user_key(email)), "Cell": [
        {"column": encode(f"account:{key}"), "$": encode(value)} for key, value in fields.items()
    ]}]}
    try:
        response = requests.put(row_url(email), json=payload,
                                headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def otp_row_key(email):
    return f"otp-{user_key(email)}"


def registration_otp_row_key(email):
    return f"registration-{user_key(email)}"


def password_reset_row_key(email):
    return f"password-reset-{user_key(email)}"


def otp_row_url(row_key):
    table = "app_email_rate_limits" if row_key.startswith("rate-") else "app_email_otps"
    return f"{HBASE_URL}/{table}/{quote(row_key, safe='')}"


def read_otp_row(row_key):
    try:
        response = requests.get(otp_row_url(row_key), headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        values = decode_cells(response.json()["Row"][0]["Cell"])
        return {key.removeprefix("data:"): value for key, value in values.items() if key.startswith("data:")}
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def conditional_otp_put(row_key, expected_revision, fields):
    """Atomic compare-and-put. Empty expected value claims an absent HBase cell."""
    revision = uuid.uuid4().hex
    updates = {**fields, "revision": revision}
    cells = [{"column": encode(f"data:{key}"), "$": encode(str(value))}
             for key, value in updates.items()]
    cells.append({"column": encode("data:revision"), "$": encode(expected_revision)})
    payload = {"Row": [{"key": encode(row_key), "Cell": cells}]}
    try:
        response = requests.put(f"{otp_row_url(row_key)}/?check=put", json=payload,
                                headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 304:
            return None
        response.raise_for_status()
        return revision
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def otp_secret_ready():
    if len(OTP_HMAC_SECRET) < 32 or OTP_HMAC_SECRET.startswith("replace-"):
        return False
    if not all(os.getenv(key, "").strip() for key in
               ("SMTP_HOST", "SMTP_PORT", "SMTP_USER", "SMTP_PASS", "SMTP_FROM_NAME", "SMTP_FROM_EMAIL")):
        return False
    if os.environ["SMTP_PASS"].startswith("replace-") or os.environ["SMTP_USER"].startswith("your-"):
        return False
    try:
        return 1 <= int(os.environ["SMTP_PORT"]) <= 65535 and bool(EMAIL_RE.fullmatch(os.environ["SMTP_FROM_EMAIL"].strip()))
    except ValueError:
        return False


def otp_digest(email, nonce, code):
    message = f"{user_key(email)}:{email}:{nonce}:{code}".encode("utf-8")
    return hmac.new(OTP_HMAC_SECRET.encode("utf-8"), message, hashlib.sha256).hexdigest()


def rate_row_key(scope, identifier):
    digest = hmac.new(OTP_HMAC_SECRET.encode("utf-8"),
                      f"{scope}:{identifier}".encode("utf-8"), hashlib.sha256).hexdigest()
    return f"rate-{digest}"


def claim_otp_rate(scope, identifier, limit, window_seconds):
    """Persisted per-account/per-IP limit shared by all Flask workers."""
    row_key = rate_row_key(scope, identifier)
    for _ in range(10):
        row = read_otp_row(row_key) or {}
        now = int(time.time())
        started = int(row.get("window_started", "0") or "0")
        count = int(row.get("count", "0") or "0")
        if now >= started + window_seconds:
            started, count = now, 0
        if count >= limit:
            return False
        if conditional_otp_put(row_key, row.get("revision", ""),
                               {"window_started": started, "count": count + 1}):
            return True
    raise DatabaseUnavailable("OTP rate limit contention")


def send_otp_email(user, code, purpose="verification"):
    host = os.environ["SMTP_HOST"].strip()
    port = int(os.environ["SMTP_PORT"])
    sender = os.environ["SMTP_FROM_EMAIL"].strip()
    message = EmailMessage()
    reset = purpose == "password_reset"
    title = "Reset your CocoMart password" if reset else "Verify your email address"
    message["Subject"] = f"CocoMart — {title}"
    message["From"] = formataddr((os.environ["SMTP_FROM_NAME"].strip(), sender))
    message["To"] = user["email"]
    message.set_content(
        f"Hello {user['name']},\n\nYour CocoMart {('password reset' if reset else 'email verification')} code is {code}. "
        "It expires in 5 minutes. If you did not request this, ignore this message.\n\n"
        "Connect • Compare • Trade\nCocoMart automated message"
    )
    name = html.escape(user["name"])
    message.add_alternative(f"""<!doctype html><html><body style="margin:0;background:#f4f9f5;font-family:Arial,sans-serif;color:#14231a">
      <div style="max-width:540px;margin:24px auto;background:#fff;border-radius:20px;overflow:hidden">
        <div style="background:linear-gradient(120deg,#064e3b,#16a34a);padding:28px;color:#fff">
          <div style="font-size:28px;font-weight:800">CocoMart</div>
          <div>Connect • Compare • Trade</div>
        </div><div style="padding:30px"><h1 style="font-size:23px">Verify your email address</h1>
        <p>Hello {name},</p><p>Enter this code in CocoMart to {('reset your password' if reset else 'confirm your email')}:</p>
        <div style="font-size:36px;letter-spacing:9px;font-weight:800;color:#064e3b;text-align:center;padding:20px;background:#dcfce7;border-radius:14px">{code}</div>
        <p>This code expires in 5 minutes. If you did not request it, you can ignore this email.</p></div>
        <div style="padding:18px 30px;background:#eaf3ec;font-size:12px">This is an automated CocoMart email. Please do not reply.</div>
      </div></body></html>""", subtype="html")
    with smtplib.SMTP(host, port, timeout=10) as smtp:
        smtp.ehlo()
        smtp.starttls(context=ssl.create_default_context())
        smtp.ehlo()
        smtp.login(os.environ["SMTP_USER"].strip(), os.environ["SMTP_PASS"])
        smtp.send_message(message)


def list_users():
    try:
        response = requests.get(
            f"{HBASE_URL}/app_users/*", headers={"Accept": "application/json"}, timeout=10,
        )
        if response.status_code == 404:
            return []
        response.raise_for_status()
        users = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            if "account:email" in values:
                users.append({
                    "name": values.get("account:name", ""),
                    "email": values["account:email"],
                    "role": account_role(values),
                    "verification_status": values.get("account:verification_status", "unverified"),
                    "verification_note": values.get("account:verification_note", ""),
                    "verification_reason": values.get("account:verification_reason", ""),
                    "account_status": account_status(values),
                    "email_verified": email_is_verified(values),
                    "email_verified_at": values.get("account:email_verified_at", ""),
                    "created_at": values.get("account:created_at", ""),
                    "id": user_key(values["account:email"]),
                })
        return sorted(users, key=lambda user: user["email"])
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def list_location_users():
    """Internal scan only; never return these private account rows directly."""
    try:
        response = requests.get(f"{HBASE_URL}/app_users/*",
                                headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return []
        response.raise_for_status()
        users = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            if "account:email" not in values:
                continue
            users.append({"name": values.get("account:name", ""),
                          "email": values["account:email"], "role": account_role(values),
                          "account_status": account_status(values),
                          "verification_status": values.get("account:verification_status", "unverified"),
                          **profile_from_cells(values)})
        return users
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def listing_url(listing_id):
    return f"{HBASE_URL}/app_listings/{quote(listing_id, safe='')}"


def read_listing(listing_id):
    try:
        response = requests.get(listing_url(listing_id), headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        values = decode_cells(response.json()["Row"][0]["Cell"])
        return {key.removeprefix("data:"): value for key, value in values.items() if key.startswith("data:")}
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def list_listings(kind=None):
    try:
        response = requests.get(f"{HBASE_URL}/app_listings/*", headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return []
        response.raise_for_status()
        items = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            item = {key.removeprefix("data:"): value for key, value in values.items() if key.startswith("data:")}
            if item.get("type") in LISTING_ROLES and (kind is None or item["type"] == kind):
                items.append(item)
        return sorted(items, key=lambda item: item.get("updated_at", ""), reverse=True)
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def write_listing(item):
    cells = [{"column": encode(f"data:{key}"), "$": encode(str(value))} for key, value in item.items()]
    payload = {"Row": [{"key": encode(item["id"]), "Cell": cells}]}
    try:
        response = requests.put(listing_url(item["id"]), json=payload,
                                 headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def report_url(report_id):
    return f"{HBASE_URL}/app_reports/{quote(report_id, safe='')}"


def write_report(item):
    payload = {"Row": [{"key": encode(item["id"]), "Cell": [
        {"column": encode(f"data:{key}"), "$": encode(str(value))} for key, value in item.items()
    ]}]}
    try:
        response = requests.put(report_url(item["id"]), json=payload,
                                headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def list_reports():
    try:
        response = requests.get(f"{HBASE_URL}/app_reports/*", headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return []
        response.raise_for_status()
        reports = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            reports.append({key.removeprefix("data:"): value for key, value in values.items() if key.startswith("data:")})
        return sorted(reports, key=lambda item: item.get("created_at", ""), reverse=True)
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def notification_url(notification_id):
    return f"{HBASE_URL}/app_notifications/{quote(notification_id, safe='')}"


def write_notification(email, title, message, category):
    """Keep notification content short and free of credentials or private notes."""
    item = {"id": uuid.uuid4().hex, "recipient_email": email,
            "title": title, "message": message, "category": category,
            "created_at": datetime.now(timezone.utc).isoformat(), "read": "false"}
    payload = {"Row": [{"key": encode(item["id"]), "Cell": [
        {"column": encode(f"data:{key}"), "$": encode(str(value))}
        for key, value in item.items()]}]}
    try:
        response = requests.put(notification_url(item["id"]), json=payload,
                                headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def list_notifications(email):
    try:
        response = requests.get(f"{HBASE_URL}/app_notifications/*",
                                headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return []
        response.raise_for_status()
        items = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            item = {key.removeprefix("data:"): value for key, value in values.items()
                    if key.startswith("data:")}
            if item.get("recipient_email") == email:
                item.pop("recipient_email", None)
                items.append(item)
        return sorted(items, key=lambda item: item.get("created_at", ""), reverse=True)
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def mark_notification_read(notification_id, email):
    try:
        response = requests.get(notification_url(notification_id),
                                headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return False
        response.raise_for_status()
        values = decode_cells(response.json()["Row"][0]["Cell"])
        if values.get("data:recipient_email") != email:
            return False
        payload = {"Row": [{"key": encode(notification_id), "Cell": [
            {"column": encode("data:read"), "$": encode("true")}]}]}
        updated = requests.put(notification_url(notification_id), json=payload,
                               headers={"Accept": "application/json"}, timeout=5)
        updated.raise_for_status()
        return True
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def notify_account(email, title, message, category):
    try:
        if category == "report":
            recipient = read_user(email)
            if recipient and recipient.get("notify_reports") == "false":
                return
        write_notification(email, title, message, category)
    except DatabaseUnavailable:
        app.logger.warning("Notification delivery failed for category %s", category)


def write_audit(actor, action, target_type, target_id, reason):
    """Append an administrative or security event without recording secrets."""
    now = datetime.now(timezone.utc).isoformat()
    item = {"id": f"{now}-{uuid.uuid4().hex}", "actor_email": actor["email"],
            "actor_name": actor["name"], "action": action, "target_type": target_type,
            "target_id": target_id, "reason": reason, "timestamp": now,
            "result": "success"}
    cells = [{"column": encode(f"data:{key}"), "$": encode(str(value))}
             for key, value in item.items()]
    payload = {"Row": [{"key": encode(item["id"]), "Cell": cells}]}
    try:
        response = requests.put(f"{HBASE_URL}/app_admin_audit/{quote(item['id'], safe='')}",
                                json=payload, headers={"Accept": "application/json"}, timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def list_audit(limit=100):
    try:
        response = requests.get(f"{HBASE_URL}/app_admin_audit/*",
                                headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return []
        response.raise_for_status()
        events = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            events.append({key.removeprefix("data:"): value for key, value in values.items()
                           if key.startswith("data:")})
        return sorted(events, key=lambda event: event.get("timestamp", ""), reverse=True)[:limit]
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def record_security_event(actor, action, target_type="user", target_id="", reason=""):
    try:
        write_audit(actor, action, target_type, target_id or actor.get("email", ""), reason)
    except DatabaseUnavailable:
        app.logger.warning("Security audit write failed for %s", action)


def validate_listing(data, kind):
    if not isinstance(data, dict):
        return None, "Enter valid listing details."
    fields = {
        "product": ("title", "quantity", "unit", "price", "location"),
        "demand": ("title", "quantity", "unit", "location"),
        "hauling": ("title", "capacity", "rate_basis", "location"),
    }[kind]
    result = {}
    for field in fields:
        value = data.get(field)
        if not isinstance(value, str) or not value.strip() or len(value.strip()) > 160:
            return None, f"Enter a valid {field.replace('_', ' ')}."
        result[field] = value.strip()
    for field in ("quantity", "price", "capacity", "rate"):
        if field in result:
            try:
                number = float(result[field])
                if not 0 < number < 100000000 or not math.isfinite(number):
                    raise ValueError
            except ValueError:
                return None, f"Enter a positive {field}."
    if kind in {"product", "demand"} and result["unit"] not in {"kg", "sack"}:
        return None, "Choose kg or sack."
    if kind == "hauling" and result["rate_basis"] not in {"trip", "km", "kg", "negotiable"}:
        return None, "Choose a valid rate basis."
    if kind == "hauling":
        rate = data.get("rate", "")
        if not isinstance(rate, str):
            return None, "Enter a valid rate."
        rate = rate.strip()
        if result["rate_basis"] != "negotiable" and not rate:
            return None, "Enter a transportation rate."
        if rate:
            try:
                value = float(rate)
                if not 0 < value < 100000000 or not math.isfinite(value):
                    raise ValueError
            except ValueError:
                return None, "Enter a positive transportation rate."
        result["rate"] = rate
    if kind == "product":
        weight = data.get("sack_weight_kg", "") if result["unit"] == "sack" else ""
        if weight:
            try:
                if not 0 < float(weight) < 10000 or not math.isfinite(float(weight)):
                    raise ValueError
            except (ValueError, TypeError):
                return None, "Enter a valid sack weight."
        result["sack_weight_kg"] = str(weight)
    for field in ("description", "contact"):
        value = data.get(field, "")
        if not isinstance(value, str) or len(value) > 1000:
            return None, f"Enter a valid {field}."
        result[field] = value.strip()
    latitude = data.get("latitude", "")
    longitude = data.get("longitude", "")
    if latitude or longitude:
        if not isinstance(latitude, str) or not isinstance(longitude, str):
            return None, "Enter valid approximate coordinates."
        try:
            lat, lon = float(latitude), float(longitude)
            if not (math.isfinite(lat) and math.isfinite(lon) and -85 <= lat <= 85 and -180 <= lon <= 180):
                raise ValueError
        except ValueError:
            return None, "Enter valid approximate coordinates."
        # Keep roughly barangay-scale coordinates, never a precise home position.
        result["latitude"] = f"{lat:.2f}"
        result["longitude"] = f"{lon:.2f}"
    else:
        result["latitude"] = ""
        result["longitude"] = ""
    status = data.get("status", {"product": "available", "demand": "open", "hauling": "available"}[kind])
    if status not in LISTING_STATUSES[kind]:
        return None, "Choose a valid status."
    result["status"] = status
    if kind == "demand":
        offered = data.get("price", "")
        if not isinstance(offered, str):
            return None, "Enter a valid offered price."
        if offered.strip():
            try:
                price = float(offered)
                if not 0 < price < 100000000 or not math.isfinite(price):
                    raise ValueError
            except ValueError:
                return None, "Enter a positive offered price."
        result["price"] = offered.strip()
    return result, None


def error(message, status):
    return jsonify({"error": message}), status


def too_many_attempts(action, identifier, limit=10, window=300):
    now = time.monotonic()
    key = (action, request.remote_addr, identifier)
    with rate_limit_lock:
        attempts = auth_attempts.setdefault(key, deque())
        while attempts and attempts[0] <= now - window:
            attempts.popleft()
        if len(attempts) >= limit:
            return True
        attempts.append(now)
        return False


def clear_auth_attempts(action, identifier):
    with rate_limit_lock:
        auth_attempts.pop((action, request.remote_addr, identifier), None)


@app.errorhandler(413)
def request_too_large(_error):
    return error("Request is too large.", 413)


@app.errorhandler(DatabaseUnavailable)
def database_error(_error):
    return error("Account service is unavailable. Check that HBase REST is running.", 503)


@app.post("/api/register")
def register():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return error("Enter a valid name, email, and password.", 400)
    name = data.get("name")
    email = data.get("email")
    password = data.get("password")
    role = data.get("role", "farmer")
    if not isinstance(name, str) or not isinstance(email, str) or not isinstance(password, str):
        return error("Name, email, and password are required.", 400)
    name = name.strip()
    email = email.strip().lower()
    if too_many_attempts("register", email, limit=5):
        return error("Too many registration attempts. Try again later.", 429)
    if not name or not email or not password:
        return error("Name, email, and password are required.", 400)
    if len(name) > 100 or len(email) > 254 or not EMAIL_RE.fullmatch(email):
        return error("Enter a valid name and email address.", 400)
    if not strong_password(password):
        return error(PASSWORD_MESSAGE, 400)
    if not isinstance(role, str) or role not in PUBLIC_ROLES:
        return error("Choose Farmer, Buyer, or Hauling Provider.", 400)
    profile_data = data.get("profile", {})
    if not isinstance(profile_data, dict) or any(key not in PROFILE_LIMITS for key in profile_data):
        return error("Enter valid profile details.", 400)
    profile, profile_error = validate_profile_fields(profile_data, role=role)
    if profile_error:
        return error(profile_error, 400)
    if "location" in data and data["location"] is not None:
        location, location_error = validate_marketplace_location(data["location"], role)
        if location_error:
            return error(location_error, 400)
        profile.update(location)
    if profile.get("first_name") and profile.get("last_name"):
        name = f"{profile['first_name']} {profile['last_name']}"
        if len(name) > 100:
            return error("Enter a shorter first and last name.", 400)
    if read_user(email) is not None:
        return error("Email is already registered.", 409)
    if not otp_secret_ready():
        return error("Email verification is unavailable. Please try again later.", 503)
    row_key = registration_otp_row_key(email)
    initial = read_otp_row(row_key) or {}
    now = int(time.time())
    requested = int(initial.get("requested_at", "0") or "0")
    if requested and now < requested + OTP_RESEND_SECONDS:
        return jsonify({"error": "Wait before requesting another code.",
                        "retry_after": requested + OTP_RESEND_SECONDS - now}), 429
    if not claim_otp_rate("register-send-account", email, 10, 86400) or not claim_otp_rate(
            "register-send-ip", request.remote_addr or "unknown", 30, 3600):
        return error("Too many registration emails. Try again later.", 429)
    password_hash = generate_password_hash(password)
    for _ in range(10):
        row = read_otp_row(row_key) or {}
        now = int(time.time())
        requested = int(row.get("requested_at", "0") or "0")
        if requested and now < requested + OTP_RESEND_SECONDS:
            return jsonify({"error": "Wait before requesting another code.",
                            "retry_after": requested + OTP_RESEND_SECONDS - now}), 429
        code = f"{secrets.randbelow(1000000):06d}"
        nonce = secrets.token_hex(16)
        fields = {"email": email, "name": name, "role": role,
                  "password_hash": password_hash,
                  "profile": json.dumps(profile),
                  "digest": otp_digest(email, nonce, code), "nonce": nonce,
                  "expires_at": now + OTP_TTL_SECONDS, "requested_at": now,
                  "attempts": 0, "state": "registration_pending"}
        revision = conditional_otp_put(row_key, row.get("revision", ""), fields)
        if not revision:
            continue
        try:
            send_otp_email({"name": name, "email": email}, code)
        except (OSError, smtplib.SMTPException, ValueError):
            conditional_otp_put(row_key, revision, {"state": "delivery_failed", "digest": ""})
            return error("Email could not be sent. Please try again later.", 503)
        return jsonify({"message": "Code sent. Your account will be created after email confirmation.",
                        "expires_in": OTP_TTL_SECONDS,
                        "resend_after": OTP_RESEND_SECONDS}), 202
    return error("Another registration request is in progress. Try again.", 409)


@app.post("/api/register/verify")
def verify_registration():
    data = request.get_json(silent=True)
    email = data.get("email") if isinstance(data, dict) else None
    code = data.get("code") if isinstance(data, dict) else None
    if not isinstance(email, str) or not isinstance(code, str):
        return error("Enter your email and six-digit code.", 400)
    email = email.strip().lower()
    if not EMAIL_RE.fullmatch(email) or not re.fullmatch(r"[0-9]{6}", code):
        return error("Enter a valid email and six-digit code.", 400)
    if not claim_otp_rate("register-verify-account", email, 30, 3600) or not claim_otp_rate(
            "register-verify-ip", request.remote_addr or "unknown", 100, 3600):
        return error("Too many verification attempts. Try again later.", 429)
    row_key = registration_otp_row_key(email)
    for _ in range(10):
        row = read_otp_row(row_key)
        if not row or row.get("state") != "registration_pending" or row.get("email") != email:
            return error("Request a new registration code.", 410)
        revision = row.get("revision", "")
        now = int(time.time())
        if now >= int(row.get("expires_at", "0") or "0"):
            if conditional_otp_put(row_key, revision, {"state": "expired", "digest": ""}):
                return error("The code expired. Request a new one.", 410)
            continue
        attempts = int(row.get("attempts", "0") or "0")
        if attempts >= 5:
            return error("Too many incorrect codes. Request a new one.", 429)
        expected = otp_digest(email, row.get("nonce", ""), code)
        if not hmac.compare_digest(row.get("digest", ""), expected):
            new_attempts = attempts + 1
            if conditional_otp_put(row_key, revision, {"attempts": new_attempts,
                    "state": "blocked" if new_attempts >= 5 else "registration_pending",
                    **({"digest": ""} if new_attempts >= 5 else {})}):
                return error("Too many incorrect codes. Request a new one." if new_attempts >= 5
                             else "Incorrect verification code.", 429 if new_attempts >= 5 else 400)
            continue
        if row.get("role") not in PUBLIC_ROLES or not row.get("name") or not row.get("password_hash"):
            return error("Registration details are incomplete. Start again.", 410)
        try:
            pending_profile = json.loads(row.get("profile", "{}"))
        except (ValueError, TypeError):
            return error("Registration details are incomplete. Start again.", 410)
        if not isinstance(pending_profile, dict) or any(key not in PROFILE_LIMITS for key in pending_profile):
            return error("Registration details are incomplete. Start again.", 410)
        pending_location = {key: pending_profile.pop(key) for key in list(pending_profile)
                            if key in LOCATION_PROFILE_FIELDS}
        pending_profile, profile_error = validate_profile_fields(pending_profile, role=row["role"])
        if profile_error:
            return error("Registration details are incomplete. Start again.", 410)
        if pending_location:
            if pending_location.get("location_visibility") not in {"private", "approximate", "exact"} or \
                    valid_point(pending_location.get("marketplace_latitude"),
                                pending_location.get("marketplace_longitude")) is None:
                return error("Registration location is invalid. Start again.", 410)
            pending_profile.update(pending_location)
        with registration_lock:
            if read_user(email) is not None:
                return error("Email is already registered.", 409)
            consumed_revision = conditional_otp_put(
                row_key, revision,
                {"state": "registration_consumed", "digest": "", "used_at": now})
            if not consumed_revision:
                continue
            verified_at = datetime.now(timezone.utc).isoformat()
            try:
                extra = {"profile": pending_profile} if pending_profile else {}
                write_user(row["name"], email, row["password_hash"], role=row["role"],
                           email_verified=True, email_verified_at=verified_at, **extra)
            except DatabaseUnavailable:
                # A failed account write should not burn the only valid code.
                # If HBase committed despite a timeout, the next attempt sees
                # the existing account and cannot replace it.
                try:
                    conditional_otp_put(row_key, consumed_revision,
                                        {"state": "registration_pending", "digest": row["digest"]})
                except DatabaseUnavailable:
                    pass
                raise
        return jsonify({"message": "Email confirmed. Account created. Please sign in.",
                        "email_verified": True, "email_verified_at": verified_at}), 201
    return error("Another registration attempt is in progress. Try again.", 409)


@app.post("/api/password-reset/request")
def request_password_reset():
    data = request.get_json(silent=True)
    email = data.get("email") if isinstance(data, dict) else None
    if not isinstance(email, str) or not EMAIL_RE.fullmatch(email.strip().lower()):
        return error("Enter a valid email address.", 400)
    email = email.strip().lower()
    if not otp_secret_ready():
        return error("Password recovery is temporarily unavailable.", 503)
    if not claim_otp_rate("reset-send-account", email, 10, 86400) or not claim_otp_rate(
            "reset-send-ip", request.remote_addr or "unknown", 30, 3600):
        return error("Too many recovery requests. Try again later.", 429)
    generic = {"message": "If this account exists, a recovery code was sent to its email."}
    user = read_user(email)
    if user is None or user.get("account_status", "active") != "active":
        return jsonify(generic), 202
    row_key = password_reset_row_key(email)
    for _ in range(10):
        row = read_otp_row(row_key) or {}
        now = int(time.time())
        if now < int(row.get("requested_at", "0") or "0") + OTP_RESEND_SECONDS:
            return jsonify(generic), 202
        code = f"{secrets.randbelow(1000000):06d}"
        nonce = secrets.token_hex(16)
        fields = {"digest": otp_digest(f"password-reset:{email}", nonce, code),
                  "nonce": nonce, "expires_at": now + OTP_TTL_SECONDS,
                  "requested_at": now, "attempts": 0, "state": "reset_pending"}
        revision = conditional_otp_put(row_key, row.get("revision", ""), fields)
        if not revision:
            continue
        try:
            send_otp_email(user, code, purpose="password_reset")
        except (OSError, smtplib.SMTPException, ValueError):
            conditional_otp_put(row_key, revision, {"state": "delivery_failed", "digest": ""})
            app.logger.warning("Password recovery email delivery failed")
        return jsonify(generic), 202
    return error("Recovery request is busy. Try again later.", 409)


@app.post("/api/password-reset/confirm")
def confirm_password_reset():
    data = request.get_json(silent=True)
    email = data.get("email") if isinstance(data, dict) else None
    code = data.get("code") if isinstance(data, dict) else None
    new_password = data.get("new_password") if isinstance(data, dict) else None
    if not isinstance(email, str) or not isinstance(code, str) or not isinstance(new_password, str):
        return error("Enter your email, recovery code, and new password.", 400)
    email = email.strip().lower()
    if not EMAIL_RE.fullmatch(email) or not re.fullmatch(r"[0-9]{6}", code):
        return error("Enter a valid email and six-digit code.", 400)
    if not strong_password(new_password):
        return error(PASSWORD_MESSAGE, 400)
    if not claim_otp_rate("reset-verify-account", email, 30, 3600) or not claim_otp_rate(
            "reset-verify-ip", request.remote_addr or "unknown", 100, 3600):
        return error("Too many recovery attempts. Try again later.", 429)
    row_key = password_reset_row_key(email)
    for _ in range(10):
        row = read_otp_row(row_key) or {}
        if row.get("state") != "reset_pending":
            return error("Invalid or expired recovery code.", 400)
        revision = row.get("revision", "")
        now = int(time.time())
        if now >= int(row.get("expires_at", "0") or "0"):
            if conditional_otp_put(row_key, revision, {"state": "expired", "digest": ""}):
                return error("Invalid or expired recovery code.", 400)
            continue
        attempts = int(row.get("attempts", "0") or "0")
        if attempts >= 5:
            return error("Too many incorrect codes. Request a new one.", 429)
        expected = otp_digest(f"password-reset:{email}", row.get("nonce", ""), code)
        if not hmac.compare_digest(row.get("digest", ""), expected):
            count = attempts + 1
            if conditional_otp_put(row_key, revision, {"attempts": count,
                    "state": "blocked" if count >= 5 else "reset_pending",
                    **({"digest": ""} if count >= 5 else {})}):
                return error("Too many incorrect codes. Request a new one." if count >= 5
                             else "Invalid or expired recovery code.", 429 if count >= 5 else 400)
            continue
        user = read_user(email)
        if user is None or user.get("account_status", "active") != "active":
            return error("Invalid or expired recovery code.", 400)
        new_hash = generate_password_hash(new_password)
        consumed = conditional_otp_put(row_key, revision, {"state": "reset_consumed", "digest": ""})
        if not consumed:
            continue
        try:
            write_account_fields(email, {"password_hash": new_hash,
                                         "session_version": uuid.uuid4().hex})
        except DatabaseUnavailable:
            try:
                conditional_otp_put(row_key, consumed, {"state": "reset_pending", "digest": row["digest"]})
            except DatabaseUnavailable:
                pass
            raise
        record_security_event(user, "password_reset")
        return jsonify({"message": "Password reset. Sign in with your new password."})
    return error("Recovery request is busy. Try again later.", 409)


@app.post("/api/login")
def login():
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return error("Enter a valid email and password.", 400)
    email = data.get("email")
    password = data.get("password")
    if not isinstance(email, str) or not isinstance(password, str):
        return error("Enter a valid email and password.", 400)
    email = email.strip().lower()
    if too_many_attempts("login", email):
        return error("Too many login attempts. Try again later.", 429)
    if not EMAIL_RE.fullmatch(email) or not password:
        return error("Enter a valid email and password.", 400)
    user = read_user(email)
    if user is None or not user.get("password_hash") or not check_password_hash(user["password_hash"], password):
        record_security_event({"email": email, "name": ""}, "login_failed", reason="invalid_credentials")
        return error("Incorrect email or password.", 401)
    if user.get("account_status", "active") != "active":
        record_security_event(user, "login_blocked", reason="inactive_account")
        return error("This account is not active.", 403)
    clear_auth_attempts("login", email)
    record_security_event(user, "login_success")
    return jsonify({"token": signer.dumps({"email": email, "v": user.get("session_version", "0")}), "user": {
        "name": user["name"], "email": email, "role": user["role"],
        "verification_status": user.get("verification_status", "unverified"),
        "email_verified": user.get("email_verified", False),
        "email_verified_at": user.get("email_verified_at", ""),
    }})


def verified_social_identity(provider, token):
    """Verify the provider token on the server; never trust client profile fields."""
    if provider == "google":
        audience = os.getenv("GOOGLE_CLIENT_ID", "").strip()
        if not audience:
            return None, "Google sign-in is not configured on the server."
        try:
            claims = google_id_token.verify_oauth2_token(token, GoogleAuthRequest(), audience)
        except (ValueError, GoogleAuthError, requests.RequestException):
            return None, "Google could not verify this sign-in. Try again."
        email = str(claims.get("email", "")).strip().lower()
        subject = str(claims.get("sub", ""))
        authoritative = claims.get("email_verified") is True and (
            email.endswith("@gmail.com") or bool(claims.get("hd")))
        if not subject or len(subject) > 255 or not EMAIL_RE.fullmatch(email):
            return None, "Google did not provide a usable email address."
        return {"email": email, "subject": subject,
                "name": str(claims.get("name", "")).strip()[:100] or email.split("@")[0],
                "email_verified": authoritative,
                "picture_url": str(claims.get("picture", ""))[:500]}, None
    if provider == "facebook":
        app_id = os.getenv("FACEBOOK_APP_ID", "").strip()
        app_secret = os.getenv("FACEBOOK_APP_SECRET", "").strip()
        if not app_id or not app_secret:
            return None, "Facebook sign-in is not configured on the server."
        try:
            debug = requests.get("https://graph.facebook.com/debug_token", params={
                "input_token": token, "access_token": f"{app_id}|{app_secret}"}, timeout=8)
            debug.raise_for_status()
            details = debug.json().get("data", {})
            if not details.get("is_valid") or str(details.get("app_id")) != app_id:
                return None, "Facebook could not verify this sign-in. Try again."
            expires_at = details.get("expires_at")
            if expires_at and int(expires_at) <= int(time.time()):
                return None, "Facebook sign-in expired. Try again."
            scopes = details.get("scopes")
            if isinstance(scopes, list) and "public_profile" not in scopes:
                return None, "Facebook profile access was not granted."
            subject = str(details.get("user_id", ""))
            if not subject or len(subject) > 255:
                return None, "Facebook could not verify this account."
            profile = requests.get("https://graph.facebook.com/me", params={
                "fields": "id,name,email,picture.type(large)", "access_token": token,
                "appsecret_proof": hmac.new(app_secret.encode(), token.encode(),
                                            hashlib.sha256).hexdigest()}, timeout=8)
            profile.raise_for_status()
            account = profile.json()
        except (requests.RequestException, ValueError, TypeError):
            return None, "Facebook could not verify this sign-in. Try again."
        email = str(account.get("email", "")).strip().lower()
        if str(account.get("id", "")) != subject:
            return None, "Facebook could not verify this account."
        if email and not EMAIL_RE.fullmatch(email):
            return None, "Facebook returned an invalid email address."
        return {"email": email, "subject": subject,
                "name": str(account.get("name", "")).strip()[:100] or email.split("@")[0],
                "email_verified": False,
                "picture_url": str((account.get("picture") or {}).get("data", {}).get("url", ""))[:500]}, None
    return None, "Choose Google or Facebook."


SOCIAL_ID_FIELDS = {"google": "social_google_sub", "facebook": "social_facebook_id"}


def social_index_key(provider, subject):
    return "social-" + hashlib.sha256(f"{provider}:{subject}".encode()).hexdigest()


def read_social_index(provider, subject):
    try:
        response = requests.get(f"{HBASE_URL}/app_users/{social_index_key(provider, subject)}",
                                headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return {}
        response.raise_for_status()
        values = decode_cells(response.json()["Row"][0]["Cell"])
        return {key.removeprefix("account:social_index_"): value for key, value in values.items()
                if key.startswith("account:social_index_")}
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def claim_social_index(provider, subject, email):
    """HBase compare-and-put is the cross-process uniqueness gate."""
    for _ in range(5):
        current = read_social_index(provider, subject)
        claimed_email = current.get("email", "")
        if claimed_email:
            owner = read_user(claimed_email)
            if owner and owner.get(SOCIAL_ID_FIELDS[provider]) == subject:
                return claimed_email == email
            claimed_at = int(current.get("claimed_at", "0") or "0")
            if time.time() < claimed_at + 600:
                return False
        revision = uuid.uuid4().hex
        cells = [
            {"column": encode("account:social_index_email"), "$": encode(email)},
            {"column": encode("account:social_index_claimed_at"), "$": encode(str(int(time.time())))},
            {"column": encode("account:social_index_revision"), "$": encode(revision)},
            {"column": encode("account:social_index_revision"), "$": encode(current.get("revision", ""))},
        ]
        payload = {"Row": [{"key": encode(social_index_key(provider, subject)), "Cell": cells}]}
        try:
            response = requests.put(f"{HBASE_URL}/app_users/{social_index_key(provider, subject)}/?check=put",
                                    json=payload, headers={"Accept": "application/json"}, timeout=5)
            if response.status_code == 304:
                continue
            response.raise_for_status()
            return True
        except requests.RequestException as exc:
            raise DatabaseUnavailable from exc
    return False


def release_social_index(provider, subject, email):
    current = read_social_index(provider, subject)
    if current.get("email") != email:
        return
    cells = [
        {"column": encode("account:social_index_email"), "$": encode("")},
        {"column": encode("account:social_index_claimed_at"), "$": encode("0")},
        {"column": encode("account:social_index_revision"), "$": encode(uuid.uuid4().hex)},
        {"column": encode("account:social_index_revision"), "$": encode(current.get("revision", ""))},
    ]
    payload = {"Row": [{"key": encode(social_index_key(provider, subject)), "Cell": cells}]}
    try:
        response = requests.put(f"{HBASE_URL}/app_users/{social_index_key(provider, subject)}/?check=put",
                                json=payload, headers={"Accept": "application/json"}, timeout=5)
        if response.status_code != 304:
            response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc


def find_user_by_social(provider, subject):
    """Scan existing account rows so provider ID, not a mutable email, identifies a user."""
    field = f"account:{SOCIAL_ID_FIELDS[provider]}"
    try:
        indexed = read_social_index(provider, subject)
        if indexed.get("email"):
            candidate = read_user(indexed["email"])
            if candidate and candidate.get(SOCIAL_ID_FIELDS[provider]) == subject:
                return candidate
        response = requests.get(f"{HBASE_URL}/app_users/*",
                                headers={"Accept": "application/json"}, timeout=10)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        matches = []
        for row in response.json().get("Row", []):
            values = decode_cells(row["Cell"])
            if values.get(field) == subject:
                matches.append(user_from_cells(values))
        if len(matches) > 1:
            raise DatabaseUnavailable
        return matches[0] if matches else None
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def social_session(user, provider):
    record_security_event(user, f"{provider}_login_success")
    return jsonify({"token": signer.dumps({"email": user["email"],
                    "v": user.get("session_version", "0")}),
                    "user": {"name": user["name"], "email": user["email"],
                             "role": user["role"],
                             "verification_status": user.get("verification_status", "unverified"),
                             "email_verified": user.get("email_verified", False),
                             "email_verified_at": user.get("email_verified_at", "")}})


def load_social_onboarding(token):
    if not isinstance(token, str) or len(token) > 8192:
        return None
    try:
        details = social_onboarding_signer.loads(token, max_age=600)
    except (BadSignature, SignatureExpired):
        return None
    if not isinstance(details, dict) or details.get("provider") not in SOCIAL_ID_FIELDS or \
            not isinstance(details.get("subject"), str) or not details["subject"]:
        return None
    return details


def create_social_account(details, email, name, role, profile, verified):
    provider = details["provider"]
    field = SOCIAL_ID_FIELDS[provider]
    with registration_lock:
        if read_user(email) or find_user_by_social(provider, details["subject"]):
            return None
        if not claim_social_index(provider, details["subject"], email):
            return None
        now = datetime.now(timezone.utc).isoformat()
        try:
            write_user(name, email, "", role=role,
                       email_verified=verified,
                       email_verified_at=now if verified else "",
                       profile={**profile, field: details["subject"],
                                f"social_{provider}_linked_at": now,
                                "privacy_accepted_at": now})
        except DatabaseUnavailable:
            try:
                release_social_index(provider, details["subject"], email)
            except DatabaseUnavailable:
                pass
            raise
        return read_user(email)


@app.post("/api/social-auth")
def social_auth():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("Choose Google or Facebook.", 400)
    provider, token = data.get("provider"), data.get("token")
    if not isinstance(provider, str) or provider not in SOCIAL_ID_FIELDS or \
            not isinstance(token, str) or not 20 <= len(token) <= 8192:
        return error("Choose a valid social sign-in.", 400)
    if too_many_attempts("social-auth", provider, limit=20):
        return error("Too many sign-in attempts. Try again later.", 429)
    identity, problem = verified_social_identity(provider, token)
    if problem:
        return error(problem, 503 if "not configured" in problem else 401)
    user = find_user_by_social(provider, identity["subject"])
    if user:
        if user["role"] == "admin":
            return error("Administrator social login is unavailable.", 403)
        if user.get("account_status", "active") != "active":
            return error("This account is not active.", 403)
        return social_session(user, provider)
    email = identity["email"]
    if email and read_user(email):
        return error("This email already has a CocoMart account. Sign in with your password and connect this provider from Profile.", 409)
    pending = social_onboarding_signer.dumps({"provider": provider,
        "subject": identity["subject"], "email": email,
        "name": identity["name"], "email_verified": identity["email_verified"],
        "picture_url": identity.get("picture_url", "")})
    return jsonify({"onboarding_token": pending, "profile": {
        "name": identity["name"], "email": email,
        "email_verified": identity["email_verified"],
        "picture_url": identity.get("picture_url", "")}}), 202


@app.post("/api/social-register/complete")
def social_registration_complete():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("Complete your account details.", 400)
    details = load_social_onboarding(data.get("onboarding_token"))
    if not details:
        return error("Social sign-in expired. Please choose your account again.", 401)
    role, name, email = data.get("role"), data.get("name"), data.get("email")
    if not isinstance(role, str) or role not in PUBLIC_ROLES or data.get("privacy_accepted") is not True:
        return error("Choose an account type and accept the privacy notice.", 400)
    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100 or \
            not isinstance(email, str) or not EMAIL_RE.fullmatch(email.strip().lower()):
        return error("Enter a valid name and email address.", 400)
    name, email = name.strip(), email.strip().lower()
    if details.get("email_verified") and email != details.get("email"):
        return error("Use the verified Google email for this sign-in.", 400)
    if len(email) > 254 or read_user(email) or find_user_by_social(details["provider"], details["subject"]):
        return error("This account already exists. Sign in or connect it from Profile.", 409)
    profile_data = data.get("profile", {})
    if not isinstance(profile_data, dict) or any(key not in PROFILE_LIMITS for key in profile_data):
        return error("Enter valid profile details.", 400)
    profile, profile_error = validate_profile_fields(profile_data, role=role)
    if profile_error:
        return error(profile_error, 400)
    if data.get("location") is not None:
        location, location_error = validate_marketplace_location(data["location"], role)
        if location_error:
            return error(location_error, 400)
        profile.update(location)
    if details.get("email_verified"):
        user = create_social_account(details, email, name, role, profile, True)
        return social_session(user, details["provider"]) if user else error("This account already exists.", 409)
    if not otp_secret_ready():
        return error("Email verification is unavailable. Please try again later.", 503)
    if not claim_otp_rate("social-send-account", email, 10, 86400) or not claim_otp_rate(
            "social-send-ip", request.remote_addr or "unknown", 30, 3600):
        return error("Too many verification emails. Try again later.", 429)
    row_key = f"social-{user_key(email)}"
    row = read_otp_row(row_key) or {}
    now = int(time.time())
    if now < int(row.get("requested_at", "0") or "0") + OTP_RESEND_SECONDS:
        return error("Wait before requesting another code.", 429)
    code, nonce = f"{secrets.randbelow(1000000):06d}", secrets.token_hex(16)
    fields = {"email": email, "name": name, "role": role,
              "profile": json.dumps(profile), "onboarding": data["onboarding_token"],
              "digest": otp_digest(email, nonce, code), "nonce": nonce,
              "expires_at": now + OTP_TTL_SECONDS, "requested_at": now,
              "attempts": 0, "state": "social_pending"}
    revision = conditional_otp_put(row_key, row.get("revision", ""), fields)
    if not revision:
        return error("Another registration request is in progress. Try again.", 409)
    try:
        send_otp_email({"name": name, "email": email}, code)
    except (OSError, smtplib.SMTPException, ValueError):
        conditional_otp_put(row_key, revision, {"state": "delivery_failed", "digest": ""})
        return error("Email could not be sent. Please try again later.", 503)
    return jsonify({"email_verification_required": True,
                    "message": "Enter the six-digit code sent to your email."}), 202


@app.post("/api/social-register/verify")
def social_registration_verify():
    data = request.get_json(silent=True)
    email = data.get("email") if isinstance(data, dict) else None
    code = data.get("code") if isinstance(data, dict) else None
    if not isinstance(email, str) or not EMAIL_RE.fullmatch(email.strip().lower()) or \
            not isinstance(code, str) or not re.fullmatch(r"[0-9]{6}", code):
        return error("Enter your email and six-digit code.", 400)
    email = email.strip().lower()
    if not claim_otp_rate("social-verify-account", email, 30, 3600):
        return error("Too many verification attempts. Try again later.", 429)
    row_key = f"social-{user_key(email)}"
    for _ in range(10):
        row = read_otp_row(row_key)
        if not row or row.get("state") != "social_pending" or row.get("email") != email:
            return error("Request a new social registration code.", 410)
        revision, now = row.get("revision", ""), int(time.time())
        if now >= int(row.get("expires_at", "0") or "0"):
            return error("The code expired. Start social sign-in again.", 410)
        attempts = int(row.get("attempts", "0") or "0")
        if attempts >= 5:
            return error("Too many incorrect codes. Start again.", 429)
        if not hmac.compare_digest(row.get("digest", ""), otp_digest(email, row.get("nonce", ""), code)):
            if conditional_otp_put(row_key, revision, {"attempts": attempts + 1,
                    "state": "blocked" if attempts + 1 >= 5 else "social_pending"}):
                return error("Incorrect verification code.", 400)
            continue
        details = load_social_onboarding(row.get("onboarding"))
        if not details or row.get("role") not in PUBLIC_ROLES:
            return error("Social sign-in expired. Start again.", 410)
        consumed = conditional_otp_put(row_key, revision, {"state": "social_consumed", "digest": ""})
        if not consumed:
            continue
        profile = json.loads(row.get("profile", "{}"))
        try:
            user = create_social_account(details, email, row["name"], row["role"], profile, True)
        except DatabaseUnavailable:
            try:
                conditional_otp_put(row_key, consumed,
                                    {"state": "social_pending", "digest": row["digest"]})
            except DatabaseUnavailable:
                pass
            raise
        return social_session(user, details["provider"]) if user else error("This account already exists.", 409)
    return error("Another registration attempt is in progress. Try again.", 409)


@app.post("/api/me/social-link")
def link_social_provider():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] == "admin":
        return error("Administrator social linking is unavailable.", 403)
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("Choose Google or Facebook.", 400)
    provider, token = data.get("provider"), data.get("token")
    if not isinstance(provider, str) or provider not in SOCIAL_ID_FIELDS or \
            not isinstance(token, str) or not 20 <= len(token) <= 8192:
        return error("Choose a valid social connection.", 400)
    identity, problem = verified_social_identity(provider, token)
    if problem:
        return error(problem, 503 if "not configured" in problem else 401)
    if identity["email"] != user["email"]:
        return error("The social account email must match your CocoMart email.", 409)
    password = data.get("password")
    if not user.get("password_hash") or not isinstance(password, str) or not check_password_hash(user["password_hash"], password):
        return error("Confirm your CocoMart password before connecting an account.", 403)
    field = SOCIAL_ID_FIELDS[provider]
    if user.get(field) and user[field] != identity["subject"]:
        return error("A different social account is already connected.", 409)
    with registration_lock:
        current = read_user(user["email"])
        other = find_user_by_social(provider, identity["subject"])
        if not current or (other and other["email"] != user["email"]):
            return error("This social account is already connected to another CocoMart account.", 409)
        if current.get(field) and current[field] != identity["subject"]:
            return error("A different social account is already connected.", 409)
        if not claim_social_index(provider, identity["subject"], user["email"]):
            return error("This social account is already being connected. Try again later.", 409)
        write_account_fields(user["email"], {field: identity["subject"],
                             f"social_{provider}_linked_at": datetime.now(timezone.utc).isoformat()})
    return jsonify({"message": f"{provider.title()} account connected."})


@app.get("/api/me/auth-methods")
def connected_auth_methods():
    user, failure = authenticated_user()
    if failure:
        return failure
    return jsonify({"password": bool(user.get("password_hash")),
                    "google": bool(user.get("social_google_sub")),
                    "facebook": bool(user.get("social_facebook_id")),
                    "google_linked_at": user.get("social_google_linked_at", ""),
                    "facebook_linked_at": user.get("social_facebook_linked_at", "")})


@app.post("/api/me/social-unlink")
def unlink_social_provider():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] == "admin":
        return error("Administrator social unlinking is unavailable.", 403)
    data = request.get_json(silent=True)
    provider = data.get("provider") if isinstance(data, dict) else None
    password = data.get("password") if isinstance(data, dict) else None
    if provider not in SOCIAL_ID_FIELDS or not user.get(SOCIAL_ID_FIELDS[provider]):
        return error("That social account is not connected.", 400)
    if not user.get("password_hash") or not isinstance(password, str) or \
            not check_password_hash(user["password_hash"], password):
        return error("Confirm your CocoMart password before disconnecting an account.", 403)
    if not (user.get("password_hash") or any(user.get(field) for key, field in SOCIAL_ID_FIELDS.items()
            if key != provider)):
        return error("Keep at least one sign-in method connected.", 409)
    with registration_lock:
        current = read_user(user["email"])
        if not current or current.get(SOCIAL_ID_FIELDS[provider]) != user[SOCIAL_ID_FIELDS[provider]]:
            return error("The connected account changed. Refresh and try again.", 409)
        write_account_fields(user["email"], {SOCIAL_ID_FIELDS[provider]: "",
                            f"social_{provider}_linked_at": ""})
        release_social_index(provider, user[SOCIAL_ID_FIELDS[provider]], user["email"])
    return jsonify({"message": f"{provider.title()} account disconnected."})


def authenticated_user():
    authorization = request.headers.get("Authorization", "")
    if not authorization.startswith("Bearer "):
        return None, error("Please log in.", 401)
    try:
        payload = signer.loads(authorization[7:], max_age=TOKEN_MAX_AGE)
    except SignatureExpired:
        return None, error("Your session expired. Please log in again.", 401)
    except BadSignature:
        return None, error("Invalid session. Please log in again.", 401)
    email = payload.get("email") if isinstance(payload, dict) else payload
    version = payload.get("v", "0") if isinstance(payload, dict) else "0"
    if not isinstance(email, str) or not EMAIL_RE.fullmatch(email):
        return None, error("Invalid session. Please log in again.", 401)
    user = read_user(email)
    if user is None:
        return None, error("Account no longer exists.", 401)
    if user.get("account_status", "active") != "active":
        return None, error("This account is not active.", 403)
    if user.get("session_version", "0") != version:
        return None, error("Your session was replaced. Please log in again.", 401)
    return user, None


@app.post("/api/account/password")
def change_password():
    user, failure = authenticated_user()
    if failure:
        return failure
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("Enter your current and new password.", 400)
    current = data.get("current_password")
    new = data.get("new_password")
    if not isinstance(current, str) or not isinstance(new, str):
        return error("Enter your current and new password.", 400)
    if too_many_attempts("change-password", user["email"], limit=5):
        return error("Too many password attempts. Try again later.", 429)
    if not check_password_hash(user["password_hash"], current):
        return error("Current password is incorrect.", 401)
    if not strong_password(new):
        return error(PASSWORD_MESSAGE, 400)
    if current == new:
        return error("Choose a different password.", 400)
    version = uuid.uuid4().hex
    write_account_fields(user["email"], {"password_hash": generate_password_hash(new),
                                              "session_version": version})
    clear_auth_attempts("change-password", user["email"])
    record_security_event(user, "password_changed")
    return jsonify({"message": "Password changed.",
                    "token": signer.dumps({"email": user["email"], "v": version})})


@app.post("/api/logout")
def logout():
    user, failure = authenticated_user()
    if failure:
        return failure
    write_account_fields(user["email"], {"session_version": uuid.uuid4().hex})
    record_security_event(user, "logout")
    return jsonify({"message": "Signed out."})


@app.get("/api/me")
def me():
    user, failure = authenticated_user()
    if failure:
        return failure
    return jsonify({"name": user["name"], "email": user["email"], "role": user["role"],
                    "verification_status": user.get("verification_status", "unverified"),
                    "verification_reason": user.get("verification_reason", ""),
                    "email_verified": user.get("email_verified", False),
                    "email_verified_at": user.get("email_verified_at", ""),
                    "created_at": user.get("created_at", ""),
                    "profile_id": user_key(user["email"]),
                    "profile": {key: user.get(key, "") for key in PROFILE_LIMITS}})


@app.patch("/api/me")
def update_profile():
    user, failure = authenticated_user()
    if failure:
        return failure
    data = request.get_json(silent=True)
    if not isinstance(data, dict) or not data or any(key not in {"name", "profile"} for key in data):
        return error("Enter valid profile information.", 400)
    profile_data = data.get("profile", {})
    if not isinstance(profile_data, dict) or any(key not in PROFILE_LIMITS for key in profile_data):
        return error("Enter valid profile information.", 400)
    profile, profile_error = validate_profile_fields(profile_data, role=user["role"])
    if profile_error:
        return error(profile_error, 400)
    fields = dict(profile)
    if "name" in data:
        name = data["name"]
        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
            return error("Enter a name of 1 to 100 characters.", 400)
        fields["name"] = name.strip()
    if "first_name" in profile or "last_name" in profile:
        first = profile.get("first_name", user.get("first_name", ""))
        last = profile.get("last_name", user.get("last_name", ""))
        if not first or not last:
            return error("Enter your first and last name.", 400)
        fields["name"] = f"{first} {last}"
        if len(fields["name"]) > 100:
            return error("Enter a shorter first and last name.", 400)
    if not fields:
        return error("Choose information to update.", 400)
    fields["profile_updated_at"] = datetime.now(timezone.utc).isoformat()
    write_account_fields(user["email"], fields)
    return jsonify({"message": "Profile updated.", "name": fields.get("name", user["name"])})


@app.get("/api/me/stats")
def my_profile_stats():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] == "admin":
        events = [item for item in list_audit(500) if item.get("actor_email") == user["email"]]
        return jsonify({"total_actions": len(events), "limited_to_recent_events": True})
    mine = [item for item in list_listings() if item.get("owner_email") == user["email"]
            and item.get("type") in LISTING_ROLES]
    if user["role"] == "farmer":
        mine = [item for item in mine if item["type"] == "product"]
        return jsonify({"total": len(mine), "active": sum(i.get("status") == "available" for i in mine),
                        "completed": sum(i.get("status") == "sold" for i in mine)})
    if user["role"] == "buyer":
        mine = [item for item in mine if item["type"] == "demand"]
        return jsonify({"total": len(mine), "active": sum(i.get("status") == "open" for i in mine),
                        "completed": sum(i.get("status") in {"closed", "fulfilled"} for i in mine)})
    mine = [item for item in mine if item["type"] == "hauling"]
    return jsonify({"total": len(mine), "active": sum(i.get("status") == "available" for i in mine),
                    "completed": sum(i.get("status") == "unavailable" for i in mine)})


@app.get("/api/profiles/<profile_id>")
def public_profile(profile_id):
    viewer, failure = authenticated_user()
    if failure:
        return failure
    if not re.fullmatch(r"[0-9a-f]{64}", profile_id):
        return error("Profile not found.", 404)
    target = read_user_by_id(profile_id)
    if target is None or target.get("account_status", "active") != "active":
        return error("Profile not found.", 404)
    public = {key: target.get(key, "") for key in PUBLIC_PROFILE_FIELDS}
    location = public_location(target)
    if location is not None:
        public["marketplace_location"] = location
    if target.get("contact_visibility") == "public":
        public["contact_number"] = target.get("contact_number", "")
    return jsonify({"profile_id": profile_id, "name": target.get("display_name") or target["name"],
                    "role": target["role"], "verification_status": target.get("verification_status", "unverified"),
                    "created_at": target.get("created_at", ""), "profile": public})


@app.get("/api/locations/me")
def my_marketplace_location():
    user, failure = authenticated_user()
    if failure:
        return failure
    return jsonify({"location": {
        "latitude": user.get("marketplace_latitude", ""),
        "longitude": user.get("marketplace_longitude", ""),
        "visibility": user.get("location_visibility", "private"),
        "type": user.get("location_type", ""),
        "description": user.get("location_description", ""),
        "source": user.get("location_source", ""),
        "accuracy_m": user.get("location_accuracy", ""),
        "updated_at": user.get("location_updated_at", ""),
    }})


@app.get("/api/admin/locations")
def admin_marketplace_locations():
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    locations = []
    for user in list_location_users():
        public = public_location(user)
        if user["account_status"] != "active" or public is None:
            continue
        locations.append({"profile_id": user_key(user["email"]),
                          "name": user.get("display_name") or user["name"],
                          "role": user["role"],
                          "verification_status": user["verification_status"],
                          "municipality": user.get("municipality", ""),
                          "barangay": user.get("barangay", ""),
                          "location": public})
    reports = [{"id": report.get("id", ""), "status": report.get("status", ""),
                "listing_title": report.get("listing_title", ""),
                "description": report.get("description", "")}
               for report in list_reports() if report.get("category") == "incorrect_location"]
    return jsonify({"locations": locations[:500], "total": len(locations),
                    "incorrect_location_reports": reports[:100]})


@app.get("/api/locations/public")
def public_marketplace_locations():
    viewer, failure = authenticated_user()
    if failure:
        return failure
    locations = []
    for user in list_location_users():
        shared = public_location(user)
        if user["account_status"] != "active" or shared is None:
            continue
        locations.append({"profile_id": user_key(user["email"]),
                          "name": user.get("display_name") or user["name"],
                          "role": user["role"],
                          "verification_status": user["verification_status"],
                          "municipality": user.get("municipality", ""),
                          "barangay": user.get("barangay", ""),
                          "location": shared})
    return jsonify({"locations": locations[:500], "total": len(locations)})


@app.put("/api/locations/me")
def save_marketplace_location():
    user, failure = authenticated_user()
    if failure:
        return failure
    location, problem = validate_marketplace_location(request.get_json(silent=True), user["role"])
    if problem:
        return error(problem, 400)
    write_account_fields(user["email"], location)
    return jsonify({"message": "Marketplace location saved.",
                    "public_location": public_location(location)})


@app.delete("/api/locations/me")
def delete_marketplace_location():
    user, failure = authenticated_user()
    if failure:
        return failure
    write_account_fields(user["email"], {key: "" for key in LOCATION_PROFILE_FIELDS})
    return jsonify({"message": "Marketplace location removed."})


@app.route("/api/nearby", methods=["GET", "POST"])
def nearby_marketplace():
    viewer, failure = authenticated_user()
    if failure:
        return failure
    if too_many_attempts("nearby", viewer["email"], limit=60, window=60):
        return error("Wait a moment before searching again.", 429)
    params = request.get_json(silent=True) if request.method == "POST" else request.args
    if not isinstance(params, (dict, MultiDict)):
        return error("Choose valid search filters.", 400)
    origin = valid_point(params.get("latitude"), params.get("longitude"))
    if origin is None:
        return error("Choose a valid search point.", 400)
    try:
        radius = float(params.get("radius_km", "10"))
    except (ValueError, TypeError):
        return error("Choose a valid radius.", 400)
    if not math.isfinite(radius) or radius not in {1, 5, 10, 20, 50}:
        return error("Choose a radius of 1, 5, 10, 20, or 50 km.", 400)
    category = params.get("category", "all")
    if category not in {"all", "buyer", "farmer", "hauler"}:
        return error("Choose a valid category.", 400)
    search = params.get("q", "")
    municipality = params.get("municipality", "")
    barangay = params.get("barangay", "")
    verified_only = params.get("verified", "false")
    if not all(isinstance(value, str) for value in (search, municipality, barangay, verified_only)):
        return error("Choose valid search filters.", 400)
    search = search.strip().lower()
    municipality = municipality.strip().lower()
    barangay = barangay.strip().lower()
    if len(search) > 100 or len(municipality) > 80 or len(barangay) > 80 or verified_only not in {"true", "false"}:
        return error("Choose valid search filters.", 400)
    accounts = {u["email"]: u for u in list_location_users()
                if u["account_status"] == "active" and u["role"] in LOCATION_TYPES}
    listings = [i for i in list_listings() if
                i.get("moderation_status", "active") == "active" and
                (i.get("type"), i.get("status")) in
                {("product", "available"), ("demand", "open"), ("hauling", "available")}
                and i.get("owner_email") in accounts]
    by_owner = {}
    for listing in listings:
        by_owner.setdefault(listing["owner_email"], []).append(listing)
    results = []
    for email, account in accounts.items():
        role = account["role"]
        if category != "all" and category != role:
            continue
        if verified_only == "true" and account["verification_status"] != "verified":
            continue
        if municipality and municipality not in account.get("municipality", "").lower():
            continue
        if barangay and barangay not in account.get("barangay", "").lower():
            continue
        owned = [i for i in by_owner.get(email, []) if i["type"] ==
                 {"farmer": "product", "buyer": "demand", "hauler": "hauling"}[role]]
        if role != "buyer" and not owned:
            continue
        saved = public_location(account)
        # A listing's coordinates are already rounded by listing validation.
        candidates = owned if role == "farmer" else [owned[0] if owned else None]
        for listing in candidates:
            listed = valid_point(listing.get("latitude"), listing.get("longitude")) if listing else None
            if role == "farmer" and listed:
                point = (round(listed[0], 2), round(listed[1], 2))
                visibility = "approximate"
            elif saved:
                point = (saved["latitude"], saved["longitude"])
                visibility = saved["visibility"]
            elif listed:
                point = (round(listed[0], 2), round(listed[1], 2))
                visibility = "approximate"
            else:
                continue
            distance = distance_km(origin, point)
            if distance > radius:
                continue
            name = account.get("display_name") or account.get({
                "buyer": "business_name", "farmer": "farm_name", "hauler": "service_name"}[role]) or account["name"]
            title = listing.get("title", "") if listing else ""
            location_text = (saved.get("description", "") if saved and visibility == "exact" else "") or \
                (listing.get("location", "") if listing else "")
            haystack = " ".join((name, title, account.get("municipality", ""),
                                account.get("barangay", ""), location_text)).lower()
            if search and search not in haystack:
                continue
            results.append({"id": f"{user_key(email)}:{listing['id'] if listing else 'account'}",
                            "profile_id": user_key(email), "role": role, "name": name,
                            "profile_photo": account.get("profile_photo", ""),
                            "title": title, "listing_id": listing.get("id", "") if listing else "",
                            "latitude": point[0], "longitude": point[1],
                            "visibility": visibility, "distance_km": round(distance, 3),
                            "verification_status": account["verification_status"],
                            "updated_at": listing.get("updated_at", "") if listing else
                                account.get("location_updated_at", ""),
                            "location_description": location_text,
                            "municipality": account.get("municipality", ""),
                            "barangay": account.get("barangay", ""),
                            "contact_number": account.get("contact_number", "") if
                                account.get("contact_visibility") == "public" else "",
                            "price": listing.get("price", "") if listing else "",
                            "rate": listing.get("rate", "") if listing else "",
                            "rate_basis": listing.get("rate_basis", "") if listing else "",
                            "capacity": listing.get("capacity", "") if listing else "",
                            "quantity": listing.get("quantity", "") if listing else "",
                            "unit": listing.get("unit", "") if listing else "",
                            "vehicle_types": account.get("vehicle_types", "") if role == "hauler" else "",
                            "service_areas": account.get("service_areas", "") if role == "hauler" else ""})
    results.sort(key=lambda item: (item["distance_km"], item["id"]))
    return jsonify({"results": results[:100], "total": len(results),
                    "limited": len(results) > 100, "radius_km": radius})


@app.post("/api/me/photos/<kind>")
def upload_profile_photo(kind):
    user, failure = authenticated_user()
    if failure:
        return failure
    if kind not in {"avatar", "cover"}:
        return error("Choose a profile or cover photo.", 400)
    upload = request.files.get("image")
    if upload is None:
        return error("Choose a JPEG, PNG, or WebP image.", 400)
    raw = upload.read(3 * 1024 * 1024 + 1)
    if not raw or len(raw) > 3 * 1024 * 1024:
        return error("Choose an image smaller than 3 MB.", 400)
    try:
        Image.MAX_IMAGE_PIXELS = 12_000_000
        with warnings.catch_warnings():
            warnings.simplefilter("error", Image.DecompressionBombWarning)
            with Image.open(io.BytesIO(raw)) as probe:
                if probe.format not in {"JPEG", "PNG", "WEBP"}:
                    return error("Choose a JPEG, PNG, or WebP image.", 400)
                probe.verify()
            with Image.open(io.BytesIO(raw)) as source:
                source.load()
                if source.width * source.height > 12_000_000:
                    return error("Image dimensions are too large.", 400)
                source = ImageOps.exif_transpose(source)
                source.thumbnail((512, 512) if kind == "avatar" else (1600, 900))
                clean = Image.new("RGB", source.size, "white")
                if source.mode in {"RGBA", "LA"}:
                    rgba = source.convert("RGBA")
                    clean.paste(rgba, mask=rgba.getchannel("A"))
                else:
                    clean.paste(source.convert("RGB"))
                output = io.BytesIO()
                clean.save(output, format="JPEG", quality=85, optimize=True)
    except (UnidentifiedImageError, OSError, ValueError, Image.DecompressionBombError,
            Image.DecompressionBombWarning):
        return error("Choose a valid JPEG, PNG, or WebP image.", 400)
    field = "profile_photo" if kind == "avatar" else "cover_photo"
    profile_id = user_key(user["email"])
    filename = f"{profile_id}_{uuid.uuid4().hex}.jpg"
    PROFILE_UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    target = PROFILE_UPLOAD_DIR / filename
    target.write_bytes(output.getvalue())
    try:
        write_account_fields(user["email"], {field: filename,
            "profile_updated_at": datetime.now(timezone.utc).isoformat()})
    except DatabaseUnavailable:
        target.unlink(missing_ok=True)
        raise
    previous = user.get(field, "")
    if re.fullmatch(r"[0-9a-f]{64}_[0-9a-f]{32}\.jpg", previous):
        (PROFILE_UPLOAD_DIR / previous).unlink(missing_ok=True)
    return jsonify({"photo": filename, "profile_id": profile_id})


@app.delete("/api/me/photos/<kind>")
def remove_profile_photo(kind):
    user, failure = authenticated_user()
    if failure:
        return failure
    if kind not in {"avatar", "cover"}:
        return error("Choose a profile or cover photo.", 400)
    field = "profile_photo" if kind == "avatar" else "cover_photo"
    previous = user.get(field, "")
    write_account_fields(user["email"], {field: "",
        "profile_updated_at": datetime.now(timezone.utc).isoformat()})
    if re.fullmatch(r"[0-9a-f]{64}_[0-9a-f]{32}\.jpg", previous):
        (PROFILE_UPLOAD_DIR / previous).unlink(missing_ok=True)
    return jsonify({"removed": True})


@app.get("/api/profile-images/<profile_id>/<kind>")
def serve_profile_photo(profile_id, kind):
    if not re.fullmatch(r"[0-9a-f]{64}", profile_id) or kind not in {"avatar", "cover"}:
        return error("Image not found.", 404)
    user = read_user_by_id(profile_id)
    if user is None or user.get("account_status", "active") != "active":
        return error("Image not found.", 404)
    filename = user.get("profile_photo" if kind == "avatar" else "cover_photo", "")
    if not re.fullmatch(rf"{profile_id}_[0-9a-f]{{32}}\.jpg", filename):
        return error("Image not found.", 404)
    try:
        return send_from_directory(PROFILE_UPLOAD_DIR, filename, mimetype="image/jpeg")
    except NotFound:
        return error("Image not found.", 404)


@app.get("/api/email-verification/status")
def email_verification_status():
    user, failure = authenticated_user()
    if failure:
        return failure
    return jsonify({"email": user["email"], "email_verified": user.get("email_verified", False),
                    "email_verified_at": user.get("email_verified_at", ""),
                    "identity_verification_status": user.get("verification_status", "unverified")})


@app.post("/api/email-verification/request")
@app.post("/api/email-verification/resend")
def issue_email_otp():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user.get("email_verified", False):
        return error("This email address is already verified.", 409)
    if not otp_secret_ready():
        return error("Email verification is not configured. Contact the administrator.", 503)
    row_key = otp_row_key(user["email"])
    initial_row = read_otp_row(row_key) or {}
    now = int(time.time())
    requested = int(initial_row.get("requested_at", "0") or "0")
    if requested and now < requested + OTP_RESEND_SECONDS:
        remaining = requested + OTP_RESEND_SECONDS - now
        return jsonify({"error": "Wait before requesting another code.", "retry_after": remaining}), 429
    if not claim_otp_rate("send-account", user["email"], 10, 86400) or not claim_otp_rate(
            "send-ip", request.remote_addr or "unknown", 30, 3600):
        return error("Too many verification emails. Try again later.", 429)
    for _ in range(10):
        row = read_otp_row(row_key) or {}
        now = int(time.time())
        requested = int(row.get("requested_at", "0") or "0")
        if requested and now < requested + OTP_RESEND_SECONDS:
            remaining = requested + OTP_RESEND_SECONDS - now
            return jsonify({"error": "Wait before requesting another code.", "retry_after": remaining}), 429
        code = f"{secrets.randbelow(1000000):06d}"
        nonce = secrets.token_hex(16)
        fields = {"email": user["email"], "digest": otp_digest(user["email"], nonce, code),
                  "nonce": nonce, "expires_at": now + OTP_TTL_SECONDS, "requested_at": now,
                  "attempts": 0, "state": "pending"}
        revision = conditional_otp_put(row_key, row.get("revision", ""), fields)
        if not revision:
            continue
        try:
            send_otp_email(user, code)
        except (OSError, smtplib.SMTPException, ValueError):
            # Never leave a usable code when delivery fails. Keep the request time
            # so repeated SMTP failures cannot bypass the cooldown.
            conditional_otp_put(row_key, revision, {"state": "delivery_failed", "digest": ""})
            return error("Email could not be sent. Please try again later.", 503)
        return jsonify({"message": "Verification code sent.", "expires_in": OTP_TTL_SECONDS,
                        "resend_after": OTP_RESEND_SECONDS}), 202
    return error("Another verification request is in progress. Try again.", 409)


@app.post("/api/email-verification/verify")
def verify_email_otp():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user.get("email_verified", False):
        return error("This email address is already verified.", 409)
    data = request.get_json(silent=True)
    code = data.get("code") if isinstance(data, dict) else None
    if not isinstance(code, str) or not re.fullmatch(r"[0-9]{6}", code):
        return error("Enter the six-digit code.", 400)
    if not otp_secret_ready():
        return error("Email verification is not configured. Contact the administrator.", 503)
    if not claim_otp_rate("verify-account", user["email"], 30, 3600) or not claim_otp_rate(
            "verify-ip", request.remote_addr or "unknown", 100, 3600):
        return error("Too many verification attempts. Try again later.", 429)
    row_key = otp_row_key(user["email"])
    for _ in range(10):
        row = read_otp_row(row_key)
        if not row or row.get("state") != "pending" or row.get("email") != user["email"]:
            return error("Request a new verification code.", 410)
        revision = row.get("revision", "")
        now = int(time.time())
        if now >= int(row.get("expires_at", "0") or "0"):
            if conditional_otp_put(row_key, revision, {"state": "expired", "digest": ""}):
                return error("The code expired. Request a new one.", 410)
            continue
        attempts = int(row.get("attempts", "0") or "0")
        if attempts >= 5:
            return error("Too many incorrect codes. Request a new one.", 429)
        expected = otp_digest(user["email"], row.get("nonce", ""), code)
        if not hmac.compare_digest(row.get("digest", ""), expected):
            new_attempts = attempts + 1
            if conditional_otp_put(row_key, revision, {"attempts": new_attempts,
                                                        "state": "blocked" if new_attempts >= 5 else "pending",
                                                        **({"digest": ""} if new_attempts >= 5 else {})}):
                return error("Too many incorrect codes. Request a new one." if new_attempts >= 5
                             else "Incorrect verification code.", 429 if new_attempts >= 5 else 400)
            continue
        if not conditional_otp_put(row_key, revision, {"state": "consumed", "digest": "", "used_at": now}):
            continue
        verified_at = datetime.now(timezone.utc).isoformat()
        write_account_fields(user["email"], {"email_verified": "true", "email_verified_at": verified_at})
        return jsonify({"email_verified": True, "email_verified_at": verified_at})
    return error("Another verification attempt is in progress. Try again.", 409)


@app.get("/api/admin/users")
def admin_users():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    search = request.args.get("q", "").strip().lower()
    role = request.args.get("role", "")
    account_status = request.args.get("account_status", "")
    verification_status = request.args.get("verification_status", "")
    email_verified = request.args.get("email_verified", "")
    if len(search) > 100 or (role and role not in ROLES) or (account_status and account_status not in {"active", "suspended"}) or (verification_status and verification_status not in {"unverified", "pending", "under_review", "verified", "rejected", "needs_correction", "revoked"}) or email_verified not in {"", "true", "false"}:
        return error("Choose valid user filters.", 400)
    users = [item for item in list_users()
             if (not search or search in item["name"].lower() or search in item["email"].lower() or search in item["id"])
             and (not role or item["role"] == role)
             and (not account_status or item["account_status"] == account_status)
             and (not verification_status or item["verification_status"] == verification_status)
             and (not email_verified or item["email_verified"] == (email_verified == "true"))]
    return jsonify({"users": users})


@app.get("/api/admin/users/<path:email>")
def admin_user_detail(email):
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    email = email.strip().lower()
    target = read_user(email) if EMAIL_RE.fullmatch(email) else None
    if target is None:
        return error("Account not found.", 404)
    safe = {key: target.get(key) for key in ("name", "email", "role", "verification_status",
             "verification_note", "verification_reason", "account_status", "email_verified",
             "email_verified_at", "created_at")}
    safe["id"] = user_key(email)
    listings = [item for item in list_listings() if item.get("owner_email") == email]
    reports = [item for item in list_reports()
               if item.get("reported_email") == email or item.get("reporter_email") == email]
    return jsonify({"user": safe, "listings": listings, "reports": reports})


@app.patch("/api/admin/users/role")
def admin_change_role():
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    data = request.get_json(silent=True) or {}
    if not isinstance(data, dict):
        return error("Enter a valid account and role.", 400)
    email = data.get("email")
    role = data.get("role")
    if not isinstance(email, str) or not isinstance(role, str):
        return error("Enter a valid account and role.", 400)
    email = email.strip().lower()
    if not EMAIL_RE.fullmatch(email) or role not in PUBLIC_ROLES:
        return error("Enter a valid account and role.", 400)
    if email == admin["email"] and role != "admin":
        return error("You cannot remove your own admin role.", 400)
    with registration_lock:
        target = read_user(email)
        if target is None:
            return error("Account not found.", 404)
        if target["role"] == "admin":
            return error("Administrator roles are managed by the provisioning script.", 403)
        write_role(email, role)
    write_audit(admin, "user_role_changed", "user", email, f"Role set to {role}")
    return jsonify({"message": "Role updated.", "email": email, "role": role})


@app.post("/api/verification")
def request_verification():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] == "admin":
        return error("Administrator accounts do not submit verification requests.", 403)
    if user.get("verification_status") in {"pending", "under_review"}:
        return error("Your request is already pending.", 409)
    data = request.get_json(silent=True)
    note = data.get("note") if isinstance(data, dict) else None
    if not isinstance(note, str) or not 10 <= len(note.strip()) <= 500:
        return error("Describe your farming, buying, or hauling activity in 10 to 500 characters.", 400)
    write_account_fields(user["email"], {"verification_status": "pending",
                    "verification_note": note.strip(), "verification_reason": ""})
    return jsonify({"verification_status": "pending"}), 201


@app.get("/api/admin/verifications")
def admin_verifications():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    return jsonify({"requests": [u for u in list_users()
                                if u["verification_status"] in {"pending", "under_review"}]})


@app.patch("/api/admin/verifications/<path:email>")
def decide_verification(email):
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    data = request.get_json(silent=True)
    decision = data.get("decision") if isinstance(data, dict) else None
    reason = data.get("reason", "") if isinstance(data, dict) else ""
    if decision not in {"under_review", "verified", "rejected", "needs_correction", "revoked"} or not isinstance(reason, str) or len(reason) > 500 or (decision in {"rejected", "needs_correction", "revoked"} and not reason.strip()):
        return error("Choose a decision and provide a reason for rejection, correction, or revocation.", 400)
    email = email.strip().lower()
    target = read_user(email) if EMAIL_RE.fullmatch(email) else None
    if target is None:
        return error("Account not found.", 404)
    current_status = target.get("verification_status")
    if decision == "revoked":
        if current_status != "verified":
            return error("Only an approved verification can be revoked.", 409)
    elif current_status not in {"pending", "under_review"}:
        return error("No reviewable request for this account.", 409)
    write_account_fields(email, {"verification_status": decision,
        "verification_reason": reason.strip(), "verification_note": ""})
    write_audit(admin, f"verification_{decision}", "user", email, reason.strip())
    notify_account(email, "Verification update", f"Your verification status is now {decision.replace('_', ' ')}.", "verification")
    return jsonify({"email": email, "verification_status": decision})


@app.patch("/api/admin/users/status")
def admin_account_status():
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    data = request.get_json(silent=True)
    email = data.get("email") if isinstance(data, dict) else None
    status = data.get("status") if isinstance(data, dict) else None
    reason = data.get("reason") if isinstance(data, dict) else None
    if not isinstance(email, str) or not EMAIL_RE.fullmatch(email.strip().lower()) or status not in {"active", "suspended"} or not isinstance(reason, str) or not 5 <= len(reason.strip()) <= 500:
        return error("Enter a valid account, status, and reason of 5 to 500 characters.", 400)
    email = email.strip().lower()
    if email == admin["email"] and status == "suspended":
        return error("You cannot suspend your own account.", 400)
    target = read_user(email)
    if target is None:
        return error("Account not found.", 404)
    if target.get("account_status", "active") == status:
        return error("Account already has that status.", 409)
    write_account_fields(email, {"account_status": status, "session_version": uuid.uuid4().hex})
    write_audit(admin, "account_suspended" if status == "suspended" else "account_reactivated",
                "user", email, reason.strip())
    notify_account(email, "Account status update", f"Your account is now {status}.", "account")
    return jsonify({"email": email, "account_status": status})


@app.get("/api/notifications")
def my_notifications():
    user, failure = authenticated_user()
    if failure:
        return failure
    items = list_notifications(user["email"])
    return jsonify({"notifications": items[:100],
                    "unread_count": sum(item.get("read") != "true" for item in items)})


@app.patch("/api/notifications/<notification_id>/read")
def read_notification(notification_id):
    user, failure = authenticated_user()
    if failure:
        return failure
    if not re.fullmatch(r"[0-9a-f]{32}", notification_id):
        return error("Notification not found.", 404)
    if not mark_notification_read(notification_id, user["email"]):
        return error("Notification not found.", 404)
    return jsonify({"id": notification_id, "read": True})


@app.post("/api/notifications/read-all")
def read_all_notifications():
    user, failure = authenticated_user()
    if failure:
        return failure
    unread = [item for item in list_notifications(user["email"])
              if item.get("read") != "true"]
    for item in unread:
        if not mark_notification_read(item["id"], user["email"]):
            raise DatabaseUnavailable("Notification changed during bulk update")
    return jsonify({"marked_read": len(unread)})


@app.post("/api/security/incidents")
def report_security_incident():
    user, failure = authenticated_user()
    if failure:
        return failure
    data = request.get_json(silent=True)
    description = data.get("description") if isinstance(data, dict) else None
    if not isinstance(description, str) or not 10 <= len(description.strip()) <= 1000:
        return error("Describe the incident in 10 to 1000 characters.", 400)
    now = datetime.now(timezone.utc).isoformat()
    item = {"id": uuid.uuid4().hex, "reporter_email": user["email"],
            "listing_id": "", "reported_email": "", "listing_title": "Security incident",
            "category": "suspicious_activity", "description": description.strip(),
            "status": "pending", "admin_note": "", "created_at": now,
            "updated_at": now, "report_type": "security_incident"}
    write_report(item)
    record_security_event(user, "security_incident_reported")
    return jsonify({"id": item["id"], "status": "pending"}), 201


@app.post("/api/reports")
def create_report():
    user, failure = authenticated_user()
    if failure:
        return failure
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error("Enter report details.", 400)
    listing_id = data.get("listing_id")
    category = data.get("category")
    description = data.get("description")
    if not isinstance(listing_id, str) or not re.fullmatch(r"[0-9a-f]{32}", listing_id):
        return error("Choose a valid listing.", 400)
    if category not in REPORT_CATEGORIES or not isinstance(description, str) or not 10 <= len(description.strip()) <= 1000:
        return error("Choose a category and describe the concern in 10 to 1000 characters.", 400)
    listing = read_listing(listing_id)
    if listing is None:
        return error("Listing not found.", 404)
    now = datetime.now(timezone.utc).isoformat()
    item = {"id": uuid.uuid4().hex, "reporter_email": user["email"],
            "listing_id": listing_id, "reported_email": listing["owner_email"],
            "listing_title": listing["title"], "category": category,
            "description": description.strip(), "status": "pending",
            "admin_note": "", "created_at": now, "updated_at": now}
    write_report(item)
    return jsonify({"id": item["id"], "status": "pending"}), 201


@app.get("/api/reports/mine")
def my_reports():
    user, failure = authenticated_user()
    if failure:
        return failure
    reports = []
    for item in list_reports():
        if item.get("reporter_email") == user["email"]:
            reports.append({key: value for key, value in item.items()
                            if key not in {"admin_note", "reported_email"}})
    return jsonify({"reports": reports})


@app.get("/api/admin/reports")
def admin_reports():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    return jsonify({"reports": list_reports()})


@app.patch("/api/admin/reports/<report_id>")
def decide_report(report_id):
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    data = request.get_json(silent=True)
    status = data.get("status") if isinstance(data, dict) else None
    note = data.get("note") if isinstance(data, dict) else None
    if status not in {"under_review", "resolved", "dismissed"} or not isinstance(note, str) or not 5 <= len(note.strip()) <= 1000:
        return error("Choose a status and enter an administrative note.", 400)
    item = next((report for report in list_reports() if report.get("id") == report_id), None)
    if item is None:
        return error("Report not found.", 404)
    item["status"] = status
    item["admin_note"] = note.strip()
    item["updated_at"] = datetime.now(timezone.utc).isoformat()
    write_report(item)
    write_audit(user, f"report_{status}", "report", report_id, note.strip())
    notify_account(item["reporter_email"], "Report update",
                   f"Your report is now {status.replace('_', ' ')}.",
                   "security" if item.get("report_type") == "security_incident" else "report")
    return jsonify({"id": report_id, "status": status})


@app.get("/api/admin/activity")
def admin_activity():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    try:
        limit = int(request.args.get("limit", "100"))
    except ValueError:
        return error("Choose a valid activity limit.", 400)
    if not 1 <= limit <= 500:
        return error("Choose an activity limit from 1 to 500.", 400)
    return jsonify({"activities": list_audit(limit)})


@app.get("/api/listings")
def get_listings():
    user, failure = authenticated_user()
    if failure:
        return failure
    kind = request.args.get("type")
    if kind and kind not in LISTING_ROLES:
        return error("Unknown listing type.", 400)
    listings = list_listings(kind)
    accounts = {account["email"]: account for account in list_users()}
    verified_emails = {email for email, account in accounts.items()
                       if account.get("verification_status") == "verified" and account.get("account_status", "active") == "active"}
    if user["role"] != "admin":
        listings = [item for item in listings
                    if accounts.get(item.get("owner_email"), {}).get("account_status", "active") == "active"
                    and (item.get("moderation_status", "active") == "active" or item.get("owner_email") == user["email"])]
    for item in listings:
        item["owner_verified"] = item.get("owner_email") in verified_emails
        item["is_owner"] = item.get("owner_email") == user["email"]
        if item.get("owner_email"):
            item["owner_profile_id"] = user_key(item["owner_email"])
        if not item["is_owner"] and user["role"] != "admin":
            item.pop("owner_email", None)
    return jsonify({"listings": listings})


@app.get("/api/admin/listings")
def admin_listings():
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    kind = request.args.get("type", "")
    if kind and kind not in LISTING_ROLES:
        return error("Unknown listing type.", 400)
    listings = list_listings(kind or None)
    report_counts = {}
    for report in list_reports():
        listing_id = report.get("listing_id")
        report_counts[listing_id] = report_counts.get(listing_id, 0) + 1
    for item in listings:
        item["moderation_status"] = item.get("moderation_status", "active")
        item["report_count"] = report_counts.get(item["id"], 0)
    return jsonify({"listings": listings})


@app.patch("/api/admin/listings/<listing_id>/moderation")
def moderate_listing(listing_id):
    admin, failure = authenticated_user()
    if failure:
        return failure
    if admin["role"] != "admin":
        return error("Admin access required.", 403)
    data = request.get_json(silent=True)
    action = data.get("action") if isinstance(data, dict) else None
    reason = data.get("reason") if isinstance(data, dict) else None
    if action not in {"deactivate", "restore"} or not isinstance(reason, str) or not 5 <= len(reason.strip()) <= 500:
        return error("Choose deactivate or restore and provide a reason of 5 to 500 characters.", 400)
    item = read_listing(listing_id)
    if item is None:
        return error("Listing not found.", 404)
    status = "inactive" if action == "deactivate" else "active"
    if item.get("moderation_status", "active") == status:
        return error("Listing already has that moderation status.", 409)
    item.update({"moderation_status": status, "moderation_reason": reason.strip(),
                 "moderated_by": admin["email"], "moderated_at": datetime.now(timezone.utc).isoformat()})
    write_listing(item)
    write_audit(admin, f"listing_{action}", "listing", listing_id, reason.strip())
    notify_account(item["owner_email"], "Listing moderation update",
                   f"Your listing is now {status}.", "listing")
    return jsonify({"id": listing_id, "moderation_status": status})


@app.post("/api/listings")
def create_listing():
    user, failure = authenticated_user()
    if failure:
        return failure
    data = request.get_json(silent=True)
    if not isinstance(data, dict) or data.get("type") not in LISTING_ROLES:
        return error("Choose a listing type.", 400)
    kind = data["type"]
    if user["role"] != LISTING_ROLES[kind]:
        return error("Your account cannot create this listing type.", 403)
    fields, problem = validate_listing(data, kind)
    if problem:
        return error(problem, 400)
    now = datetime.now(timezone.utc).isoformat()
    item = {**fields, "id": uuid.uuid4().hex, "type": kind,
            "owner_email": user["email"], "owner_name": user["name"],
            "created_at": now, "updated_at": now}
    write_listing(item)
    return jsonify({"listing": item}), 201


@app.patch("/api/listings/<listing_id>")
def update_listing(listing_id):
    user, failure = authenticated_user()
    if failure:
        return failure
    item = read_listing(listing_id)
    if item is None:
        return error("Listing not found.", 404)
    if item["owner_email"] != user["email"]:
        return error("You cannot change this listing.", 403)
    data = request.get_json(silent=True)
    fields, problem = validate_listing(data, item["type"])
    if problem:
        return error(problem, 400)
    item.update(fields)
    item["updated_at"] = datetime.now(timezone.utc).isoformat()
    write_listing(item)
    return jsonify({"listing": item})


@app.delete("/api/listings/<listing_id>")
def delete_listing(listing_id):
    user, failure = authenticated_user()
    if failure:
        return failure
    item = read_listing(listing_id)
    if item is None:
        return error("Listing not found.", 404)
    if item["owner_email"] != user["email"]:
        return error("You cannot remove this listing.", 403)
    try:
        response = requests.delete(listing_url(listing_id), timeout=5)
        response.raise_for_status()
    except requests.RequestException as exc:
        raise DatabaseUnavailable from exc
    return jsonify({"message": "Listing removed."})


@app.get("/api/admin/summary")
def admin_summary():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    users = list_users()
    listings = list_listings()
    reports = list_reports()
    registration_months = [registration_month(u.get("created_at", "")) for u in users]
    months = sorted({month for month in registration_months if month})
    return jsonify({
        "users_by_role": {role: sum(u["role"] == role for u in users) for role in ROLES},
        "listings_by_type": {kind: sum(i["type"] == kind for i in listings) for kind in LISTING_ROLES},
        "reports_by_status": {status: sum(r.get("status") == status for r in reports)
                              for status in ("pending", "under_review", "resolved", "dismissed")},
        "verification_by_status": {status: sum(u["verification_status"] == status for u in users)
                                   for status in ("unverified", "pending", "under_review", "verified", "rejected", "needs_correction", "revoked")},
        "registration_by_month": {month: registration_months.count(month) for month in months},
        "undated_accounts": registration_months.count(None),
        "registered_users_include_admins": True,
        "reports_by_category": {category: sum(r.get("category") == category for r in reports)
                                for category in sorted({r.get("category", "other") for r in reports})},
        "total_users": len(users), "total_listings": len(listings), "total_reports": len(reports),
        "email_verified_accounts": sum(u["email_verified"] is True for u in users),
        "unknown_email_status": sum(u["email_verified"] is None for u in users),
        "identity_verified_accounts": sum(u["verification_status"] == "verified" for u in users),
        "pending_verification_requests": sum(u["verification_status"] in {"pending", "under_review"} for u in users),
        "active_accounts": sum(u["account_status"] == "active" for u in users),
        "suspended_accounts": sum(u["account_status"] == "suspended" for u in users),
        "unknown_account_status": sum(u["account_status"] not in {"active", "suspended"} for u in users),
        "active_product_listings": sum(i["type"] == "product" and i.get("status") == "available" and i.get("moderation_status", "active") == "active" for i in listings),
        "open_buyer_demands": sum(i["type"] == "demand" and i.get("status") == "open" and i.get("moderation_status", "active") == "active" for i in listings),
        "available_hauling_services": sum(i["type"] == "hauling" and i.get("status") == "available" and i.get("moderation_status", "active") == "active" for i in listings),
        "pending_reports": sum(r.get("status") == "pending" for r in reports),
        "resolved_reports": sum(r.get("status") == "resolved" for r in reports),
    })


@app.get("/api/health")
def health():
    return jsonify({"status": "ok"})


@app.get("/api/health/hbase")
def health_hbase():
    try:
        for table in REQUIRED_TABLES:
            response = requests.get(f"{HBASE_URL}/{table}/schema", timeout=5)
            response.raise_for_status()
    except requests.RequestException:
        return error("HBase REST or a required CocoMart table is unavailable.", 503)
    return jsonify({"status": "ok"})


@app.get("/api/admin/health")
def admin_health():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] != "admin":
        return error("Admin access required.", 403)
    try:
        for table in REQUIRED_TABLES:
            response = requests.get(f"{HBASE_URL}/{table}/schema", timeout=5)
            response.raise_for_status()
        database = "operational"
    except requests.RequestException:
        database = "unavailable"
    return jsonify({
        "checked_at": datetime.now(timezone.utc).isoformat(),
        "api": "operational",
        "hbase": database,
        "email": "configured" if otp_secret_ready() else "unknown",
    })


@app.get("/")
@app.get("/<path:asset_path>")
def web_application(asset_path=""):
    """Serve the built Flutter app and API from one private HTTPS origin."""
    if asset_path.startswith("api/") or asset_path == "api":
        return error("Endpoint not found.", 404)
    if not (WEB_BUILD_DIR / "index.html").is_file():
        return error("Web build is unavailable. Run flutter build web.", 503)
    if asset_path:
        try:
            return send_from_directory(WEB_BUILD_DIR, asset_path)
        except NotFound:
            if "." in Path(asset_path).name:
                raise
    response = make_response(send_from_directory(WEB_BUILD_DIR, "index.html"))
    response.headers["Cache-Control"] = "no-cache"
    return response


if __name__ == "__main__":
    app.run(host=os.getenv("FLASK_HOST", "127.0.0.1"),
            port=int(os.getenv("FLASK_PORT", "5000")))
