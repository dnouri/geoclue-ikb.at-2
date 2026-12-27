#!/usr/bin/env python3
from pathlib import Path
import csv
import json
import math
import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
failures = []


def check(condition, message):
    if condition:
        print(f"PASS {message}")
    else:
        failures.append(message)
        print(f"FAIL {message}")


candidate_names = subprocess.run(
    ["git", "ls-files", "--cached", "--others", "--exclude-standard", "-z"],
    cwd=ROOT,
    check=True,
    capture_output=True,
).stdout.decode().split("\0")
tracked_names = set(subprocess.run(
    ["git", "ls-files", "-z"], cwd=ROOT, check=True, capture_output=True,
).stdout.decode().split("\0"))
text_files = sorted(ROOT / name for name in candidate_names if name)
synthetic_mac = ":".join(("aa", "bb", "cc", "dd", "ee", "ff"))
text_data = {}
for path in text_files:
    rel = path.relative_to(ROOT)
    if path.is_symlink():
        raw = os.readlink(path).encode()
    elif path.exists():
        raw = path.read_bytes()
    else:
        raw = b""
    if rel.as_posix() in tracked_names:
        staged = subprocess.run(
            ["git", "show", f":{rel.as_posix()}"],
            cwd=ROOT,
            capture_output=True,
        )
        check(staged.returncode == 0, f"{rel} staged blob is readable")
        raw += b"\n" + staged.stdout
    if b"\0" in raw:
        check(False, f"{rel} is not a publishable text file")
        continue
    try:
        data = raw.decode("utf-8")
    except UnicodeDecodeError:
        check(False, f"{rel} is not UTF-8 text")
        continue
    text_data[path] = data
    check(not re.search(r"[\u2013\u2014\u2018\u2019\u201c\u201d]", data), f"{rel} uses plain punctuation")
    check(not re.search(r"/(?:home|Users)/[A-Za-z0-9._-]+", data), f"{rel} omits absolute home paths")
    check(not re.search(r"['\"](?:latitude|longitude)['\"]\s*:\s*-?[0-9]", data, re.IGNORECASE), f"{rel} omits raw coordinate fields")
    mac_scan = data.replace(synthetic_mac, "<synthetic>") if rel.as_posix() == "tests/run-tests.sh" else data
    check(not re.search(r"\b(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\b", mac_scan), f"{rel} omits non-fixture MAC-like identifiers")
    check(not re.search(r"\b(?:10(?:\.[0-9]{1,3}){3}|192\.168(?:\.[0-9]{1,3}){2}|172\.(?:1[6-9]|2[0-9]|3[01])(?:\.[0-9]{1,3}){2})\b", data), f"{rel} omits private IPv4 addresses")

readme = (ROOT / "README.md").read_text()
check(readme.count("\n# ") == 0 and readme.startswith("# "), "README has one H1")
check("kundenservice@ikb.at" in readme, "README publishes the verified general contact")
check("datenschutz@ikb.at" in readme, "README publishes the data-protection contact")
check("TLS prevented direct confirmation" in readme, "README labels the wireless-array inference")
check("malware is present" in readme, "README limits the AFFECTED label")
check("216 passed, 0 failed" in readme, "README records the current fixture count")
check("| `UNKNOWN` |" in readme, "README documents unreadable autostart state")
check("geoclue-evidence/" in (ROOT / ".gitignore").read_text(), "generated evidence directories are ignored")
check(len(readme.splitlines()) <= 450, "README stays within 450 lines")
for path, data in text_data.items():
    if path.name != "verify-repository.py":
        check("geoclue@ikb.at" not in data, f"{path.relative_to(ROOT)} omits the unverified contact")
check(not (ROOT / "scripts" / "probe-geoclue.sh").exists(), "active probe is absent from read-only scripts")
check(not (ROOT / "evidence" / "followup" / "bss-recovered.tsv").exists(), "raw recovered wireless table is absent")

link_pattern = re.compile(r"(?<!!)\[[^]]*\]\(([^)]+)\)")
image_pattern = re.compile(r"!\[[^]]*\]\(([^)]+)\)")
for path in [ROOT / "README.md", *sorted((ROOT / "docs").glob("*.md")), *sorted((ROOT / "evidence").glob("*.md"))]:
    data = path.read_text()
    for pattern in (link_pattern, image_pattern):
        for target in pattern.findall(data):
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            clean = target.split("#", 1)[0]
            check((path.parent / clean).exists(), f"{path.relative_to(ROOT)} resolves {target}")

svg = ROOT / "docs" / "assets" / "geoclue-request.svg"
root = ET.parse(svg).getroot()
check(root.tag.endswith("svg"), "diagram parses as SVG")
check("animateMotion" in svg.read_text(), "diagram contains animation")
check(not re.search(r"['\"](?:latitude|longitude)['\"]\s*:\s*-?[0-9]", svg.read_text(), re.IGNORECASE), "diagram omits coordinate fields")

with (ROOT / "evidence" / "observed-tls-records.tsv").open() as handle:
    records = list(csv.DictReader(handle, delimiter="\t"))
