"""Local Flask authentication API backed by HBase Stargate."""

import base64
import hashlib
import hmac
import html
import math
import os
import re
import secrets
import smtplib
import ssl
import threading
import time
import uuid
from collections import deque
from datetime import datetime, timezone
from email.message import EmailMessage
from email.utils import formataddr
from urllib.parse import quote

import requests
from flask import Flask, jsonify, request
from flask_cors import CORS
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer
from werkzeug.security import check_password_hash, generate_password_hash

try:
    from dotenv import load_dotenv

    load_dotenv()
except ImportError:
    pass


HBASE_URL = os.getenv("HBASE_REST_URL", "http://127.0.0.1:8080").rstrip("/")
SECRET_KEY = os.getenv("FLASK_SECRET_KEY", "")
if len(SECRET_KEY) < 32 or SECRET_KEY == "change-me" or SECRET_KEY.startswith("replace-"):
    raise RuntimeError("Set FLASK_SECRET_KEY to a long random value in backend/.env")

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = 64 * 1024
# Flutter chooses an ephemeral port when `flutter run` omits --web-port.
# Keep the default restricted to local browser origins; deployments can set
# an explicit comma-separated list with CORS_ORIGINS.
CORS_ORIGINS = [origin.strip() for origin in os.getenv("CORS_ORIGINS", "").split(",") if origin.strip()]
if not CORS_ORIGINS:
    CORS_ORIGINS = [r"^http://(?:localhost|127\.0\.0\.1):\d+$"]
CORS(app, resources={r"/api/*": {"origins": CORS_ORIGINS}})
signer = URLSafeTimedSerializer(SECRET_KEY, salt="copramart-auth-v1")
registration_lock = threading.Lock()
rate_limit_lock = threading.Lock()
auth_attempts = {}
EMAIL_RE = re.compile(r"^[^\s@]+@[^\s@]+\.[^\s@]+$")
TOKEN_MAX_AGE = 3600
ROLES = {"farmer", "buyer", "hauler", "admin"}
PUBLIC_ROLES = {"farmer", "buyer", "hauler"}
LISTING_ROLES = {"product": "farmer", "demand": "buyer", "hauling": "hauler"}
LISTING_STATUSES = {
    "product": {"available", "reserved", "sold"},
    "demand": {"open", "fulfilled", "closed"},
    "hauling": {"available", "unavailable"},
}
REPORT_CATEGORIES = {"fake_account", "suspicious_buyer", "misleading_price", "incorrect_product", "false_transport", "inappropriate_listing", "other"}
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
    return {
        base64.b64decode(cell["column"], validate=True).decode("utf-8"):
        base64.b64decode(cell["$"], validate=True).decode("utf-8")
        for cell in cells
    }


def account_role(values):
    role = values.get("account:role", "farmer")
    return role if role in ROLES else "farmer"


def read_user(email):
    try:
        response = requests.get(row_url(email), headers={"Accept": "application/json"}, timeout=5)
        if response.status_code == 404:
            return None
        response.raise_for_status()
        cells = response.json()["Row"][0]["Cell"]
        values = decode_cells(cells)
        return {
            "name": values["account:name"],
            "email": values["account:email"],
            "password_hash": values["account:password_hash"],
            "role": account_role(values),
            "verification_status": values.get("account:verification_status", "unverified"),
            "verification_note": values.get("account:verification_note", ""),
            "verification_reason": values.get("account:verification_reason", ""),
            "account_status": values.get("account:account_status", "active"),
            "email_verified": values.get("account:email_verified", "false") == "true",
            "email_verified_at": values.get("account:email_verified_at", ""),
        }
    except (requests.RequestException, ValueError, KeyError, IndexError) as exc:
        raise DatabaseUnavailable from exc


def write_user(name, email, password_hash, role="farmer"):
    cells = [
        {"column": encode(column), "$": encode(value)}
        for column, value in (
            ("account:name", name),
            ("account:email", email),
            ("account:password_hash", password_hash),
            ("account:role", role),
            ("account:verification_status", "unverified"),
            ("account:account_status", "active"),
            ("account:email_verified", "false"),
            ("account:email_verified_at", ""),
        )
    ]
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


def send_otp_email(user, code):
    host = os.environ["SMTP_HOST"].strip()
    port = int(os.environ["SMTP_PORT"])
    sender = os.environ["SMTP_FROM_EMAIL"].strip()
    message = EmailMessage()
    message["Subject"] = "CocoMart — Verify Your Email Address"
    message["From"] = formataddr((os.environ["SMTP_FROM_NAME"].strip(), sender))
    message["To"] = user["email"]
    message.set_content(
        f"Hello {user['name']},\n\nYour CocoMart email verification code is {code}. "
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
        <p>Hello {name},</p><p>Enter this code in your CocoMart profile:</p>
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
                    "account_status": values.get("account:account_status", "active"),
                })
        return sorted(users, key=lambda user: user["email"])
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
    if len(password) < 8:
        return error("Password must have at least 8 characters.", 400)
    if not isinstance(role, str) or role not in PUBLIC_ROLES:
        return error("Choose Farmer, Buyer, or Hauling Provider.", 400)
    with registration_lock:
        if read_user(email) is not None:
            return error("Email is already registered.", 409)
        write_user(name, email, generate_password_hash(password), role=role)
    return jsonify({"message": "Account created. Please log in."}), 201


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
    if user is None or not check_password_hash(user["password_hash"], password):
        return error("Incorrect email or password.", 401)
    if user.get("account_status") == "suspended":
        return error("This account is suspended.", 403)
    clear_auth_attempts("login", email)
    return jsonify({"token": signer.dumps(email), "user": {
        "name": user["name"], "email": email, "role": user["role"],
        "verification_status": user.get("verification_status", "unverified"),
        "email_verified": user.get("email_verified", False),
        "email_verified_at": user.get("email_verified_at", ""),
    }})


