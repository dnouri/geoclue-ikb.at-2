# Verification

Run the fixture suite and repository gate from the repository root:

```sh
bash tests/run-tests.sh
python3 tests/verify-repository.py
```

`run-tests.sh` uses temporary fixture roots and PATH shims. It does not change the host. Its recorded result is `140 passed, 0 failed` in `results.txt`.

`verify-repository.py` checks absolute-home-path, raw-coordinate-field, MAC-like-identifier, and private-IPv4 exclusions. It also checks punctuation, local links, SVG syntax, evidence-manifest structure, TLS totals, and script request safety. It embeds no private values from the examined system. The recorded result is in `repository-checks.txt`.

`live-check.txt` is a read-only smoke check of the examined Debian system. Its own header records the collection time. It is later than the 12:16 CET state in the case timeline. It confirms the user `Hidden=true` override and the absence of the exact demo-agent process at that later time. It is not a historical evidence acquisition and does not test a later graphical login.
