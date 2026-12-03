import json
import os
import sys
import unittest
from unittest.mock import patch

API_DIR = os.path.dirname(os.path.abspath(__file__))
if API_DIR not in sys.path:
    sys.path.insert(0, API_DIR)

from satusehat_service import (  # noqa: E402
    SatuSehatClient,
    SatuSehatConfig,
    SatuSehatError,
    build_fhir_patient_payload,
    normalize_birth_date,
    normalize_gender,
    normalize_nik,
)
import main as api_main  # noqa: E402


def _test_config() -> SatuSehatConfig:
    return SatuSehatConfig(
        client_id="test_client_id",
        client_secret="test_client_secret",
        org_id="org-uuid-1234",
        auth_url="https://api-satusehat-stg.dto.kemkes.go.id/oauth2/v1/accesstoken",
        base_url="https://api-satusehat-stg.dto.kemkes.go.id/fhir-r4/v1",
        masterdata_url="https://api-satusehat-stg.dto.kemkes.go.id/masterdata/v1",
    )


def _mock_masterdata_response(url: str):
    if url.endswith("/provinces"):
        return 200, {}, json.dumps({
            "data": [
                {"code": "31", "name": "DKI JAKARTA"},
                {"code": "32", "name": "JAWA BARAT"},
            ]
        })
    if "/cities?province_codes=32" in url:
        return 200, {}, json.dumps({
            "data": [
                {"code": "3273", "name": "KOTA BANDUNG"},
                {"code": "3204", "name": "KAB. BANDUNG"},
            ]
        })
    if "/districts?city_codes=3273" in url:
        return 200, {}, json.dumps({
            "data": [{"code": "327305", "name": "SUMUR BANDUNG"}]
        })
    if "/sub-districts?district_codes=327305" in url:
        return 200, {}, json.dumps({
            "data": [{"code": "3273051001", "name": "BRAGA"}]
        })
    return None


