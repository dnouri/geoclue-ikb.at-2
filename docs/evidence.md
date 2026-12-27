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
| Package registration occurred on 2025-09-11 at 12:11:21 +0200. | VERIFIED timestamp, INFERRED initial installation | Package-list metadata in a 2,250-write Debian 13 desktop batch. The exact transaction is absent from readable logs. |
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
| The response was a precise position fix. | NOT SUPPORTED | The returned accuracy was 25,000 metres and the fallback was `ipf`. The coarse client-visible coordinates are reported; the raw response body is unknown. |
| GeoClue submits GPS measurements in this configuration. | NOT SUPPORTED | `submit-data=false` and one observed TCP session. |
| The observed request was periodic background traffic. | NOT SUPPORTED | An investigation client started and stopped it. Source timers did not fire before `Stop`. |
| Two earlier `InUse` intervals sent network traffic. | GAP | Journal activity exists, but no historical network capture exists. |
| The demo agent was absent at checks after the override. | VERIFIED for those checks | E11 and E12. A later active test temporarily restarted it, then stopped it again. No later graphical login tested persistence. |
| HTTP/2 and an 11,285-byte JSON body are plausible. | INFERRED | TLS record arithmetic under no-padding and expected-framing assumptions. ALPN and frame boundaries are encrypted. |
| The recovered table has 160 remaining rows and 131 non-empty candidates. | VERIFIED recovered counts | 167 replies minus 7 removals, with 29 remaining empty names. This is not the transmitted count. |
| Roughly 131 entries fit the inferred body. | INFERRED | JSON-GLib and Python produce a 10,875-byte age-zero baseline, leaving 410 bytes for unknown ages. The fit is not unique. |
| All 23 regular GeoClue package files match Debian's archive. | VERIFIED | Signed archive metadata, package hash, file comparison, and clean `dpkg -V`. Not a source rebuild or runtime-memory proof. |
| KDE's Night Light and Qt GeoClue2 plugins are inside `kded6`. | VERIFIED maps and ownership | Package ownership and process maps. No historical `Start` call follows from this fact. |
| A Qt state file stores a result at 2026-06-27 03:42:12 local. | VERIFIED stored result | The timestamp lies in a recorded `InUse` interval. Transport, accuracy, and physical presence are gaps. |
| The examined build contains the issue #218 code, fixed upstream in 2.8.1. | VERIFIED source | Debian's patched 2.7.2 service-client matches upstream. The observed zero-threshold request did not exercise the bug. |
| No published CVE was found for issue #218. | VERIFIED dated searches | Debian tracker, NVD, and CVE.org checks on 2026-12-27. No submission was made. |

## Public artifacts

- [Sanitized D-Bus transcript](../evidence/observed-client.txt)
- [TLS record table](../evidence/observed-tls-records.tsv)
- [Private-artifact hash manifest](../evidence/manifest.tsv)
- [Cross-check summary in JSON](../evidence/crosscheck-summary.json)
- [Installation batch summary](../evidence/installation-batch.tsv)
- [Redacted historical-position decode](../evidence/historical-position.txt)
- [Package integrity summary](../evidence/package-integrity.txt)
- [Autostart generator behavior check](../evidence/autostart-generator.txt)
- [Evidence handling notes](../evidence/README.md)

The hash manifest is not a substitute for original evidence, a signed timestamp, or an independent acquisition. The private artifacts must remain controlled because they contain personal and wireless data.

## Primary public sources

- [GeoClue 2.7.2 source](https://gitlab.freedesktop.org/geoclue/geoclue/-/tree/2.7.2)
- [Debian 2.7.2-2 source](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/)
- [Debian package file list](https://packages.debian.org/trixie/amd64/geoclue-2.0/filelist)
- [BeaconDB privacy notice](https://beacondb.net/privacy/)
- [Second team's public report](https://github.com/dnouri/geoclue-ikb.at), an external research reference outside this repository's privacy and read-only assurances
- [GeoClue issue #218](https://gitlab.freedesktop.org/geoclue/geoclue/-/work_items/218)
- [Issue #218 fix commit](https://gitlab.freedesktop.org/geoclue/geoclue/-/commit/e2d5ae9ae5cd18d406cdf513e6a65fc09366ef23)

All public sources were checked on 2026-12-27. The protocol document identifies the relevant source files and patches.
