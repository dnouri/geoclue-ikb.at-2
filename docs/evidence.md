# Evidence map and confidence rules

The case record separates observation, source behavior, inference, and missing evidence. This avoids turning an encrypted record into an imagined JSON document.

| Label | Meaning |
| --- | --- |
| VERIFIED | Directly recorded in a case artifact or read from the installed package. |
| SOURCE | Established by the matching GeoClue or Debian source. It need not be visible on the encrypted wire. |
| INFERRED | A conclusion from recorded facts and source behavior. The basis must accompany it. |
| NOT SUPPORTED | The available evidence does not support the claim. This is not proof that the opposite always holds. |
| GAP | Not established by the available evidence. |

## Claim map

| Claim | Status | Basis |
| --- | --- | --- |
| Debian package `geoclue-2.0` 2.7.2-2 contains the service and demo authorization agent. | VERIFIED | Installed package metadata and Debian file list. |
| Package registration occurred on 2025-09-11 at 12:11:21 +0200. | VERIFIED timestamp, INFERRED initial installation | Package-list metadata in a large base-install batch. The original apt transaction is absent. |
| The package was automatically installed through a recommendation. | INFERRED | `Auto-Installed: 1`, no installed hard reverse dependency, and a Qt positioning recommendation. |
| The demo agent requests location by itself. | NOT SUPPORTED | Source shows an authorization agent. The observed client was separate. |
| `kded6` activates `geoclue.service`. | VERIFIED | System journal activation messages. |
| `kded6` calls `Client.Start`. | GAP | Activation does not record a client start call. |
| A passive wireless scan followed the investigation's `Start` call. | VERIFIED | E01 D-Bus syscall sequence and timestamps. |
| GeoClue connected to `api.beacondb.net` on TCP 443. | VERIFIED | E01 DNS and TCP syscalls. |
| The largest client application-data record was 11,316 bytes on the wire. | VERIFIED | E01 and `../evidence/observed-tls-records.tsv`. |
| The exact plaintext and wireless values are known. | GAP | TLS 1.3 encryption, no key log, and 200-byte syscall-buffer truncation. |
| Debian's query schema includes BSSID, SSID, signal strength, and age. | SOURCE | GeoClue 2.7.2 plus Debian patch 0001. |
| The request contained at least two wireless entries and no cell tower. | INFERRED | Source conditionals and the returned `ipf fallback (from WiFi data)` description. |
| The response was a precise position fix. | NOT SUPPORTED | The returned accuracy was 25,000 metres and the fallback was `ipf`. Coordinates are private. |
| GeoClue submits GPS measurements in this configuration. | NOT SUPPORTED | `submit-data=false` and one observed TCP session. |
| The observed request was periodic background traffic. | NOT SUPPORTED | An investigation client started and stopped it. Source timers did not fire before `Stop`. |
| Two earlier `InUse` intervals sent network traffic. | GAP | Journal activity exists, but no historical network capture exists. |
| The demo agent remained stopped after the override. | VERIFIED for later checks | E11 and E12. No later graphical login tested persistence. |

## Public artifacts

- [Sanitized D-Bus transcript](../evidence/observed-client.txt)
- [TLS record table](../evidence/observed-tls-records.tsv)
- [Private-artifact hash manifest](../evidence/manifest.tsv)
- [Evidence handling notes](../evidence/README.md)

The hash manifest is not a substitute for original evidence, a signed timestamp, or an independent acquisition. The private artifacts must remain controlled because they contain personal and wireless data.

## Primary public sources

- [GeoClue 2.7.2 source](https://gitlab.freedesktop.org/geoclue/geoclue/-/tree/2.7.2)
- [Debian 2.7.2-2 source](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/)
- [Debian package file list](https://packages.debian.org/trixie/amd64/geoclue-2.0/filelist)
- [BeaconDB privacy notice](https://beacondb.net/privacy/)

All public sources were checked on 2026-12-27. The protocol document identifies the relevant source files and patches.
