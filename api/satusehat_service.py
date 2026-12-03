import json
import os
import re
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from typing import Any, Callable, Dict, List, Optional, Tuple


DEFAULT_SATUSEHAT_AUTH_URL = (
    "https://api-satusehat-stg.dto.kemkes.go.id/oauth2/v1/accesstoken"
)
DEFAULT_SATUSEHAT_BASE_URL = (
    "https://api-satusehat-stg.dto.kemkes.go.id/fhir-r4/v1"
)
DEFAULT_SATUSEHAT_MASTERDATA_URL = (
    "https://api-satusehat-stg.dto.kemkes.go.id/masterdata/v1"
)

_INDONESIAN_MONTHS = {
    "januari": 1,
    "februari": 2,
    "maret": 3,
    "april": 4,
    "mei": 5,
    "juni": 6,
    "juli": 7,
    "agustus": 8,
    "september": 9,
    "oktober": 10,
    "november": 11,
    "desember": 12,
}


class SatuSehatError(Exception):
    """Structured error untuk kegagalan autentikasi, validasi Dukcapil/FHIR, koneksi, atau API."""

    def __init__(
        self,
        message: str,
        *,
        error_type: str = "api_error",
        status_code: int = 502,
        details: Optional[Any] = None,
    ) -> None:
        super().__init__(message)
        self.message = message
        self.error_type = error_type
        self.status_code = status_code
        self.details = details


@dataclass
class SatuSehatConfig:
    client_id: str
    client_secret: str
    org_id: str
    auth_url: str
    base_url: str
    masterdata_url: str = DEFAULT_SATUSEHAT_MASTERDATA_URL


def _derive_masterdata_url(base_url: str) -> str:
    cleaned = base_url.rstrip("/")
    if "/fhir-r4/" in cleaned:
        origin = cleaned.split("/fhir-r4/", 1)[0]
        return f"{origin}/masterdata/v1"
    return DEFAULT_SATUSEHAT_MASTERDATA_URL


def _load_env_defaults() -> None:
    """Memuat variabel dari file .env ke os.environ bila belum disetel di environment proses."""
    api_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(api_dir)
    for env_path in (os.path.join(root_dir, ".env"), os.path.join(api_dir, ".env")):
        if not os.path.isfile(env_path):
            continue
        try:
            with open(env_path, "r", encoding="utf-8") as f:
                for raw_line in f:
                    line = raw_line.strip()
                    if not line or line.startswith("#") or "=" not in line:
                        continue
                    key, value = line.split("=", 1)
                    key = key.strip()
                    value = value.strip().strip('"').strip("'")
                    if key and key not in os.environ:
                        os.environ[key] = value
        except OSError:
            pass


def load_satusehat_config() -> SatuSehatConfig:
    _load_env_defaults()
    client_id = os.environ.get("SATUSEHAT_CLIENT_ID", "").strip()
    client_secret = os.environ.get("SATUSEHAT_CLIENT_SECRET", "").strip()
    org_id = os.environ.get("SATUSEHAT_ORG_ID", "").strip()
    auth_url = (
        os.environ.get("SATUSEHAT_AUTH_URL", DEFAULT_SATUSEHAT_AUTH_URL).strip()
        or DEFAULT_SATUSEHAT_AUTH_URL
    )
    base_url = (
        os.environ.get("SATUSEHAT_BASE_URL", DEFAULT_SATUSEHAT_BASE_URL).strip()
        or DEFAULT_SATUSEHAT_BASE_URL
    ).rstrip("/")
    masterdata_url = (
        os.environ.get("SATUSEHAT_MASTERDATA_URL", "").strip()
        or _derive_masterdata_url(base_url)
    ).rstrip("/")

    missing = [
        name
        for name, val in (
            ("SATUSEHAT_CLIENT_ID", client_id),
            ("SATUSEHAT_CLIENT_SECRET", client_secret),
            ("SATUSEHAT_ORG_ID", org_id),
        )
        if not val
    ]
    if missing:
        raise SatuSehatError(
            f"Konfigurasi SATUSEHAT di .env belum lengkap: {', '.join(missing)}",
            error_type="config_error",
            status_code=500,
        )

    return SatuSehatConfig(
        client_id=client_id,
        client_secret=client_secret,
        org_id=org_id,
        auth_url=auth_url,
        base_url=base_url,
        masterdata_url=masterdata_url,
    )