check(len(records) == 25, "TLS table has 25 records")
client_total = sum(int(row["on_wire_bytes"]) for row in records if row["direction"] == "client-server")
server_total = sum(int(row["on_wire_bytes"]) for row in records if row["direction"] == "server-client")
check(client_total == 12783, "TLS table client total is 12783 bytes")
check(server_total == 5173, "TLS table server total is 5173 bytes")
check(client_total + server_total == 17956, "TLS table session total is 17956 bytes")
check(max(int(row["on_wire_bytes"]) for row in records) == 11316, "TLS table largest record is 11316 bytes")
largest = next(row for row in records if int(row["on_wire_bytes"]) == 11316)
check(11316 - 5 - 17 - 9 == 11285, "inferred JSON arithmetic yields 11285 bytes")
check(int(largest["payload_bytes"]) == 11311, "largest record ciphertext is 11311 bytes")

with (ROOT / "evidence" / "manifest.tsv").open() as handle:
    manifest = list(csv.DictReader(handle, delimiter="\t"))
check(len(manifest) == 22, "private and saved-source evidence manifest has 22 entries")
check(all(re.fullmatch(r"[0-9a-f]{64}", row["sha256"]) for row in manifest), "manifest hashes are SHA-256")
check(all(int(row["bytes"]) > 0 for row in manifest), "manifest byte counts are positive")