def authenticated_user():
    authorization = request.headers.get("Authorization", "")
    if not authorization.startswith("Bearer "):
        return None, error("Please log in.", 401)
    try:
        email = signer.loads(authorization[7:], max_age=TOKEN_MAX_AGE)
    except SignatureExpired:
        return None, error("Your session expired. Please log in again.", 401)
    except BadSignature:
        return None, error("Invalid session. Please log in again.", 401)
    user = read_user(email)
    if user is None:
        return None, error("Account no longer exists.", 401)
    if user.get("account_status") == "suspended":
        return None, error("This account is suspended.", 403)
    return user, None


@app.get("/api/me")
def me():
    user, failure = authenticated_user()
    if failure:
        return failure
    return jsonify({"name": user["name"], "email": user["email"], "role": user["role"],
                    "verification_status": user.get("verification_status", "unverified"),
                    "verification_reason": user.get("verification_reason", ""),
                    "email_verified": user.get("email_verified", False),
                    "email_verified_at": user.get("email_verified_at", "")})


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
    return jsonify({"users": list_users()})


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
    if not EMAIL_RE.fullmatch(email) or role not in ROLES:
        return error("Enter a valid account and role.", 400)
    if email == admin["email"] and role != "admin":
        return error("You cannot remove your own admin role.", 400)
    with registration_lock:
        if read_user(email) is None:
            return error("Account not found.", 404)
        write_role(email, role)
    return jsonify({"message": "Role updated.", "email": email, "role": role})


@app.post("/api/verification")
def request_verification():
    user, failure = authenticated_user()
    if failure:
        return failure
    if user["role"] == "admin":
        return error("Administrator accounts do not submit verification requests.", 403)
    if user.get("verification_status") == "pending":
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
    return jsonify({"requests": [u for u in list_users() if u["verification_status"] == "pending"]})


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
    if decision not in {"verified", "rejected"} or not isinstance(reason, str) or len(reason) > 500 or (decision == "rejected" and not reason.strip()):
        return error("Choose approve or reject and provide a reason for rejection.", 400)
    email = email.strip().lower()
    target = read_user(email) if EMAIL_RE.fullmatch(email) else None
    if target is None:
        return error("Account not found.", 404)
    if target.get("verification_status") != "pending":
        return error("No pending request for this account.", 409)
    write_account_fields(email, {"verification_status": decision,
        "verification_reason": reason.strip(), "verification_note": ""})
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
    if not isinstance(email, str) or not EMAIL_RE.fullmatch(email.strip().lower()) or status not in {"active", "suspended"}:
        return error("Enter a valid account and status.", 400)
    email = email.strip().lower()
    if email == admin["email"] and status == "suspended":
        return error("You cannot suspend your own account.", 400)
    if read_user(email) is None:
        return error("Account not found.", 404)
    write_account_fields(email, {"account_status": status})
    return jsonify({"email": email, "account_status": status})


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
    return jsonify({"id": report_id, "status": status})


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
                       if account["verification_status"] == "verified" and account["account_status"] == "active"}
    if user["role"] != "admin":
        listings = [item for item in listings if accounts.get(item.get("owner_email"), {}).get("account_status", "active") == "active"]
    for item in listings:
        item["owner_verified"] = item.get("owner_email") in verified_emails
        item["is_owner"] = item.get("owner_email") == user["email"]
        if not item["is_owner"] and user["role"] != "admin":
            item.pop("owner_email", None)
    return jsonify({"listings": listings})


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
    if item["owner_email"] != user["email"] and user["role"] != "admin":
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
    if item["owner_email"] != user["email"] and user["role"] != "admin":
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
    return jsonify({"users_by_role": {role: sum(u["role"] == role for u in users) for role in ROLES},
                    "listings_by_type": {kind: sum(i["type"] == kind for i in listings) for kind in LISTING_ROLES},
                    "reports_by_status": {status: sum(r.get("status") == status for r in reports) for status in {"pending", "under_review", "resolved", "dismissed"}},
                    "total_users": len(users), "total_listings": len(listings), "total_reports": len(reports)})


@app.get("/api/health")
def health():
    return jsonify({"status": "ok"})


@app.get("/api/health/hbase")
def health_hbase():
    try:
        for table in ("app_users", "app_listings", "app_reports", "app_email_otps", "app_email_rate_limits"):
            response = requests.get(f"{HBASE_URL}/{table}/schema", timeout=5)
            response.raise_for_status()
    except requests.RequestException:
        return error("HBase REST or a required table is unavailable. Check app_users, app_listings, app_reports, app_email_otps, and app_email_rate_limits.", 503)
    return jsonify({"status": "ok"})


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000)