def normalize_nik(nik: str) -> str:
    cleaned = re.sub(r"\s+", "", str(nik or ""))
    if not re.fullmatch(r"\d{16}", cleaned):
        raise SatuSehatError(
            "NIK wajib terdiri dari tepat 16 digit angka.",
            error_type="validation_error",
            status_code=422,
        )
    return cleaned


def normalize_gender(gender: str) -> str:
    g = str(gender or "").strip().lower()
    if g in ("male", "m", "l", "laki-laki", "laki", "pria"):
        return "male"
    if g in ("female", "f", "p", "perempuan", "wanita"):
        return "female"
    raise SatuSehatError(
        "Jenis kelamin wajib dipilih (Laki-laki atau Perempuan).",
        error_type="validation_error",
        status_code=422,
    )


def normalize_birth_date(birth_date: str) -> str:
    raw = str(birth_date or "").strip()
    if not raw:
        raise SatuSehatError(
            "Tanggal lahir wajib diisi.",
            error_type="validation_error",
            status_code=422,
        )

    # ISO YYYY-MM-DD
    if re.fullmatch(r"\d{4}-\d{2}-\d{2}", raw):
        return raw

    # DD/MM/YYYY atau DD-MM-YYYY
    m_num = re.fullmatch(r"(\d{1,2})[/-](\d{1,2})[/-](\d{4})", raw)
    if m_num:
        day, month, year = int(m_num.group(1)), int(m_num.group(2)), int(m_num.group(3))
        if 1 <= month <= 12 and 1 <= day <= 31:
            return f"{year:04d}-{month:02d}-{day:02d}"

    # Format Indonesia: "15 Mei 1998"
    parts = raw.split()
    if len(parts) == 3 and parts[0].isdigit() and parts[2].isdigit():
        month_num = _INDONESIAN_MONTHS.get(parts[1].lower())
        if month_num:
            day = int(parts[0])
            year = int(parts[2])
            if 1 <= day <= 31:
                return f"{year:04d}-{month_num:02d}-{day:02d}"

    raise SatuSehatError(
        "Format tanggal lahir tidak valid. Gunakan tanggal yang valid (YYYY-MM-DD atau dd Bulan yyyy).",
        error_type="validation_error",
        status_code=422,
    )


def normalize_marital_status(status: Optional[str]) -> Optional[Tuple[str, str]]:
    s = str(status or "").strip().lower()
    if not s:
        return None
    if "belum" in s or s in ("u", "unmarried", "s", "single", "never married", "tidak kawin"):
        return ("U", "Unmarried")
    if "cerai mati" in s or s in ("w", "widowed", "janda", "duda"):
        return ("W", "Widowed")
    if "cerai" in s or s in ("d", "divorced"):
        return ("D", "Divorced")
    if "menikah" in s or "kawin" in s or s in ("m", "married"):
        return ("M", "Married")
    return None


def _pad_rt_rw(val: Optional[str]) -> str:
    digits = re.sub(r"\D", "", str(val or ""))
    if not digits:
        return ""
    return digits.zfill(3)[:3]


def _extract_numeric_code(val: Optional[str]) -> str:
    raw = str(val or "").strip()
    if re.fullmatch(r"\d+", raw):
        return raw
    return ""


def _normalize_region_name(name: str, *, strip_prefixes: Tuple[str, ...] = ()) -> str:
    cleaned = re.sub(r"[.\-]+", " ", str(name or "").strip().lower())
    cleaned = re.sub(r"\s+", " ", cleaned).strip()
    for prefix in strip_prefixes:
        if cleaned.startswith(prefix + " "):
            cleaned = cleaned[len(prefix) + 1 :].strip()
    return cleaned


def _format_city_display_name(raw_name: str) -> str:
    s = str(raw_name or "").strip()
    if not s:
        return ""
    # Hilangkan awalan "KAB. " / "KABUPATEN " untuk tampilan city yang ringkas bila nama kapital semua
    stripped = re.sub(r"^(KABUPATEN|KAB\.?)\s+", "", s, flags=re.IGNORECASE).strip()
    return stripped.title() if stripped.isupper() else stripped