def reject_duplicate_keys(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError(f"duplicate JSON key: {key}")
        result[key] = value
    return result


try:
    crosscheck = json.loads(
        (ROOT / "evidence" / "crosscheck-summary.json").read_text(),
        object_pairs_hook=reject_duplicate_keys,
    )
except (ValueError, UnicodeDecodeError) as error:
    check(False, f"cross-check JSON has unique keys: {error}")
    print(f"\n{len(failures)} failed checks")
    sys.exit(1)
expected_schemas = {
    "schema", "research_date", "second_report", "captured_request",
    "structural_inference", "recovered_bss_census", "installation_batch",
    "historical_qt_state", "security_context",
}
check(set(crosscheck) == expected_schemas, "cross-check JSON has the exact top-level schema")
check(crosscheck["schema"] == "geoclue-crosscheck-v1", "cross-check JSON declares its schema")
expected_nested = {
    "captured_request": {"date", "scan_request_to_done_seconds", "start_to_done_seconds", "start_to_location_updated_seconds", "client_tls_records", "client_wire_bytes", "server_tls_records", "server_wire_bytes", "session_tls_records", "session_wire_bytes", "largest_request_record_wire_bytes", "request_phase_wire_bytes", "request_phase_ciphertext_bytes"},
    "structural_inference": {"http2_favored", "negotiated_alpn_observed", "assumptions", "candidate_plaintext_frame_bytes", "candidate_json_bytes", "status"},
    "recovered_bss_census": {"initial_property_replies", "scan_added", "removed", "remaining_rows", "empty_name_rows", "nonempty_candidate_rows", "candidate_signals_recovered", "candidate_signals_truncated", "distinct_names_count_only", "age_zero_json_baseline_bytes", "inferred_body_minus_baseline_bytes", "transmitted_count_status"},
    "installation_batch": {"date", "package_list_writes", "earlier_report_subset", "geoclue_registration_local_time", "exact_transaction", "initial_installation"},
    "historical_qt_state": {"bytes", "sha256", "stored_local_timestamp", "inside_in_use_interval", "coordinates", "transport", "physical_presence"},
    "security_context": {"upstream_issue", "examined_build_contains_old_code", "fixed_upstream_release", "fix_commit", "observed_client_thresholds", "observed_event_exercised_issue", "published_cve_found_on_research_date", "submission_made"},
}
for section, expected in expected_nested.items():
    check(set(crosscheck[section]) == expected, f"cross-check JSON has the exact {section} schema")
check(isinstance(crosscheck["schema"], str), "cross-check schema name is a string")
check(isinstance(crosscheck["research_date"], str), "cross-check research date is a string")
check(isinstance(crosscheck["second_report"], str), "cross-check peer URL is a string")
integer_request_fields = {
    "client_tls_records", "client_wire_bytes", "server_tls_records",
    "server_wire_bytes", "session_tls_records", "session_wire_bytes",
    "largest_request_record_wire_bytes", "request_phase_wire_bytes",
    "request_phase_ciphertext_bytes",
}
for key, value in crosscheck["captured_request"].items():
    if key == "date":
        check(isinstance(value, str), "captured request date is a string")
    else:
        check(isinstance(value, (int, float)) and not isinstance(value, bool) and math.isfinite(value), f"captured request {key} is finite numeric")
        if key in integer_request_fields:
            check(isinstance(value, int) and not isinstance(value, bool), f"captured request {key} is an integer")
for key in ("http2_favored", "negotiated_alpn_observed"):
    check(isinstance(crosscheck["structural_inference"][key], bool), f"HTTP inference {key} is Boolean")
check(isinstance(crosscheck["structural_inference"]["assumptions"], list) and all(isinstance(value, str) for value in crosscheck["structural_inference"]["assumptions"]), "HTTP assumptions are a string list")
check(isinstance(crosscheck["structural_inference"]["status"], str), "HTTP inference status is a string")
check(isinstance(crosscheck["structural_inference"]["candidate_json_bytes"], int) and not isinstance(crosscheck["structural_inference"]["candidate_json_bytes"], bool), "candidate JSON size is an integer")
check(isinstance(crosscheck["structural_inference"]["candidate_plaintext_frame_bytes"], list) and all(isinstance(value, int) and not isinstance(value, bool) for value in crosscheck["structural_inference"]["candidate_plaintext_frame_bytes"]), "candidate frame sizes are an integer list")
for key, value in crosscheck["recovered_bss_census"].items():
    if key == "transmitted_count_status":
        check(isinstance(value, str), "transmitted-count status is a string")
    else:
        check(isinstance(value, int) and not isinstance(value, bool), f"BSS census {key} is an integer")
check(crosscheck["historical_qt_state"]["coordinates"] == "withheld", "historical coordinates are exactly withheld")
check(isinstance(crosscheck["historical_qt_state"]["bytes"], int) and not isinstance(crosscheck["historical_qt_state"]["bytes"], bool), "Qt byte count is an integer")
check(isinstance(crosscheck["historical_qt_state"]["stored_local_timestamp"], str), "Qt timestamp is a string")
check(isinstance(crosscheck["historical_qt_state"]["transport"], str), "Qt transport status is a string")
check(isinstance(crosscheck["historical_qt_state"]["physical_presence"], str), "Qt physical-presence status is a string")
check(isinstance(crosscheck["historical_qt_state"]["inside_in_use_interval"], bool), "Qt interval flag is Boolean")
check(re.fullmatch(r"[0-9a-f]{64}", crosscheck["historical_qt_state"]["sha256"]) is not None, "Qt hash is SHA-256")
for key, expected_type in (("date", str), ("package_list_writes", int), ("earlier_report_subset", int), ("geoclue_registration_local_time", str), ("exact_transaction", str), ("initial_installation", str)):
    value = crosscheck["installation_batch"][key]
    check(isinstance(value, expected_type) and not isinstance(value, bool), f"installation batch {key} has the correct type")
check(type(crosscheck["security_context"]["upstream_issue"]) is int and crosscheck["security_context"]["upstream_issue"] == 218, "security issue number is integer 218")
check(isinstance(crosscheck["security_context"]["fixed_upstream_release"], str), "fixed release is a string")
check(re.fullmatch(r"[0-9a-f]{40}", crosscheck["security_context"]["fix_commit"]) is not None, "fix commit is a full hash")
check(isinstance(crosscheck["security_context"]["observed_client_thresholds"], (int, float)) and not isinstance(crosscheck["security_context"]["observed_client_thresholds"], bool) and math.isfinite(crosscheck["security_context"]["observed_client_thresholds"]), "observed thresholds are finite numeric")
check(crosscheck["security_context"]["observed_client_thresholds"] == 0, "observed thresholds are zero")
for key in ("examined_build_contains_old_code", "observed_event_exercised_issue", "published_cve_found_on_research_date", "submission_made"):
    check(isinstance(crosscheck["security_context"][key], bool), f"security context {key} is Boolean")
check(crosscheck["captured_request"]["session_wire_bytes"] == 17956, "cross-check JSON has the session total")
check(crosscheck["structural_inference"]["candidate_json_bytes"] == 11285, "cross-check JSON labels the inferred body size")
check(crosscheck["recovered_bss_census"]["remaining_rows"] == 160, "cross-check JSON has 160 remaining rows")
check(crosscheck["recovered_bss_census"]["nonempty_candidate_rows"] == 131, "cross-check JSON has 131 candidates")
check(crosscheck["recovered_bss_census"]["candidate_signals_truncated"] == 19, "cross-check JSON retains 19 missing signals")
check(crosscheck["recovered_bss_census"]["age_zero_json_baseline_bytes"] == 10875, "cross-check JSON has the JSON-GLib baseline")
check(crosscheck["installation_batch"]["package_list_writes"] == 2250, "cross-check JSON has the complete package batch")
check(crosscheck["security_context"]["observed_event_exercised_issue"] is False, "cross-check JSON separates issue 218 from the observed request")
check(crosscheck["security_context"]["submission_made"] is False, "cross-check JSON records no submission")

with (ROOT / "evidence" / "installation-batch.tsv").open() as handle:
    batch = list(csv.DictReader(handle, delimiter="\t"))
check(sum(int(row["count_or_value"]) for row in batch if row["kind"] == "phase") == 2250, "installation phases sum to 2250")
check(any(row["kind"] == "total" and row["count_or_value"] == "2250" for row in batch), "installation table records the complete total")

for path in (ROOT / "scripts").glob("*.sh"):
    data = path.read_text()
    check("CreateClient" not in data and "Client.Start" not in data, f"{path.name} sends no location request")
    check(" curl " not in data and " wget " not in data, f"{path.name} invokes no web client")

print(f"\n{len(failures)} failed checks")
sys.exit(1 if failures else 0)
