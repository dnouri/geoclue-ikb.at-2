# Public evidence notes

Sensitive raw case artifacts remain private because they contain wireless identifiers, historical coordinates, local account data, or unrelated messages. Saved Debian packages and upstream sources also have hash entries. This directory publishes sanitized derivatives and hashes.

- `observed-client.txt` reproduces the investigation client's D-Bus transcript with coordinates and meaningless motion values redacted. It derives from E02 in `manifest.tsv`.
- `observed-tls-records.tsv` lists the 25 TLS records reconstructed from E01. Application data remains encrypted. The table records byte lengths, not plaintext.
- `manifest.tsv` records byte counts and SHA-256 hashes of private case artifacts and saved source artifacts.
- `crosscheck-summary.json` records the verified totals, inferred framing, recovered census, installation batch, historical-state limits, and issue #218 context.
- `installation-batch.tsv` records the 2,250 package-list writes and component times without personal data.
- `historical-position.txt` records the Qt serialization layout and timestamp with coordinates redacted.
- `package-integrity.txt` records archive, daemon, and agent hashes with verification limits.
- `autostart-generator.txt` records the real generator's treatment of a no-Exec user override.

The hashes were computed on 2026-12-27. They allow a custodian to check whether those files change later. They do not prove who created the files, when the events occurred, or that the observations are complete. There is no signed timestamp, forensic disk image, full packet capture, or TLS key log.

E10 is a preserved journal export after an unrelated secret was redacted. It is a derivative and must not be represented as an untouched original. The other private files may also contain personal or wireless data and are not published.

## Verify a private artifact

A custodian with E01 can reproduce its listed hash with:

```sh
sha256sum geoclue-strace.txt
```

The expected value is `95cf2a626b48e1391586d12834464cc95045cae31f05c1ca79cca8ae7681c5fc`. A matching hash shows equality with the file hashed on 2026-12-27. It does not authenticate the event or the custodian.

## Re-collect current state

Use `../scripts/collect-geoclue-evidence.sh` on a system you own or have permission to inspect. The collector creates a new sanitized bundle and its own `manifest.sha256`. It does not reconstruct this historical event and does not send a location request.

For legal and disclosure limits, read `../docs/legal-and-disclosure.md`.
