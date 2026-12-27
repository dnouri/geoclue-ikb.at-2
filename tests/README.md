# Verification

Run the fixture suite and repository gate from the repository root:

```sh
bash tests/run-tests.sh
python3 tests/verify-repository.py
```

`run-tests.sh` uses temporary fixture roots and PATH shims. It does not change the host. Its recorded result is `216 passed, 0 failed` in `results.txt`. The added fixtures cover compiled BeaconDB detection, source paths, empty URLs, GLib's exact Boolean vocabulary and case sensitivity, unreadable entries, quoted `Exec`, quoted collector paths, existing-output refusal, and ordinary and ACL-inherited private output permissions.

`verify-repository.py` checks every publishable text file for absolute-home-path, case-insensitive raw-coordinate-field, MAC-like-identifier, and private-IPv4 exclusions. It also checks punctuation, local links, SVG syntax, evidence-manifest structure, TLS totals, unique JSON keys, exact JSON schemas and leaf types, installation-phase arithmetic, contact exclusions, active-probe exclusion, and script request safety. Negative fixtures prove that duplicate keys, malformed leaves, nested coordinates, arbitrary text filenames, and binary content fail. It embeds no private values from the examined system. The recorded result is in `repository-checks.txt`.

`live-check.txt` is a read-only smoke check of the examined Debian system. Its own header records the collection time. It is later than the 12:16 CET state in the case timeline. It confirms the user `Hidden=true` override and the absence of the exact demo-agent process at that later time. It is not a historical evidence acquisition and does not test a later graphical login.