def build_fhir_patient_payload(
    *,
    nik: str,
    name: str,
    gender: str,
    birth_date: str,
    org_id: str = "",
    birth_place: Optional[str] = None,
    phone: Optional[str] = None,
    email: Optional[str] = None,
    address: Optional[str] = None,
    province: Optional[str] = None,
    city: Optional[str] = None,
    city_name: Optional[str] = None,
    district: Optional[str] = None,
    village: Optional[str] = None,
    rt: Optional[str] = None,
    rw: Optional[str] = None,
    postal_code: Optional[str] = None,
    marital_status: Optional[str] = None,
    contact_name: Optional[str] = None,
    contact_phone: Optional[str] = None,
) -> Dict[str, Any]:
    """Membentuk payload FHIR R4 Patient sesuai contoh Postman SATUSEHAT Sandbox."""
    clean_nik = normalize_nik(nik)
    clean_name = str(name or "").strip()
    if not clean_name:
        raise SatuSehatError(
            "Nama lengkap wajib diisi.",
            error_type="validation_error",
            status_code=422,
        )
    fhir_gender = normalize_gender(gender)
    fhir_birth_date = normalize_birth_date(birth_date)

    # Susun extension administrativeCode sesuai urutan & aturan validator:
    # http://sys-ids.kemkes.go.id/administrative-area (province, city, district, village, rw, rt)
    admin_ext: List[Dict[str, str]] = []
    for key, val in (
        ("province", province),
        ("city", city),
        ("district", district),
        ("village", village),
    ):
        code = _extract_numeric_code(val)
        if code:
            admin_ext.append({"url": key, "valueCode": code})

    rw_padded = _pad_rt_rw(rw)
    rt_padded = _pad_rt_rw(rt)
    if rw_padded:
        admin_ext.append({"url": "rw", "valueCode": rw_padded})
    if rt_padded:
        admin_ext.append({"url": "rt", "valueCode": rt_padded})

    clean_address = str(address or "").strip()
    raw_city_text = str(city_name or "").strip()
    if not raw_city_text and city and not _extract_numeric_code(city):
        raw_city_text = str(city).strip()
    clean_postal_code = str(postal_code or "").strip()

    address_list: List[Dict[str, Any]] = []
    if clean_address or raw_city_text or clean_postal_code or admin_ext:
        address_entry: Dict[str, Any] = {
            "use": "home",
            "line": [clean_address] if clean_address else [],
        }
        if raw_city_text:
            address_entry["city"] = raw_city_text
        if clean_postal_code:
            address_entry["postalCode"] = clean_postal_code
        address_entry["country"] = "ID"
        if admin_ext:
            address_entry["extension"] = [
                {
                    "url": "https://fhir.kemkes.go.id/r4/StructureDefinition/administrativeCode",
                    "extension": admin_ext,
                }
            ]
        address_list.append(address_entry)

    payload: Dict[str, Any] = {
        "resourceType": "Patient",
        "meta": {
            "profile": [
                "https://fhir.kemkes.go.id/r4/StructureDefinition/Patient"
            ]
        },
        "identifier": [
            {
                "use": "official",
                "system": "https://fhir.kemkes.go.id/id/nik",
                "value": clean_nik,
            }
        ],
        "active": True,
        "name": [
            {
                "use": "official",
                "text": clean_name,
            }
        ],
        "gender": fhir_gender,
        "birthDate": fhir_birth_date,
        "deceasedBoolean": False,
    }

    if address_list:
        payload["address"] = address_list

    marital_mapped = normalize_marital_status(marital_status)
    if marital_mapped:
        m_code, m_display = marital_mapped
        payload["maritalStatus"] = {
            "coding": [
                {
                    "system": "http://terminology.hl7.org/CodeSystem/v3-MaritalStatus",
                    "code": m_code,
                    "display": m_display,
                }
            ],
            "text": m_display,
        }

    payload["multipleBirthInteger"] = 0

    clean_contact_name = str(contact_name or "").strip()
    clean_contact_phone = str(contact_phone or "").strip()
    if clean_contact_name or clean_contact_phone:
        contact_entry: Dict[str, Any] = {
            "relationship": [
                {
                    "coding": [
                        {
                            "system": "http://terminology.hl7.org/CodeSystem/v2-0131",
                            "code": "C",
                        }
                    ]
                }
            ],
        }
        if clean_contact_name:
            contact_entry["name"] = {
                "use": "official",
                "text": clean_contact_name,
            }
        if clean_contact_phone:
            contact_entry["telecom"] = [
                {
                    "system": "phone",
                    "value": clean_contact_phone,
                    "use": "mobile",
                }
            ]
        payload["contact"] = [contact_entry]

    payload["communication"] = [
        {
            "language": {
                "coding": [
                    {
                        "system": "urn:ietf:bcp:47",
                        "code": "id-ID",
                        "display": "Indonesian",
                    }
                ],
                "text": "Indonesian",
            },
            "preferred": True,
        }
    ]

    return payload


