#!/usr/bin/env python3
from pathlib import Path
import csv
import re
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


text_files = sorted(
    path for path in ROOT.rglob("*")
    if path.is_file()
    and ".git" not in path.parts
    and path.name not in {"decisions.tsv", "plan.md", "repository-checks.txt"}
    and (path.suffix in {".md", ".txt", ".tsv", ".py", ".sh", ".svg"} or path.name == "LICENSE")
)
for path in text_files:
    data = path.read_text()
    rel = path.relative_to(ROOT)
    check(not re.search(r"[\u2013\u2014\u2018\u2019\u201c\u201d]", data), f"{rel} uses plain punctuation")
    check(not re.search(r"/(?:home|Users)/[A-Za-z0-9._-]+", data), f"{rel} omits absolute home paths")
    check(not re.search(r"['\"](?:Latitude|Longitude)['\"]\s*:\s*-?[0-9]", data), f"{rel} omits raw coordinate fields")
    if rel.name != "run-tests.sh":
        check(not re.search(r"\b(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}\b", data), f"{rel} omits MAC-like identifiers")
        check(not re.search(r"\b(?:10(?:\.[0-9]{1,3}){3}|192\.168(?:\.[0-9]{1,3}){2}|172\.(?:1[6-9]|2[0-9]|3[01])(?:\.[0-9]{1,3}){2})\b", data), f"{rel} omits private IPv4 addresses")

readme = (ROOT / "README.md").read_text()
check(readme.count("\n# ") == 0 and readme.startswith("# "), "README has one H1")
check("kundenservice@ikb.at" in readme, "README publishes the verified general contact")
check("datenschutz@ikb.at" in readme, "README publishes the data-protection contact")
check("TLS prevented direct confirmation" in readme, "README labels the wireless-array inference")
check("malware is present" in readme, "README limits the AFFECTED label")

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
check(not re.search(r"['\"](?:Latitude|Longitude)['\"]\s*:\s*-?[0-9]", svg.read_text()), "diagram omits coordinate fields")

with (ROOT / "evidence" / "observed-tls-records.tsv").open() as handle:
    records = list(csv.DictReader(handle, delimiter="\t"))
check(len(records) == 25, "TLS table has 25 records")
client_total = sum(int(row["on_wire_bytes"]) for row in records if row["direction"] == "client-server")
server_total = sum(int(row["on_wire_bytes"]) for row in records if row["direction"] == "server-client")
check(client_total == 12783, "TLS table client total is 12783 bytes")
check(server_total == 5173, "TLS table server total is 5173 bytes")
check(max(int(row["on_wire_bytes"]) for row in records) == 11316, "TLS table largest record is 11316 bytes")

with (ROOT / "evidence" / "manifest.tsv").open() as handle:
    manifest = list(csv.DictReader(handle, delimiter="\t"))
check(len(manifest) == 14, "private evidence manifest has 14 entries")
check(all(re.fullmatch(r"[0-9a-f]{64}", row["sha256"]) for row in manifest), "manifest hashes are SHA-256")
check(all(int(row["bytes"]) > 0 for row in manifest), "manifest byte counts are positive")

for path in (ROOT / "scripts").glob("*.sh"):
    data = path.read_text()
    check("CreateClient" not in data and "Client.Start" not in data, f"{path.name} sends no location request")
    check(" curl " not in data and " wget " not in data, f"{path.name} invokes no web client")

print(f"\n{len(failures)} failed checks")
sys.exit(1 if failures else 0)