class TestSatuSehatService(unittest.TestCase):
    def test_normalizers(self):
        self.assertEqual(normalize_nik("3171 1234 5678 0001"), "3171123456780001")
        with self.assertRaises(SatuSehatError):
            normalize_nik("12345")

        self.assertEqual(normalize_gender("Laki-laki"), "male")
        self.assertEqual(normalize_gender("Perempuan"), "female")
        self.assertEqual(normalize_birth_date("15 Mei 1998"), "1998-05-15")
        self.assertEqual(normalize_birth_date("1990-01-20"), "1990-01-20")
        self.assertEqual(normalize_birth_date("20/01/1990"), "1990-01-20")

    def test_build_fhir_patient_payload_matches_postman_structure(self):
        payload = build_fhir_patient_payload(
            nik="3171123456780001",
            name="Budi Santoso",
            gender="Laki-laki",
            birth_date="15 Mei 1998",
            org_id="org-uuid-1234",
            phone="081234567890",
            address="Jl. Sudirman No. 1",
            province="31",
            city="3171",
            city_name="Jakarta Pusat",
            district="317107",
            village="3171071001",
            rt="1",
            rw="4",
            postal_code="10270",
            marital_status="Belum Menikah",
            contact_name="Siti Santoso",
            contact_phone="081987654321",
        )
        self.assertEqual(payload["resourceType"], "Patient")
        self.assertEqual(
            payload["meta"]["profile"],
            ["https://fhir.kemkes.go.id/r4/StructureDefinition/Patient"],
        )
        self.assertEqual(payload["identifier"][0]["value"], "3171123456780001")
        self.assertTrue(payload["active"])
        self.assertEqual(payload["name"], [{"use": "official", "text": "Budi Santoso"}])
        self.assertEqual(payload["gender"], "male")
        self.assertEqual(payload["birthDate"], "1998-05-15")
        self.assertFalse(payload["deceasedBoolean"])
        self.assertEqual(payload["multipleBirthInteger"], 0)
        self.assertNotIn("extension", payload)

        addr = payload["address"][0]
        self.assertEqual(addr["use"], "home")
        self.assertEqual(addr["line"], ["Jl. Sudirman No. 1"])
        self.assertEqual(addr["city"], "Jakarta Pusat")
        self.assertEqual(addr["postalCode"], "10270")
        self.assertEqual(addr["country"], "ID")
        admin_ext = addr["extension"][0]["extension"]
        self.assertEqual(
            [item["url"] for item in admin_ext],
            ["province", "city", "district", "village", "rw", "rt"],
        )
        admin_map = {item["url"]: item["valueCode"] for item in admin_ext}
        self.assertEqual(admin_map["province"], "31")
        self.assertEqual(admin_map["city"], "3171")
        self.assertEqual(admin_map["district"], "317107")
        self.assertEqual(admin_map["village"], "3171071001")
        self.assertEqual(admin_map["rw"], "004")
        self.assertEqual(admin_map["rt"], "001")
        self.assertNotIn("postalCode", admin_map)

        self.assertEqual(payload["maritalStatus"]["coding"][0]["code"], "U")
        self.assertEqual(payload["maritalStatus"]["coding"][0]["display"], "Unmarried")
        self.assertEqual(payload["maritalStatus"]["text"], "Unmarried")

        contact = payload["contact"][0]
        self.assertEqual(contact["relationship"][0]["coding"][0]["code"], "C")
        self.assertEqual(contact["name"]["text"], "Siti Santoso")
        self.assertEqual(contact["telecom"][0]["value"], "081987654321")
        # Nomor HP pasien tidak boleh masuk ke contact.telecom
        self.assertNotEqual(contact["telecom"][0]["value"], "081234567890")

        comm = payload["communication"][0]
        self.assertEqual(comm["language"]["coding"][0]["code"], "id-ID")
        self.assertEqual(comm["language"]["coding"][0]["display"], "Indonesian")
        self.assertEqual(comm["language"]["text"], "Indonesian")
        self.assertTrue(comm["preferred"])

    def test_build_fhir_patient_omits_contact_when_only_patient_phone_given(self):
        payload = build_fhir_patient_payload(
            nik="3171123456780001",
            name="Budi Santoso",
            gender="Laki-laki",
            birth_date="1998-05-15",
            phone="081234567890",
        )
        self.assertNotIn("contact", payload)

    def test_sync_patient_returns_existing_ihs_without_create(self):
        calls = []

        def fake_http(method, url, headers, body, timeout):
            calls.append((method, url))
            if "oauth2" in url:
                return 200, {}, json.dumps({"access_token": "tok_123", "expires_in": "3600"})
            if method == "GET" and "/Patient?identifier=" in url:
                return 200, {}, json.dumps({
                    "resourceType": "Bundle",
                    "total": 1,
                    "entry": [{"resource": {"resourceType": "Patient", "id": "P100000111"}}],
                })
            raise AssertionError(f"Unexpected call: {method} {url}")

        client = SatuSehatClient(config_loader=_test_config, http_request=fake_http)
        res = client.sync_patient(
            nik="3171123456780001",
            name="Budi Santoso",
            gender="Laki-laki",
            birth_date="15 Mei 1998",
        )
        self.assertTrue(res["success"])
        self.assertEqual(res["source"], "existing")
        self.assertEqual(res["ihs_number"], "P100000111")
        self.assertFalse(any(m == "POST" and "/Patient" in u for m, u in calls))

    def test_sync_patient_resolves_master_wilayah_and_creates_patient(self):
        calls = []

        def fake_http(method, url, headers, body, timeout):
            calls.append((method, url))
            if "oauth2" in url:
                return 200, {}, json.dumps({"access_token": "tok_cached", "expires_in": "3600"})
            if method == "GET" and "/masterdata/v1/" in url:
                mocked = _mock_masterdata_response(url)
                if mocked is not None:
                    return mocked
            if method == "GET" and "/Patient?identifier=" in url:
                return 200, {}, json.dumps({"resourceType": "Bundle", "total": 0, "entry": []})
            if method == "POST" and url.endswith("/Patient"):
                parsed_body = json.loads(body.decode("utf-8"))
                self.assertEqual(parsed_body["identifier"][0]["value"], "3171123456780002")
                addr = parsed_body["address"][0]
                self.assertEqual(addr["postalCode"], "40111")
                self.assertEqual(addr["city"], "Kota Bandung")
                admin_map = {
                    item["url"]: item["valueCode"]
                    for item in addr["extension"][0]["extension"]
                }
                self.assertEqual(admin_map["province"], "32")
                self.assertEqual(admin_map["city"], "3273")
                self.assertEqual(admin_map["district"], "327305")
                self.assertEqual(admin_map["village"], "3273051001")
                self.assertEqual(admin_map["rw"], "005")
                self.assertEqual(admin_map["rt"], "002")
                self.assertEqual(parsed_body["contact"][0]["name"]["text"], "Ahmad")
                self.assertEqual(parsed_body["contact"][0]["telecom"][0]["value"], "08555555555")
                return 201, {}, json.dumps({"success": True, "data": {"patient_id": "P200000222"}})
            raise AssertionError(f"Unexpected call: {method} {url}")

        client = SatuSehatClient(config_loader=_test_config, http_request=fake_http)
        res = client.sync_patient(
            nik="3171123456780002",
            name="Siti Aminah",
            gender="Perempuan",
            birth_date="10 Januari 1995",
            phone="08120000000",
            address="Jl. Asia Afrika No. 10",
            province="Jawa Barat",
            city="Kota Bandung",
            district="Sumur Bandung",
            village="Braga",
            rt="02",
            rw="05",
            postal_code="40111",
            marital_status="Menikah",
            contact_name="Ahmad",
            contact_phone="08555555555",
        )
        self.assertTrue(res["success"])
        self.assertEqual(res["source"], "created")
        self.assertEqual(res["ihs_number"], "P200000222")
        oauth_calls = [1 for _, u in calls if "oauth2" in u]
        self.assertEqual(len(oauth_calls), 1)

    def test_sync_patient_rejects_unknown_region_without_inventing_code(self):
        def fake_http(method, url, headers, body, timeout):
            if "oauth2" in url:
                return 200, {}, json.dumps({"access_token": "tok_cached", "expires_in": "3600"})
            if method == "GET" and "/masterdata/v1/" in url:
                mocked = _mock_masterdata_response(url)
                if mocked is not None:
                    return mocked
            if method == "GET" and "/Patient?identifier=" in url:
                return 200, {}, json.dumps({"resourceType": "Bundle", "total": 0, "entry": []})
            raise AssertionError(f"Unexpected call (should not POST): {method} {url}")

        client = SatuSehatClient(config_loader=_test_config, http_request=fake_http)
        with self.assertRaises(SatuSehatError) as ctx:
            client.sync_patient(
                nik="3171123456780002",
                name="Siti Aminah",
                gender="Perempuan",
                birth_date="10 Januari 1995",
                province="Jawa Barat",
                city="Kota Bandung",
                district="Kecamatan Fiktif",
                village="Braga",
            )
        self.assertEqual(ctx.exception.error_type, "validation_error")
        self.assertEqual(ctx.exception.status_code, 422)

    def test_sync_patient_handles_auth_and_dukcapil_errors(self):
        def auth_fail_http(method, url, headers, body, timeout):
            return 401, {}, json.dumps({"error": "invalid_client"})

        client_auth = SatuSehatClient(config_loader=_test_config, http_request=auth_fail_http)
        with self.assertRaises(SatuSehatError) as ctx:
            client_auth.sync_patient(
                nik="3171123456780003",
                name="Test",
                gender="Laki-laki",
                birth_date="1990-01-01",
            )
        self.assertEqual(ctx.exception.error_type, "auth_error")

        def dukcapil_fail_http(method, url, headers, body, timeout):
            if "oauth2" in url:
                return 200, {}, json.dumps({"access_token": "tok", "expires_in": "3600"})
            if method == "GET":
                return 200, {}, json.dumps({"resourceType": "Bundle", "total": 0})
            return 422, {}, json.dumps({
                "resourceType": "OperationOutcome",
                "issue": [{"diagnostics": "NIK tidak sesuai data Dukcapil"}],
            })

        client_dukcapil = SatuSehatClient(config_loader=_test_config, http_request=dukcapil_fail_http)
        with self.assertRaises(SatuSehatError) as ctx2:
            client_dukcapil.sync_patient(
                nik="3171123456780004",
                name="Test",
                gender="Laki-laki",
                birth_date="1990-01-01",
            )
        self.assertEqual(ctx2.exception.error_type, "dukcapil_error")
        self.assertIn("Dukcapil", ctx2.exception.message)

    def test_fastapi_endpoint_handlers(self):
        self.assertEqual(api_main.home()["status"], "healthy")
        req = api_main.SatuSehatPatientSyncRequest(
            nik="3171123456780001",
            name="Budi Santoso",
            gender="Laki-laki",
            birth_date="15 Mei 1998",
            postal_code="10270",
            contact_name="Siti",
            contact_phone="081987654321",
        )
        with patch.object(
            api_main.satusehat_client,
            "sync_patient",
            return_value={
                "success": True,
                "status": "synced",
                "source": "existing",
                "ihs_number": "P999",
                "nik": "3171123456780001",
                "message": "OK",
            },
        ) as mock_sync:
            res = api_main.sync_satusehat_patient(req)
            self.assertEqual(res["ihs_number"], "P999")
            mock_sync.assert_called_once()
            self.assertEqual(mock_sync.call_args.kwargs["postal_code"], "10270")
            self.assertEqual(mock_sync.call_args.kwargs["contact_name"], "Siti")
            self.assertEqual(mock_sync.call_args.kwargs["contact_phone"], "081987654321")

        with patch.object(
            api_main.satusehat_client,
            "sync_patient",
            side_effect=SatuSehatError(
                "Koneksi gagal", error_type="network_error", status_code=504
            ),
        ):
            err_resp = api_main.sync_satusehat_patient(req)
            self.assertEqual(err_resp.status_code, 504)
            body = json.loads(err_resp.body.decode("utf-8"))
            self.assertEqual(body["error_type"], "network_error")
            self.assertEqual(body["status"], "failed")


if __name__ == "__main__":
    unittest.main()