def _extract_operation_outcome_message(raw_body: str) -> str:
    if not raw_body:
        return ""
    try:
        parsed = json.loads(raw_body)
    except ValueError:
        return raw_body.strip()

    if isinstance(parsed, dict):
        issues = parsed.get("issue")
        if isinstance(issues, list) and issues:
            msgs: List[str] = []
            for issue in issues:
                if not isinstance(issue, dict):
                    continue
                diag = issue.get("diagnostics")
                det = (
                    issue.get("details", {}).get("text")
                    if isinstance(issue.get("details"), dict)
                    else None
                )
                msg = str(diag or det or issue.get("code") or "").strip()
                if msg:
                    msgs.append(msg)
            if msgs:
                return "; ".join(msgs)
        for key in ("message", "error_description", "error", "detail"):
            val = parsed.get(key)
            if isinstance(val, str) and val.strip():
                return val.strip()
    return raw_body.strip()


def _extract_ihs_from_bundle(bundle: Dict[str, Any]) -> Optional[str]:
    entries = bundle.get("entry")
    if not isinstance(entries, list) or not entries:
        return None
    first = entries[0]
    if not isinstance(first, dict):
        return None
    resource = first.get("resource")
    if isinstance(resource, dict):
        rid = str(resource.get("id") or "").strip()
        if rid:
            return rid
        for ident in resource.get("identifier") or []:
            if (
                isinstance(ident, dict)
                and ident.get("system") == "https://fhir.kemkes.go.id/id/ihs-number"
                and ident.get("value")
            ):
                return str(ident["value"]).strip()
    full_url = str(first.get("fullUrl") or "").strip()
    if "/Patient/" in full_url:
        return full_url.rstrip("/").split("/")[-1]
    return None


def _extract_ihs_from_create_response(
    resp_json: Dict[str, Any], headers: Optional[Dict[str, str]] = None
) -> Optional[str]:
    if isinstance(resp_json, dict):
        direct_id = str(resp_json.get("id") or "").strip()
        if direct_id:
            return direct_id
        data = resp_json.get("data")
        if isinstance(data, dict):
            pid = str(
                data.get("patient_id") or data.get("ihs_number") or data.get("id") or ""
            ).strip()
            if pid:
                return pid
    if headers:
        for k, v in headers.items():
            if k.lower() == "location" and "/Patient/" in v:
                parts = v.split("/Patient/")[-1].split("/")
                if parts and parts[0].strip():
                    return parts[0].strip()
    return None


HttpRequestFn = Callable[
    [str, str, Dict[str, str], Optional[bytes], float],
    Tuple[int, Dict[str, str], str],
]


def _default_http_request(
    method: str,
    url: str,
    headers: Dict[str, str],
    body: Optional[bytes],
    timeout: float,
) -> Tuple[int, Dict[str, str], str]:
    req = urllib.request.Request(url=url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            resp_headers = {k: v for k, v in resp.headers.items()}
            resp_body = resp.read().decode("utf-8", errors="replace")
            return resp.status, resp_headers, resp_body
    except urllib.error.HTTPError as e:
        err_headers = {k: v for k, v in e.headers.items()} if e.headers else {}
        err_body = e.read().decode("utf-8", errors="replace") if e.fp else ""
        return e.code, err_headers, err_body
    except urllib.error.URLError as e:
        raise SatuSehatError(
            f"Gagal terhubung ke server SATUSEHAT: {e.reason}",
            error_type="network_error",
            status_code=504 if isinstance(e.reason, TimeoutError) else 502,
        ) from e
    except TimeoutError as e:
        raise SatuSehatError(
            "Koneksi ke SATUSEHAT melebihi batas waktu (timeout).",
            error_type="network_error",
            status_code=504,
        ) from e


class SatuSehatClient:
    """Client SATUSEHAT Sandbox dengan OAuth2 cache, verifikasi Master Wilayah, dan deduplikasi per-NIK."""

    def __init__(
        self,
        config_loader: Callable[[], SatuSehatConfig] = load_satusehat_config,
        http_request: HttpRequestFn = _default_http_request,
        timeout: float = 20.0,
    ) -> None:
        self._config_loader = config_loader
        self._http_request = http_request
        self._timeout = timeout
        self._token_lock = threading.Lock()
        self._access_token: Optional[str] = None
        self._token_expires_at: float = 0.0
        self._nik_locks_guard = threading.Lock()
        self._nik_locks: Dict[str, threading.Lock] = {}
        self._masterdata_lock = threading.Lock()
        self._masterdata_cache: Dict[str, List[Dict[str, Any]]] = {}

    def _get_nik_lock(self, nik: str) -> threading.Lock:
        with self._nik_locks_guard:
            lock = self._nik_locks.get(nik)
            if lock is None:
                lock = threading.Lock()
                self._nik_locks[nik] = lock
            return lock

    def get_access_token(self, *, force_refresh: bool = False) -> str:
        cfg = self._config_loader()
        with self._token_lock:
            now = time.time()
            if (
                not force_refresh
                and self._access_token
                and now < (self._token_expires_at - 60)
            ):
                return self._access_token

            separator = "&" if "?" in cfg.auth_url else "?"
            token_url = f"{cfg.auth_url}{separator}grant_type=client_credentials"
            form_body = urllib.parse.urlencode(
                {
                    "client_id": cfg.client_id,
                    "client_secret": cfg.client_secret,
                }
            ).encode("utf-8")

            status, _, body = self._http_request(
                "POST",
                token_url,
                {
                    "Content-Type": "application/x-www-form-urlencoded",
                    "Accept": "application/json",
                },
                form_body,
                self._timeout,
            )
            if status in (401, 403):
                msg = _extract_operation_outcome_message(body)
                raise SatuSehatError(
                    f"Autentikasi OAuth2 SATUSEHAT ditolak: {msg or 'Client ID/Secret tidak valid.'}",
                    error_type="auth_error",
                    status_code=401,
                    details=msg,
                )
            if status >= 400:
                msg = _extract_operation_outcome_message(body)
                raise SatuSehatError(
                    f"Gagal memperoleh access token SATUSEHAT (HTTP {status}): {msg}",
                    error_type="auth_error",
                    status_code=502,
                    details=msg,
                )

            try:
                parsed = json.loads(body)
            except ValueError as e:
                raise SatuSehatError(
                    "Respons token SATUSEHAT bukan JSON valid.",
                    error_type="api_error",
                    status_code=502,
                ) from e

            token = str(parsed.get("access_token") or "").strip()
            if not token:
                raise SatuSehatError(
                    "Respons OAuth2 SATUSEHAT tidak mengandung access_token.",
                    error_type="auth_error",
                    status_code=401,
                )

            try:
                expires_in = int(parsed.get("expires_in") or 3600)
            except (TypeError, ValueError):
                expires_in = 3600

            self._access_token = token
            self._token_expires_at = time.time() + max(expires_in, 120)
            return token

    def _authorized_request(
        self,
        method: str,
        full_url: str,
        payload: Optional[Dict[str, Any]] = None,
    ) -> Tuple[int, Dict[str, str], str]:
        body_bytes = json.dumps(payload).encode("utf-8") if payload is not None else None

        for attempt in range(2):
            token = self.get_access_token(force_refresh=(attempt == 1))
            headers = {
                "Authorization": f"Bearer {token}",
                "Accept": "application/json",
            }
            if body_bytes is not None:
                headers["Content-Type"] = "application/json"

            status, resp_headers, resp_body = self._http_request(
                method,
                full_url,
                headers,
                body_bytes,
                self._timeout,
            )
            if status == 401 and attempt == 0:
                continue
            return status, resp_headers, resp_body

        raise SatuSehatError(
            "Token SATUSEHAT kedaluwarsa atau tidak sah.",
            error_type="auth_error",
            status_code=401,
        )

    def _fhir_request(
        self,
        method: str,
        path_with_query: str,
        payload: Optional[Dict[str, Any]] = None,
    ) -> Tuple[int, Dict[str, str], str]:
        cfg = self._config_loader()
        url = f"{cfg.base_url}/{path_with_query.lstrip('/')}"
        return self._authorized_request(method, url, payload=payload)

    def _fetch_masterdata_items(self, endpoint_with_query: str) -> List[Dict[str, Any]]:
        cfg = self._config_loader()
        url = f"{cfg.masterdata_url}/{endpoint_with_query.lstrip('/')}"
        with self._masterdata_lock:
            cached = self._masterdata_cache.get(url)
            if cached is not None:
                return cached

        status, _, resp_body = self._authorized_request("GET", url)
        if status in (401, 403):
            msg = _extract_operation_outcome_message(resp_body)
            raise SatuSehatError(
                f"Otorisasi Master Wilayah SATUSEHAT gagal: {msg}",
                error_type="auth_error",
                status_code=status,
            )
        if status >= 400:
            msg = _extract_operation_outcome_message(resp_body)
            raise SatuSehatError(
                f"Gagal mengakses Master Wilayah SATUSEHAT (HTTP {status}): {msg}",
                error_type="api_error",
                status_code=502,
                details=msg,
            )

        try:
            parsed = json.loads(resp_body)
        except ValueError as e:
            raise SatuSehatError(
                "Respons Master Wilayah SATUSEHAT bukan JSON valid.",
                error_type="api_error",
                status_code=502,
            ) from e

        items_raw = parsed.get("data") if isinstance(parsed, dict) else parsed
        if not isinstance(items_raw, list):
            items_raw = []
        items = [item for item in items_raw if isinstance(item, dict)]

        with self._masterdata_lock:
            self._masterdata_cache[url] = items
        return items

    def _match_region(
        self,
        raw_input: Optional[str],
        items: List[Dict[str, Any]],
        *,
        level_label: str,
        strip_prefixes: Tuple[str, ...],
    ) -> Dict[str, str]:
        value = str(raw_input or "").strip()
        if not value:
            raise SatuSehatError(
                f"{level_label} wajib diisi untuk sinkronisasi SATUSEHAT.",
                error_type="validation_error",
                status_code=422,
            )

        code_input = _extract_numeric_code(value)
        if code_input:
            for item in items:
                item_code = str(item.get("code") or item.get("bps_code") or "").strip()
                if item_code == code_input:
                    return {
                        "code": item_code,
                        "name": str(item.get("name") or "").strip(),
                    }
            raise SatuSehatError(
                f"Kode {level_label} '{code_input}' tidak terdaftar pada Master Wilayah SATUSEHAT.",
                error_type="validation_error",
                status_code=422,
            )

        target_exact = _normalize_region_name(value)
        target_stripped = _normalize_region_name(value, strip_prefixes=strip_prefixes)

        # Prioritas 1: kecocokan persis (case-insensitive)
        for item in items:
            item_name = str(item.get("name") or "").strip()
            item_code = str(item.get("code") or "").strip()
            if not item_code:
                continue
            if _normalize_region_name(item_name) == target_exact:
                return {"code": item_code, "name": item_name}

        # Prioritas 2: kecocokan setelah normalisasi awalan Kab./Kota/Kec./Kel./Desa
        for item in items:
            item_name = str(item.get("name") or "").strip()
            item_code = str(item.get("code") or "").strip()
            if not item_code:
                continue
            if _normalize_region_name(item_name, strip_prefixes=strip_prefixes) == target_stripped:
                return {"code": item_code, "name": item_name}

        raise SatuSehatError(
            f"{level_label} '{value}' tidak ditemukan di Master Wilayah SATUSEHAT.",
            error_type="validation_error",
            status_code=422,
        )

    def resolve_administrative_area(
        self,
        *,
        province: Optional[str],
        city: Optional[str],
        district: Optional[str],
        village: Optional[str],
    ) -> Dict[str, str]:
        """Verifikasi dan resolusi kode wilayah (province, city, district, village) via Master Wilayah SATUSEHAT."""
        prov_items = self._fetch_masterdata_items("provinces")
        prov_match = self._match_region(
            province,
            prov_items,
            level_label="Provinsi",
            strip_prefixes=("provinsi", "prov"),
        )
        province_code = prov_match["code"]

        city_items = self._fetch_masterdata_items(
            f"cities?province_codes={urllib.parse.quote(province_code)}"
        )
        city_match = self._match_region(
            city,
            city_items,
            level_label="Kota/Kabupaten",
            strip_prefixes=("kabupaten", "kab", "kota"),
        )
        city_code = city_match["code"]
        city_display = _format_city_display_name(city_match["name"]) or (
            str(city or "").strip() if not _extract_numeric_code(city) else city_match["name"]
        )

        district_items = self._fetch_masterdata_items(
            f"districts?city_codes={urllib.parse.quote(city_code)}"
        )
        district_match = self._match_region(
            district,
            district_items,
            level_label="Kecamatan",
            strip_prefixes=("kecamatan", "kec"),
        )
        district_code = district_match["code"]

        village_items = self._fetch_masterdata_items(
            f"sub-districts?district_codes={urllib.parse.quote(district_code)}"
        )
        village_match = self._match_region(
            village,
            village_items,
            level_label="Desa/Kelurahan",
            strip_prefixes=("kelurahan", "kel", "desa"),
        )
        village_code = village_match["code"]

        return {
            "province_code": province_code,
            "city_code": city_code,
            "city_name": city_display,
            "district_code": district_code,
            "village_code": village_code,
        }

    def find_patient_by_nik(self, nik: str) -> Optional[str]:
        clean_nik = normalize_nik(nik)
        encoded_identifier = urllib.parse.quote(
            f"https://fhir.kemkes.go.id/id/nik|{clean_nik}", safe="|"
        )
        status, _, resp_body = self._fhir_request(
            "GET",
            f"Patient?identifier={encoded_identifier}",
        )
        if status == 401 or status == 403:
            msg = _extract_operation_outcome_message(resp_body)
            raise SatuSehatError(
                f"Otorisasi pencarian pasien SATUSEHAT gagal: {msg}",
                error_type="auth_error",
                status_code=status,
            )
        if status >= 400:
            msg = _extract_operation_outcome_message(resp_body)
            raise SatuSehatError(
                f"Pencarian Patient berdasarkan NIK di SATUSEHAT gagal (HTTP {status}): {msg}",
                error_type="api_error",
                status_code=502,
                details=msg,
            )

        try:
            bundle = json.loads(resp_body)
        except ValueError as e:
            raise SatuSehatError(
                "Respons pencarian Patient SATUSEHAT bukan JSON valid.",
                error_type="api_error",
                status_code=502,
            ) from e

        return _extract_ihs_from_bundle(bundle)

    def sync_patient(
        self,
        *,
        nik: str,
        name: str,
        gender: str,
        birth_date: str,
        birth_place: Optional[str] = None,
        phone: Optional[str] = None,
        email: Optional[str] = None,
        address: Optional[str] = None,
        province: Optional[str] = None,
        city: Optional[str] = None,
        district: Optional[str] = None,
        village: Optional[str] = None,
        rt: Optional[str] = None,
        rw: Optional[str] = None,
        postal_code: Optional[str] = None,
        marital_status: Optional[str] = None,
        contact_name: Optional[str] = None,
        contact_phone: Optional[str] = None,
    ) -> Dict[str, Any]:
        clean_nik = normalize_nik(nik)
        cfg = self._config_loader()

        # Kunci per-NIK untuk mencegah duplikasi pembuatan Patient saat request bersamaan
        nik_lock = self._get_nik_lock(clean_nik)
        with nik_lock:
            existing_ihs = self.find_patient_by_nik(clean_nik)
            if existing_ihs:
                return {
                    "success": True,
                    "status": "synced",
                    "source": "existing",
                    "ihs_number": existing_ihs,
                    "nik": clean_nik,
                    "message": "Data pasien ditemukan di SATUSEHAT berdasarkan NIK.",
                }

            resolved_province = province
            resolved_city_code = city
            resolved_city_name = (
                str(city or "").strip() if not _extract_numeric_code(city) else None
            )
            resolved_district = district
            resolved_village = village

            if any(str(v or "").strip() for v in (province, city, district, village)):
                area = self.resolve_administrative_area(
                    province=province,
                    city=city,
                    district=district,
                    village=village,
                )
                resolved_province = area["province_code"]
                resolved_city_code = area["city_code"]
                resolved_city_name = area["city_name"]
                resolved_district = area["district_code"]
                resolved_village = area["village_code"]

            fhir_payload = build_fhir_patient_payload(
                nik=clean_nik,
                name=name,
                gender=gender,
                birth_date=birth_date,
                org_id=cfg.org_id,
                birth_place=birth_place,
                phone=phone,
                email=email,
                address=address,
                province=resolved_province,
                city=resolved_city_code,
                city_name=resolved_city_name,
                district=resolved_district,
                village=resolved_village,
                rt=rt,
                rw=rw,
                postal_code=postal_code,
                marital_status=marital_status,
                contact_name=contact_name,
                contact_phone=contact_phone,
            )

            status, resp_headers, resp_body = self._fhir_request(
                "POST",
                "Patient",
                payload=fhir_payload,
            )

            if status in (200, 201):
                try:
                    parsed = json.loads(resp_body) if resp_body else {}
                except ValueError:
                    parsed = {}
                ihs_number = _extract_ihs_from_create_response(parsed, resp_headers)
                if not ihs_number:
                    # Fallback query by NIK bila respons create tidak menyertakan ID secara langsung
                    ihs_number = self.find_patient_by_nik(clean_nik)
                if not ihs_number:
                    raise SatuSehatError(
                        "Patient berhasil dibuat di SATUSEHAT namun Nomor IHS tidak ditemukan pada respons.",
                        error_type="api_error",
                        status_code=502,
                    )
                return {
                    "success": True,
                    "status": "synced",
                    "source": "created",
                    "ihs_number": ihs_number,
                    "nik": clean_nik,
                    "message": "Patient berhasil didaftarkan ke SATUSEHAT Sandbox.",
                }

            outcome_msg = _extract_operation_outcome_message(resp_body)
            lower_msg = outcome_msg.lower()

            # Bila gagal karena duplikat NIK, ambil IHS yang sudah ada agar tetap idempoten
            if (
                status == 409
                or "duplicate" in lower_msg
                or "already exist" in lower_msg
                or "sudah terdaftar" in lower_msg
            ):
                existing_after_conflict = self.find_patient_by_nik(clean_nik)
                if existing_after_conflict:
                    return {
                        "success": True,
                        "status": "synced",
                        "source": "existing",
                        "ihs_number": existing_after_conflict,
                        "nik": clean_nik,
                        "message": "Data pasien sudah terdaftar di SATUSEHAT berdasarkan NIK.",
                    }

            if status in (401, 403):
                raise SatuSehatError(
                    f"Otorisasi SATUSEHAT gagal saat membuat Patient: {outcome_msg}",
                    error_type="auth_error",
                    status_code=status,
                    details=outcome_msg,
                )

            if "dukcapil" in lower_msg or "nik" in lower_msg or status in (400, 422):
                raise SatuSehatError(
                    f"Validasi SATUSEHAT/Dukcapil gagal: {outcome_msg or 'Periksa kembali NIK, nama, jenis kelamin, dan tanggal lahir sesuai KTP.'}",
                    error_type="dukcapil_error",
                    status_code=422,
                    details=outcome_msg,
                )

            raise SatuSehatError(
                f"SATUSEHAT mengembalikan error (HTTP {status}): {outcome_msg or 'Terjadi kesalahan pada API SATUSEHAT.'}",
                error_type="api_error",
                status_code=502,
                details=outcome_msg,
            )


satusehat_client = SatuSehatClient()
