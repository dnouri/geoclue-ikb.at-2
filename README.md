# GeoClue on Debian: BeaconDB, WiFi location, and your right to say no

*A hospital WiFi case study, what the evidence proves, and how to check and control location privacy on your own machine.*

![Animated sequence diagram of the observed request on 2026-12-26. A D-Bus client sets DesktopId geoclue-demo-agent and calls Start. GeoClue asks wpa_supplicant for a passive WiFi scan, queries DNS for api.beacondb.net, opens a TLS 1.3 connection to port 443, and sends an encrypted request. GeoClue returns a 25,000 m IP-fallback location labelled as derived from WiFi data, then the client calls Stop.](docs/assets/geoclue-request.svg)

*Figure 1. One request on the examined Debian system, 19:03:39 to 19:03:45 +0100 on 2026-12-26. The running demo agent was not the client.*

## Verdict

- `geoclue-2.0` version `2.7.2-2` is installed on the examined Debian system and marked `Auto-Installed: 1`. No installed package hard-depends on it. The installed `libqt5positioning5` Recommends it. The package registration timestamp is 2025-09-11 12:11:21 +0200, in a Debian 13 desktop batch of 2,250 package-list writes. Calling that the initial install is a strong inference because readable apt and dpkg logs from September 2025 are gone.
- The package ships `/usr/libexec/geoclue-2.0/demos/agent` and the autostart entry `geoclue-demo-agent`. The demo agent autostarts at graphical login. It is an authorization agent, not a location client.
- `geoclue.service` is static and D-Bus activated. The surviving journal shows 23 service starts between 2026-05-15 and 2026-12-26. `kded6` requested 22. The night-light settings module requested one.
- On 2026-12-26 at 19:03:39 +0100 an investigation client set `DesktopId=geoclue-demo-agent` and called `Start`. GeoClue requested a passive WiFi scan from `wpa_supplicant`, then contacted `api.beacondb.net:443` over TLS 1.3. The largest encrypted application record is 11,316 bytes on the wire. The reply was a 25,000 m IP-fallback location described as `ipf fallback (from WiFi data)`. This was an on-demand lookup, not idle traffic. The running demo agent was not the requester.
- On 2026-12-27 at 09:17:56 +0100 a user autostart override with `Hidden=true` was created and the demo agent user unit was stopped. The system service remained active, the package remained installed, and no post-change login tested the override.
- The signed Debian archive and all 23 regular package files match the installed GeoClue files. KDE's Night Light and Qt GeoClue2 plugins are loaded inside `kded6`. They are stock components, not a hidden standalone client.
- The examined build contains upstream issue #218, a local below-threshold D-Bus location disclosure fixed in 2.8.1. The observed client used zero thresholds and did not exercise that bug. No published CVE was found in dated searches. No bug or CVE submission was made.

You should control your own computer. You can see which package starts an authorization agent at login, which service answers a location request, which endpoint receives it, and how to turn each part off. You can also tell the difference between what was observed on the wire, what the source defines, and what remains unknown. The encrypted request disclosed radio-derived location-query data to a remote service. It is not proof of a crime, intent, or harm.

## Case context and cross-check

The observed request occurred at **University Hospital in Innsbruck** (**Universitätsklinikum Innsbruck**) while the laptop was connected to the hospital WiFi network **`tk-patienten-internet`**. The passive scan covered the whole radio neighborhood, not only that network. No hospital record or hospital software is known to have received the WiFi list. The visible remote recipient was BeaconDB. What the hospital network logged is unknown.

BeaconDB returned **latitude 47.2833, longitude 11.5167, accuracy 25,000 metres**, with `fallback: ipf`. GeoClue described it as `ipf fallback (from WiFi data)`. These are coarse IP-fallback coordinates, not proof of a WiFi position match or a precise street fix.

This edition reconciles the original record with the [second team's public report](https://github.com/dnouri/geoclue-ikb.at) and its later local research. The second investigation adds package, source, D-Bus, and historical-state analysis. It does not provide a second packet capture. Its stronger claims are accepted only after recomputation or source review. That external report is a research reference. It is not covered by this repository's privacy or read-only assurances.

## Technical assistance

For technical assistance through the published ikb.at general mailbox, email `kundenservice@ikb.at`. For data-protection questions, email `datenschutz@ikb.at`. These addresses come from the official ikb.at pages. No dedicated technical or security mailbox was found. No message was sent during this research.

## Run a safe check first

Run the read-only check from this repository:

```sh
bash scripts/check-geoclue.sh
```

The script prints one label and exits 0 when the check completes. It exits 2 on usage errors. Add `--logs` to include at most 20 matching journal lines per source from the last 24 hours.

| Label | Meaning |
| --- | --- |
| `AFFECTED` | The exact demo process is running, or an enabled autostart entry with the exact demo `Exec` is effective. This means the examined condition is present, not that malware is present. |
| `HIDDEN OVERRIDE` | No exact demo process is running, and a `Hidden=true` entry suppresses a demo autostart entry. |
| `UNAFFECTED` | No exact demo process is running, and no demo autostart entry is effective. |
| `UNKNOWN` | An autostart entry is unreadable, so its effective state cannot be decided. |

These labels cover only the same-named autostart entries. They do not evaluate `NotShowIn` or `OnlyShowIn` against the current desktop. They do not assess BeaconDB traffic or issue #218.

The check makes no GeoClue D-Bus call, changes no service state, scans no WiFi, and sends no network packet. It needs no root. It will not trigger the request it helps you find. A diagnostic tool should not create the incident ;-)

The result describes present state. It cannot prove past requests. For a saved, sanitized bundle, run [scripts/collect-geoclue-evidence.sh](scripts/collect-geoclue-evidence.sh).

You can also inspect the main files by hand. Each command only reads local state:

```sh
dpkg-query -W geoclue-2.0
test -x /usr/libexec/geoclue-2.0/demos/agent && echo present
ls /etc/xdg/autostart/geoclue-demo-agent.desktop
ls ~/.config/autostart/geoclue-demo-agent.desktop
systemctl --user list-units --all '*geoclue*'
```

If the label is `AFFECTED`, decide whether you want the demo agent at all. Hiding it does not stop GeoClue. Disabling the WiFi source works separately. If the label is `HIDDEN OVERRIDE`, the packaged autostart entry is suppressed in current state, but the system service and WiFi source remain unchanged.

## What GeoClue is and why it was installed

GeoClue is a geoinformation service for Linux desktops from freedesktop.org. The system D-Bus service `org.freedesktop.GeoClue2` answers location requests from applications. Debian 13 trixie ships `geoclue-2.0` 2.7.2-2 with an installed size of 462 KiB. The package contains the service, the configuration file `/etc/geoclue/geoclue.conf`, the systemd unit, the D-Bus activation file, and the demo agent.

The package was not manually selected in the surviving APT state. `/var/lib/apt/extended_states` marks it `Auto-Installed: 1`. No installed package hard-depends on it. The installed `libqt5positioning5` Recommends it. The package's own Recommends (`avahi-daemon`, `iio-sensor-proxy`, `modemmanager`, and `wpasupplicant`) are installed, but those are outgoing recommendations and do not explain why GeoClue is present. The best-supported explanation is an automatic recommendation pull, most plausibly from Qt 5 positioning or the base desktop set. The exact transaction cannot be proved.

The timestamp for package registration comes from `/var/lib/dpkg/info/geoclue-2.0.list`, with mtime 2025-09-11 12:11:21 +0200. A separate Debian 12 installer ran on 2025-07-09. The September Debian 13 desktop batch contains 2,250 `.list` writes between 11:41:49 and 12:55:20. GeoClue belongs to the 1,445-write phase that includes Qt positioning and `kded6`. `plasma-workspace` follows in the separate 30-write phase at 12:43. These are registration events, not 2,250 proven first installations. Calling GeoClue's registration the initial install is a strong inference. Readable apt and dpkg logs begin 2025-12-03 23:37:37 +0100 and contain no GeoClue row through 2026-12-27. Root-only terminal logs were not searched. The exact transaction and any earlier history remain gaps.

Package file mtimes in December 2024 are archive and build times, not install dates. The signed Debian archive metadata verifies with the Debian keyring. The downloaded package hash is `5985a3d5e4b31aae1c5c038f7a8004a3de6c66cf6416f527cb0f0c82d4330207`. All 23 regular package files match the installed files, and `dpkg -V geoclue-2.0` is clean. This is archive and file evidence, not a source rebuild or a guarantee against memory-only tampering.

At runtime, `geoclue.service` is static and D-Bus activated. There is no `systemctl enable` symlink. The demo agent starts from the package-owned `/etc/xdg/autostart/geoclue-demo-agent.desktop` as a user systemd autostart unit at graphical login. The configuration enables the WiFi source, sets `submit-data=false`, leaves the `[wifi] url` lines commented, and has an empty `/etc/geoclue/conf.d`. Debian builds the package with `-Ddefault-wifi-url=https://api.beacondb.net/v1/geolocate` and sets no default submission URL. Debian patch 0001 also adds `ssid` to locate queries.

For the full reconstruction, see [docs/case-study.md](docs/case-study.md) and [docs/provenance.md](docs/provenance.md).

## Timeline

All timestamps are host local time. December timestamps use CET (UTC+1). Summer timestamps use CEST (UTC+2). The clock was NTP synchronized. `VERIFIED` means recorded in evidence or read from the installed package. `INFERRED` means a conclusion with a stated basis.

| When (host local) | Event | Status |
| --- | --- | --- |
| 2024-12-22 10:11:37 +0100 | Package payload mtimes for the service binary, config, unit, and D-Bus service file. These are archive and build times, not install time. | VERIFIED |
| 2024-12-24 18:06:58 +0100 | Autostart desktop file mtime. This is a build time, not install time. | VERIFIED |
| 2025-07-09 | A separate Debian 12 installer runs with 282 packages and no GeoClue or KDE location stack. | VERIFIED |
| 2025-09-11 11:41:49 to 12:55:20 +0200 | A Debian 13 desktop batch writes 2,250 package lists in six phases. | VERIFIED registration events |
| 2025-09-11 12:11:21 +0200 | `/var/lib/dpkg/info/geoclue-2.0.list` is written in the 1,445-write phase. Best evidence of package registration. | VERIFIED timestamp. INFERRED initial install |
| 2025-12-03 23:37:37 +0100 | Oldest surviving apt and dpkg log rotation begins. No GeoClue row follows through 2026-12-27. | VERIFIED |
| 2026-03-31 18:10:16 +0200 | First retained line in the full-journal capture. It is not GeoClue. Earlier logs are rotated out. | VERIFIED |
| 2026-05-15 16:10:11 +0200 | Earliest GeoClue journal event. The demo agent stops at the end of a long boot. Its prior start is outside retained logs. | VERIFIED event. GAP prior start |
| 2026-05-15 18:42:44 +0200 | Earliest observed demo-agent start. It repeats at later graphical logins. | VERIFIED |
| 2026-06-05 01:06:55 +0200 | First observed `geoclue.service` start, activated over system D-Bus by the night-light settings module. The demo agent logs "in use" from 01:07:00 to 01:07:12. The service exits at 01:08:12 after 60 s unused. | VERIFIED |
| 2026-06-11 09:48:40 +0200 | First observed activation by `kded6`. It becomes the dominant login-time requester. | VERIFIED |
| 2026-06-27 03:42:03 to 03:42:21 +0200 | The demo agent logs another `InUse` interval. A 41-byte Qt state file stores a position result timestamped 03:42:12 inside that interval. No historical network capture exists. | VERIFIED log and stored result. GAP transport, accuracy, and physical presence |
| 2026-12-26 14:21:32 +0100 | Desktop session starts. `kded6` activates `geoclue.service` and the demo agent starts. | VERIFIED |
| 2026-12-26 14:32 to 14:35 +0100 | Inspection sees both processes, no GeoClue TCP connection in a 45 s sample, only local sockets in demo-agent fds, and no user GeoClue config. | VERIFIED observation |
| 2026-12-26 14:58:19 +0100 | Demo agent and `geoclue.service` stop at session teardown. | VERIFIED |
| 2026-12-26 18:14:47 to 18:14:48 +0100 | New boot. `kded6` activates `geoclue.service`. The demo agent starts. Both run into the observed request. | VERIFIED |
| 2026-12-26 19:03:39 +0100 | The investigation client, with `DesktopId=geoclue-demo-agent`, calls `Start`. The running demo agent is not the client and stays running. | VERIFIED |
| 2026-12-26 19:03:39 to 19:03:45 +0100 | GeoClue requests a passive WiFi scan, resolves `api.beacondb.net` A and AAAA records, connects to TCP 443, completes TLS 1.3, and sends the 11,316-byte encrypted record at 19:03:45.099. A location update returns at 19:03:45. The client calls `Stop` and `DeleteClient`. No TCP connection appears before or after. | VERIFIED observation. Payload INFERRED |
| 2026-12-26 19:04:00 to 19:04:33 +0100 | Final encrypted exchange at 19:04:00.165 to .166 sends 39 bytes server to client, then 39 and 24 bytes client to server. No GeoClue TCP socket appears in the post-state at 19:04:33. `close()` was not traced. | VERIFIED observation. Close side GAP |
| 2026-12-27 09:17:56 +0100 | User autostart override with `Hidden=true` created. Demo-agent user unit stopped. User journal records Stopping and Stopped. | VERIFIED |
| 2026-12-27 10:00:47 +0100 | Final verification records demo-agent process count 0, the override present, and checks passing. | VERIFIED |
| 2026-12-27 12:16 +0100 | Live read-only check finds `geoclue.service` active since 2026-12-26 18:14:47, demo agent absent, `geoclue-2.0` 2.7.2-2 installed, `dpkg -V` clean, and the override present with mtime 09:17:56. | VERIFIED |
| 2026-12-27, after the override | A second active probe stalls in `CreateClient` until a demo agent is temporarily started, then returns the same coarse fallback. The temporary agent is stopped again. | VERIFIED active test. GAP next-login behavior |
| 2026-12-27, later research | Package signature and hashes, KDE plugin ownership, the historical Qt state, and upstream issue #218 are checked against local artifacts and source. | VERIFIED package and source facts. GAP historical exploitation |

The surviving journal holds 23 service starts and 23 demo-agent starts between 2026-05-15 and 2026-12-26. Of the 23 service activations, 22 came from `kded6` and one from the night-light settings module in `systemsettings`. No other requester appears. The journal does not show the demo-agent process as a D-Bus activation requester.

## How KDE reaches GeoClue

The desktop location client is loaded inside `kded6`. Package ownership and process maps identify `colorcorrectlocationupdater.so` from `plasma-workspace` and `libqtposition_geoclue2.so` from `libqt6positioning6-plugins`, together with `libQt6Positioning`. This explains why no separate Night Light client process appears. GeoClue remains a separate system service.

| Layer | Component | Evidence |
| --- | --- | --- |
| KDE integration | `colorcorrectlocationupdater.so` | Owned by `plasma-workspace` 4:6.3.6-2 and mapped in `kded6` |
| Qt integration | `libqtposition_geoclue2.so` and `libQt6Positioning` | Owned by Qt 6 positioning packages 6.8.2-3 and mapped in `kded6` |
| Location service | `/usr/libexec/geoclue` | Debian `geoclue-2.0` 2.7.2-2, activated over system D-Bus |
| Authorization | `/usr/libexec/geoclue-2.0/demos/agent` | Separate user process when enabled |

Loaded plugins and service activation do not prove a historical `Client.Start` call or a BeaconDB request at every login. A lingering `/org/freedesktop/GeoClue2/Client/1` object with `InUse=false` is also not proof of its owner or thresholds. See [the provenance report](docs/provenance.md).

## A historical position result

A 41-byte Qt Positioning state file decodes as a `QGeoPositionInfo` with a stored local timestamp of **2026-06-27 03:42:12**. That time lies inside the June `InUse` interval from 03:42:03 to 03:42:21. Night Light's automatic values match the stored coordinates after rounding to two decimals, while the packaged schema defaults are zero.

The file strongly corroborates a historical position result. It does not prove physical presence, accuracy, transport, BeaconDB involvement, request count, or payload. Its December modification time is not the June result time. Historical coordinates are withheld in the [redacted decode](evidence/historical-position.txt).

## A separate local disclosure in this build

Upstream issue #218 affects the examined 2.7.2 code. When a client uses a nonzero time or distance threshold, a below-threshold update can change the exported `Location` object and broadcast its properties to other system-bus peers. Upstream fixed the bug in 2.8.1 with commit `e2d5ae9a`. Debian's 2.7.2-2 patches do not touch that code.

The investigation client used zero thresholds and one initial update, so the observed request did not exercise issue #218. The later supplicant `PropertiesChanged` messages were not GeoClue location broadcasts. Saved Debian, NVD, and CVE.org searches on 2026-12-27 found no published CVE. No historical exploitation or unauthorized recipient is established. Read [the security context](docs/security-context.md). No bug or CVE submission was made.

## What left the machine

One location request was captured under the 2026-12-26 syscall trace between 19:03:39 and 19:03:45 +0100. A second active request occurred on 2026-12-27 and is labeled separately. The plaintext under TLS was never captured.

```mermaid
sequenceDiagram
    participant C as Investigation client
    participant G as geoclue.service
    participant W as wpa_supplicant
    participant D as DNS resolver
    participant B as api.beacondb.net
    C->>G: Start at 19:03:39.189 (DesktopId geoclue-demo-agent, STREET)
    G->>W: Scan(Type="passive") at 19:03:39.190
    W-->>G: ScanDone at 19:03:43.316 after 4.126 s from the scan call (62 BSS added)
    Note over G: One second settle, then refresh on cache miss
    G->>D: AAAA and A queries for api.beacondb.net at 19:03:44.866
    D-->>G: IPv6 and IPv4 answers, TTL 300
    G->>B: TCP connect at 19:03:44.931 to port 443, TLS 1.3 handshake
    G->>B: Five encrypted request records, largest 11,316 bytes at 19:03:45.099
    B-->>G: Encrypted response
    G-->>C: LocationUpdated at 19:03:45.164 (25,000 m, ipf fallback)
    C->>G: Stop at 19:03:45.168 and DeleteClient at 19:03:45.249
    G->>B: Final encrypted exchange at 19:04:00.165
```

### Observed on the wire

| Item | Observation |
| --- | --- |
| Trigger | A fresh D-Bus client set `DesktopId=geoclue-demo-agent`, `RequestedAccuracyLevel=6` (`STREET`), `DistanceThreshold=0`, and `TimeThreshold=0`, then called `Start` at 19:03:39.189. |
| WiFi scan | GeoClue sent `Scan(Type="passive")` to `wpa_supplicant` 0.0005 s after `Start`. Scan call to `ScanDone` took 4.126 s and ended at 19:03:43.316. GeoClue queried 105 pre-existing BSS objects, saw 7 removed, saw 62 added by the scan, and queried the 62 new objects. It fetched properties for 167 distinct BSS paths. In the truncated reply prefixes, 31 replies had an empty SSID, one of 148 visible signal values was at or below -90 dBm, and none had an SSID ending `_nomap`. |
| Recovered census | Later D-Bus recovery leaves 160 rows after seven removals. Of these, 131 have non-empty names and 29 are empty. Among the 131 candidates, 112 signal values survive and 19 are truncated. There are 8 distinct network-name values, reported only as a count. These are recovered candidates, not proof of the transmitted array length. |
| DNS and transport | DNS queries for `api.beacondb.net` type AAAA at 19:03:44.866298 and type A at 19:03:44.866524 returned IPv6 and IPv4 answers with TTL 300. The connection used IPv4 to port 443. TCP connect began at 19:03:44.931 and completed at 19:03:44.935. |
| TLS | TLS 1.3 with cipher `TLS_AES_256_GCM_SHA384` (`0x1302`), ephemeral ECDHE on `secp384r1` (`0x0018`), and a HelloRetryRequest. The client offered ALPN `h2`, `http/1.1`, and `http/1.0`. The selected protocol and SNI were not visible. |
| Bytes | The client sent 12 TLS records totaling 12,783 bytes on the wire. The server sent 13 records totaling 5,173 bytes. The session has 25 records and 17,956 wire bytes. The five request-phase application-data records total 11,575 bytes on the wire, or 11,550 bytes of ciphertext. The largest record is 11,316 bytes on the wire at 19:03:45.099060, with 11,311 bytes of ciphertext. No other remote TCP host appears. |
| Byte bound | TLS 1.3 adds one content-type byte and a 16-byte AEAD tag per record, plus optional padding. The largest record carries at most 11,294 bytes of plaintext. The five request-phase records carry at most 11,465 bytes of combined plaintext before padding. These bounds are not JSON lengths. |
| Result and cleanup | The last main-exchange TLS bytes were read at 19:03:45.163. `LocationUpdated` arrived at 19:03:45.164 with accuracy 25,000.0 m and description "ipf fallback (from WiFi data)". `Stop` arrived at 19:03:45.168 and `DeleteClient` at 19:03:45.249. No separate submission request occurred. |
| Afterward | The service and demo agent stayed running. Manager `InUse` was false at 19:13:50. At 19:04:09.590 to .596 the GeoClue D-Bus thread received one `BSSRemoved` and two wpa `PropertiesChanged` messages after `Stop`. No new scan, DNS query, or TCP session followed. The cause is unknown. |

### Inferred reconstruction

These conclusions come from record arithmetic, recovered D-Bus objects, and source behavior. They are not wire observations.

| Item | Inference and limit |
| --- | --- |
| HTTP/2 | With no TLS padding and the expected libsoup/nghttp2 framing, the request records fit a 24-byte preface, 27-byte SETTINGS, 13-byte WINDOW_UPDATE, 107-byte HEADERS, and 11,294-byte DATA frame. Subtracting the DATA header gives an inferred 11,285-byte JSON body. ALPN and frame boundaries remain encrypted. See [the protocol analysis](docs/protocol.md). |
| Candidate consistency | Serializing 131 recovered candidates with `age:0` produces 10,875 bytes in Python and JSON-GLib. The inferred body leaves 410 bytes for plausible age digits. This supports roughly 131 entries but is not unique. Missing ages prevent an exact length, and 19 missing signal values can change filter outcomes. |

### Defined by the installed source

These values come from GeoClue 2.7.2, Debian 2.7.2-2 packaging, and the installed files. They are not decrypted from this event.

| Item | Source-defined value |
| --- | --- |
| Endpoint | `POST https://api.beacondb.net/v1/geolocate` |
| Headers | `Content-Type: application/json` and `User-Agent: geoclue/2.7.2 (Debian GNU/Linux; 13 (trixie))`. No URL API key is present. |
| Body | A JSON object from `gclue_mozilla_create_query()`. A `wifiAccessPoints` array appears only when at least two non-ignored BSS entries exist. |
| Entry fields | `macAddress` as a lower-case colon-separated BSSID, `ssid` added by Debian patch 0001, `signalStrength` as an integer in dBm, and `age` as integer milliseconds. No `frequency` field appears in a locate query. |
| Filters | GeoClue ignores a BSS with a missing BSSID, an empty SSID, or an SSID ending `_nomap`. It also ignores BSS entries at or below -90 dBm when first seen. |
| Response inference | The returned description "ipf fallback (from WiFi data)" means the query label was "WiFi". GeoClue sets that label only when `has_bss` is true and `has_tower` is false. The source and returned description support the inference that the request had at least two `wifiAccessPoints` entries and no `cellTowers` or top-level `radioType`. TLS prevented direct confirmation. |
| Submission | `submit-data=false` disables the separate `/v2/geosubmit` path, which applies only to GPS or NMEA-derived fixes. It does not disable the locate lookup. |
| Config | `/etc/geoclue/geoclue.conf` enables `[wifi]`, comments out the `url` lines, and sets `submit-data=false`. `/etc/geoclue/conf.d` is empty. `/etc/geolocation` is absent. Debian rules set the BeaconDB locate URL, and no default submit URL is compiled in. |

### Unknown

- The exact JSON payload, number of access points, BSSIDs, SSIDs, signal strengths, ages, and JSON byte length. TLS 1.3 encrypted the body, and `strace -s 200` truncated each captured buffer to 200 bytes.
- The HTTP header boundary, SNI string, and negotiated ALPN protocol.
- The raw server response body. Client-visible coordinates were captured and are reported above as coarse IP-fallback values.
- The time and side of the socket close. `close()` was not traced.
- The cache state before the request. The request was a cache miss. Cache-hit behavior was not exercised.
- Whether `kded6` itself calls `Start`. The journal proves service activation only.
- Historical traffic before 2026-12-26. The 45 s afternoon sample and the pre- and post-request samples saw no GeoClue TCP connection. The June 2026 "in use" intervals have no network capture.

## Request trigger, cache, and periodic behavior

Any client on the system bus can call `Manager.CreateClient`, set `DesktopId` and `RequestedAccuracyLevel`, and call `Client.Start`. A client with no detected XDG desktop identity is treated as a system app and bypasses the per-user authorization agent. Configured applications with `allowed=true` also bypass it. Other applications use an authorization agent. The demo agent is listed in the agent whitelist.

On `Start`, GeoClue creates a per-client locator and starts each source whose available accuracy is at or below the requested level, excluding `NONE`. The WiFi source reports available accuracy `min(configured, STREET)` when a WiFi interface exists, `CITY` when it does not, and `NONE` when the locate URL is unreachable. The observed request asked for level 6, `STREET`.

| Mechanism | Source-defined behavior | Observed in this event |
| --- | --- | --- |
| Start and scan | WiFi start requests a passive scan through `wpa_supplicant` (`Interface.Scan(Type="passive")`), reads existing BSS objects, and subscribes to `BSSAdded` and `BSSRemoved`. `ScanDone` schedules a refresh one second later when BSS data changed. | The scan started 0.0005 s after `Start`, took 4.126 s from scan call to `ScanDone`, and produced 62 BSS additions. DNS began 1.550 s after `ScanDone`. GeoClue schedules one second of settle time. The remaining 0.55 s is event-loop and resolver delay that the trace does not separate. |
| In-memory cache | The key is the sorted BSSID array plus any cell tower tuple. Entries live up to 48 hours and are pruned every 24 hours, on stop, and on low-memory warnings. Signal strengths match within ±5 dBm. A hit copies the stored location with a fresh timestamp and avoids the network. No cache is written to disk. | The lookup reached BeaconDB, so it was a miss. The cache state before the request was not captured. Cache-hit behavior was not tested. |
| Periodic scans | While a client is active, GeoClue schedules the next scan after 10 s when WiFi accuracy is `STREET` or better, otherwise after 300 s. Each scan that changes the BSS list schedules a refresh after one second. | Requested accuracy was `STREET`. `Stop` arrived 1.9 s after `ScanDone`, before the 10 s timer. No periodic scan ran for this client. |
| Stop | `Client.Stop` releases the locator, stops the WiFi source, disconnects BSS signals, cancels scan timers, clears BSS proxy tables, and prunes expired cache entries. | `Stop` arrived at 19:03:45.168 and `DeleteClient` at 19:03:45.249. No new scan, DNS query, or TCP session followed. One `BSSRemoved` and two `PropertiesChanged` messages arrived at 19:04:09, with unknown cause. |
| Submission | Submission runs only when `submit-data=true`, only for GPS or NMEA fixes, with an accepted accuracy radius of at most 100 m and at least 60 s between submissions. | Disabled by `submit-data=false`. No submission request was observed. |

One request was captured in the 2026-12-26 syscall trace. A second active request occurred on 2026-12-27. Idle egress, cache hits, longer periodic behavior, and long-term patterns remain unmeasured. The captured request was on demand, not spontaneous background polling.

## The demo agent is an authorization agent

The name `geoclue-demo-agent` suggests a program that asks GeoClue where you are. In GeoClue 2.7.2 it does the opposite. The process `/usr/libexec/geoclue-2.0/demos/agent` is an authorization agent. It connects to the system bus, exports `org.freedesktop.GeoClue2.Agent` at `/org/freedesktop/GeoClue2/Agent`, sets `MaxAccuracyLevel` to `EXACT` (8), and calls `Manager.AddAgent("geoclue-demo-agent")`. On `AuthorizeApp(desktop_id, req_accuracy_level)` it shows a desktop notification: "Allow '%s' to access your location information?" with Yes and No actions. Authorization is false unless the Yes action is selected. It watches the Manager `InUse` property. It does not call `CreateClient`, set accuracy thresholds, or call `Client.Start`.

Debian ships `/usr/libexec/geoclue-2.0/demos/agent` and `/etc/xdg/autostart/geoclue-demo-agent.desktop` inside `geoclue-2.0`. The desktop entry sets `NoDisplay=true` and `NotShowIn=GNOME`, and it executes the agent directly. The separate `geoclue-2-demo` package contains the `where-am-i` client demo and was not installed. That demo defaults to `EXACT` with zero thresholds, but it did not run in this event.

The observed request came from a fresh D-Bus client created for the investigation, using the demo agent's `DesktopId` as its application identity. The running demo-agent process was not the client and stayed running. The name describes who answers the authorization prompt, not who asks for your location.

Stopping the demo agent removes the packaged autostart authorization prompt. It does not stop `geoclue.service`, disable the WiFi source, or prevent other clients from calling `Start`.

## What happened afterward

On 2026-12-27 at 09:17:56 +0100, a user autostart override was created at `~/.config/autostart/geoclue-demo-agent.desktop` with `Hidden=true`, and the demo-agent user unit was stopped. The user journal records Stopping and Stopped at 09:17:56. At 10:00:47, final verification recorded a demo-agent process count of 0, the override present, and checks passing.

At 12:16 +0100, a live read-only check found `geoclue.service` still active, running since 2026-12-26 18:14:47. The demo agent was absent. `geoclue-2.0` 2.7.2-2 was installed. `dpkg -V geoclue-2.0` was clean. The override was present with mtime 09:17:56.

The system service was not stopped. The package was not removed or modified. The override is a user-level hide, not a package change or a system-service stop.

A second active probe after the override first stalled in `CreateClient`. GeoClue 2.7.2 waited for an authorization agent. Starting the demo agent temporarily allowed the request to proceed and returned the same coarse `ipf` fallback. The temporary agent was stopped again. This explains one effect of removing the authorization helper, but no post-change login or reboot was observed, so the next-login effect of `Hidden=true` remains untested.

## Privacy implications

The best-supported explanation is an automatic recommendation pull, not a manual choice in the surviving APT state. The exact transaction is unknown. The service is D-Bus activated at desktop login, and the package autostarts an authorization agent. The shipped configuration enables the WiFi source, and Debian compiles in BeaconDB's locate URL. A user can therefore have a working WiFi location path without opening a map or choosing BeaconDB.

The request the source builds contains nearby access point identifiers and network names. Each entry has a BSSID in `macAddress`, an `ssid`, a signal strength, and an age. These are identifiers of nearby access points, not the WiFi MAC address of the client device. A passive scan sees nearby access points, and GeoClue also reads BSS entries that `wpa_supplicant` already cached. The exact list sent in this event is unknown because TLS encrypted it. Even so, the request type is established and the source plus response strongly indicate at least two WiFi entries. A 25,000 m result does not shrink the request to something coarse. The encrypted request can still carry fine radio-neighbourhood data.

The result was an IP fallback. The description "ipf fallback (from WiFi data)" means GeoClue labelled the query as WiFi and BeaconDB returned fallback `ipf`. BeaconDB's source defaults `considerIp` to true and can return an IP-based fallback. The returned accuracy was 25,000.0 m. Do not describe this event as a precise street-address fix. Do not describe it as an empty request either.

`submit-data=false` is not a network off switch. It disables the separate `/v2/geosubmit` path for GPS or NMEA fixes. It does not stop the locate query. This event had no submission request.

On the authorization path, any client on the system bus can create a client and call `Start`. Clients with no detected XDG desktop identity, treated as system apps, bypass the per-user agent. Configured applications with `allowed=true` do too. The demo agent is one listed agent. The observed request used its `DesktopId`.

BeaconDB's published notice says HTTP access logs use NGINX's default format with IP address, date and time, URL, and user agent, and are deleted after 28 days. It says it does not record identifying information from the geolocate request body, such as queried MAC addresses or the returned location. The User-Agent in this build identifies GeoClue 2.7.2 on Debian GNU/Linux 13 trixie. BeaconDB calls itself experimental and may be inaccurate or unreliable. Its parser reads `macAddress` and optional `signalStrength` and ignores an `ssid` field, while Debian's patched GeoClue sends `ssid`. The notice and source are public claims, not an inspection of BeaconDB's logs.

For raw geosubmit data, BeaconDB says it keeps a copy for research, with no fixed retention period published. Its source saves raw JSON with timestamp, latitude, longitude, and user agent. That path was disabled here. It matters to anyone who turns `submit-data=true`. BeaconDB also publishes access point data in obfuscated form, so others must observe the same MAC address and SSID to use it, and it offers `_nomap` as an access-point opt-out. GeoClue already omits SSIDs ending `_nomap`.

The demo agent logged "Geolocation service in use" on 2026-06-05 and 2026-06-27. Those logs prove a client used the service. No network capture exists for either interval, so destinations and payloads are unknown. The 23 service activations show that `kded6` and the night-light module ask for GeoClue at login or settings time. Activation does not prove a location query.

Your computer should tell you when it looks up your surroundings and let you say no. A compiled-in default is not a decision by the person at the keyboard.

## Preserve evidence and possible reporting routes

Keep the original state before changing anything.

- Do not change packages, services, configuration, or logs before capturing. Do not trigger a new location request if you want to preserve the current state.
- Copy logs before rotation or vacuum. On the examined Debian system, journal vacuuming left live user history beginning 2026-12-16. The preserved full-journal capture begins 2026-03-31 and holds the May to December history. Older apt and dpkg logs are already gone. Surviving logs begin 2025-12-03.
- Record exact local timestamps with UTC offset, package versions, file checksums, autostart entries, process arguments, user units, and configuration. Note that payload content is encrypted and that the original event is an observation, not proof of a crime or intent.
- Use `scripts/collect-geoclue-evidence.sh --logs` to write a local sanitized bundle with `manifest.sha256`. The manifest is local integrity only. It is not signed or remotely attested. The sanitizer replaces common identifiers but is not a general secret scanner.
- Private evidence file hashes and public sanitized derivatives are listed in [docs/evidence.md](docs/evidence.md). The retained evidence covers package provenance, installed configuration, the full-journal capture, the network trace, and the before and after state of the change. The protocol notes are in [docs/protocol.md](docs/protocol.md). Legal and disclosure notes are in [docs/legal-and-disclosure.md](docs/legal-and-disclosure.md).

### Possible routes in Austria

| Route | Published contact | Limitation |
| --- | --- | --- |
| CERT.at | `reports@cert.at` preferred, `team@cert.at` for other mail, or phone +43 1 5056416-78. Email is preferred. | Accepts IT security incident reports. Not a general IT helpdesk. Office hours are Monday to Friday 8:00 to 18:00, excluding 24 and 31 December. |
| Austrian Data Protection Authority complaint | `dsb@dsb.gv.at`, post to Österreichische Datenschutzbehörde, Barichgasse 40-42, 1030 Wien, or the online form. | The complaint procedure is generally free, but a fee of up to EUR 400 may be charged or a complaint rejected if it is not essentially about protecting data-protection rights. The DSB frames a complaint on the complainant's view. |
| Controller breach notification | `dsb@dsb.gv.at` or post. | Article 33 GDPR requires notification without undue delay and, where feasible, within 72 hours after becoming aware, unless the breach is unlikely to risk rights and freedoms. The DSB breach form is not for an affected person's complaint. |
| Criminal complaint (Strafanzeige) | Any police station, or in writing or in person at a public prosecutor's office. | Available for acts relevant under criminal or administrative criminal law. Filing does not establish that an offence occurred. |
| Bundeskriminalamt Cybercrime-Meldestelle | `against-cybercrime@bmi.gv.at` | Accepts a description for an assessment. The office says this is not an official report. Its preservation tips are to save messages and screenshots, delete nothing even if it looks incriminating, change nothing, note exact dates and times, and bring the device if possible. |

The ikb.at privacy page lists Wickenburgergasse 8, 1080 Wien for the supervisory authority. The authority's current contact page lists Barichgasse 40-42, 1030 Wien. Use the authority page for current details.

These pages describe routes. They do not establish a crime, a GDPR violation, intent, or harm. This record gives no legal conclusion.

## Control GeoClue yourself

The [full hardening guide](docs/hardening.md) covers source selection, fixed locations, endpoint blocking, Night Light, masking, package removal, and reversal. The important distinction is that the demo agent authorizes clients while the GeoClue service performs lookups.

**Avoid the static-source trap.** In GeoClue 2.7.2, disabling both `[wifi]` and `[static-source]` can create a CITY-accuracy GeoIP-only web source that still queries BeaconDB. Keep the static source enabled when disabling WiFi, or mask the service.

### Hide and stop only the demo agent

To stop the packaged autostart prompt without removing the package or stopping `geoclue.service`, create a user override and stop the running user unit.

Create the autostart directory if needed with `mkdir -p ~/.config/autostart`. Then create `~/.config/autostart/geoclue-demo-agent.desktop` with these lines:

```ini
[Desktop Entry]
Type=Application
Name=GeoClue Demo Agent
Exec=/usr/libexec/geoclue-2.0/demos/agent
Hidden=true
```

List the user units and stop the active demo-agent unit. On the examined Debian system the observed unit name is:

```sh
systemctl --user list-units --all '*geoclue*'
systemctl --user stop 'app-geoclue\x2ddemo\x2dagent@autostart.service'
```

If your desktop uses `geoclue-demo-agent.service`, stop that unit instead. Stopping the process alone is temporary. The override is meant to suppress the packaged autostart entry at the next graphical login. No post-change login was observed on the examined Debian system, so that effect is untested.

To reverse the change, remove `~/.config/autostart/geoclue-demo-agent.desktop`, then log out and back in or start the user unit again. `geoclue.service` was never stopped. No packaged file changes, so `dpkg -V geoclue-2.0` stays clean.

### Optionally turn off the WiFi locate source

WiFi location is enabled in `/etc/geoclue/geoclue.conf` as `[wifi] enable=true`. Back up the file, set `enable=false` in the `[wifi]` section, and restart the system service:

```sh
sudo cp -a /etc/geoclue/geoclue.conf /etc/geoclue/geoclue.conf.bak
sudoedit /etc/geoclue/geoclue.conf
sudo systemctl restart geoclue.service
```

When the static source stays enabled, this stops the WiFi/Web source and its BeaconDB lookup path. It leaves the package installed and leaves other configured sources, other clients, and the system service in place. It does not change the demo agent. `scripts/check-geoclue.sh` reads the compiled BeaconDB string and reports WiFi, static-selected, or GeoIP-only source selection while leaving other sources unassessed. It does not collect system-wide service state.

To reverse the change, restore the backup and restart the service:

```sh
sudo cp -a /etc/geoclue/geoclue.conf.bak /etc/geoclue/geoclue.conf
sudo systemctl restart geoclue.service
```

Stopping `geoclue.service` on its own is not part of either step. The service is D-Bus activated, so a client can start it again.

## Scripts and tests

The repository contains two read-only Bash scripts and a fixture test suite. The common commands are:

```sh
bash scripts/check-geoclue.sh
bash scripts/check-geoclue.sh --logs
bash scripts/collect-geoclue-evidence.sh --logs --output "${TMPDIR:-/tmp}/geoclue-evidence"
bash tests/run-tests.sh
```

| File | Purpose | Notes |
| --- | --- | --- |
| [scripts/check-geoclue.sh](scripts/check-geoclue.sh) | Prints `AFFECTED`, `HIDDEN OVERRIDE`, `UNAFFECTED`, or `UNKNOWN`, plus package, compiled endpoint, source path, autostart, process, user-unit, config, and optional log details. | `--logs` is optional. Exit 0 means the check completed. Exit 2 means a usage error. `--help` is supported. |
| [scripts/collect-geoclue-evidence.sh](scripts/collect-geoclue-evidence.sh) | Writes a sanitized bundle with `README.txt`, `check.txt`, `package.txt`, `autostart.txt`, `processes.txt`, `systemd-user.txt`, `geoclue-config.txt`, `logs.txt`, and `manifest.sha256`. | Supports `--logs` and `--output DIR`. Default output is `./geoclue-evidence-<UTC timestamp>`. Refuses an existing output path and creates a mode-700 directory. |
| [tests/run-tests.sh](tests/run-tests.sh) | Runs fixture tests with temporary directories and PATH shims. | Recorded result: 216 passed, 0 failed. Instrumented fixture trees hashed unchanged, and forbidden-operation shims recorded no calls. |
| [tests/verify-repository.py](tests/verify-repository.py) | Checks privacy patterns, local links, SVG syntax, evidence hashes, and TLS totals. | Recorded result in [tests/repository-checks.txt](tests/repository-checks.txt). See [tests/README.md](tests/README.md) for the verification scope and the later [live smoke check](tests/live-check.txt). |

Safety rules: the scripts make no GeoClue D-Bus call, change no service state, install no package, scan no WiFi, run no network command, and need no root. Package queries use local `dpkg-query`, `rpm -q`, or `pacman -Q`. The package names checked are `geoclue-2.0` on Debian, `geoclue2` on rpm systems, and `geoclue` on pacman systems. Process detection reads `/proc/<pid>/cmdline` and matches the exact first argument `/usr/libexec/geoclue-2.0/demos/agent`. The script cannot match itself.

Sanitization: exact home, current user name, full and short host name, MAC-like tokens, and single-quoted log tokens become placeholders such as `<user>`, `<host>`, `<mac>`, and `<redacted>`. URL query strings and userinfo in the config report become `<redacted>`.

Inspect free-text logs before sharing a bundle. Generated `geoclue-evidence*` directories are ignored by Git, but a private destination outside the checkout is safer.

Limits: the result describes current state only. Process detection misses processes hidden by `/proc` permissions, alternate paths, or wrappers. Autostart inspection covers only the system entry and the same-named user entry. It does not evaluate `NotShowIn` or `OnlyShowIn` against the live session. System-wide `geoclue.service` state is not collected. Config inspection reads explicit values and searches the binary for BeaconDB, but it cannot enumerate every compiled default or prove source behavior for another version. Logs cover the last 24 hours at priority `info` or higher, with at most 20 lines per source. The sanitizer is not a general secret scanner. The manifest is not signed or remotely attested.

Fixtures cover affected, unaffected, hidden override, unreadable entries, quoted `Exec`, `Hidden=false`, system hidden, rpm, pacman, compiled endpoint detection, empty URLs, GLib Boolean edge cases, WiFi, static-selected and GeoIP-only source paths, ACL-inherited and ordinary private bundle permissions, quoted paths, help, usage errors, safety invariants, and bundle integrity. `GEOCLUE_ROOT` prefixes system paths for offline fixtures. Safety assertions cover fixture trees and forbidden network, D-Bus, service-mutation, and wireless-scan operations in the instrumented cases. Package queries are expected local reads.

## Contacting ikb.at

These contacts were verified on official ikb.at pages on 2026-12-27. No message was sent, and delivery was not tested. The site shows addresses in obfuscated `(at)` form with `mailto:` links. The values below are the decoded addresses.

| Address | Published role | Limitation |
| --- | --- | --- |
| `kundenservice@ikb.at` | General customer service, published on the contact and imprint pages. Best published email for technical assistance. The imprint lists it for customer service, feedback, general inquiries, and Digital Service Act contact points. | A general mailbox, not a published technical, IT, or security mailbox. Technical fault reporting is published mainly by telephone and contact form. Suitability, response time, and technical handling are not stated. |
| `datenschutz@ikb.at` | Data protection officer, published on the privacy page. | A data-protection contact, not a confirmed technical incident route. |

Other published channels: free hotline `0800 500 502`, Monday to Friday 8:00 to 17:00. From outside Austria, `+43 512 502-5639`. Switchboard `+43 512 502`. Fault hotline `0512 502 8000`, around the clock. Contact form: <https://www.ikb.at/kundenservice/kontaktformular>.

No dedicated IT, NOC, or security email was found on the official pages checked: `/kontakt`, `/impressum`, `/datenschutz-cookies`, `/internet` and its main subpages, `/kundenservice/faq`, `/kundenservice/kontaktformular`, and `/stoerungen`. `https://www.ikb.at/.well-known/security.txt` returned the site's TYPO3 error page. ikb.at is the official site of Innsbrucker Kommunalbetriebe AG. Its privacy page names the controller as Innsbrucker Kommunalbetriebe Aktiengesellschaft with `kundenservice@ikb.at` and names `datenschutz@ikb.at` for the data protection officer.

## Primary sources

All URLs were accessed on 2026-12-27. Facts are as published on that date.

**Cross-check and security.** [Second team's public report](https://github.com/dnouri/geoclue-ikb.at), [issue #218](https://gitlab.freedesktop.org/geoclue/geoclue/-/work_items/218), [fix commit e2d5ae9a](https://gitlab.freedesktop.org/geoclue/geoclue/-/commit/e2d5ae9ae5cd18d406cdf513e6a65fc09366ef23), [2.8.1 release](https://gitlab.freedesktop.org/geoclue/geoclue/-/tags/2.8.1), and [Debian security tracker](https://security-tracker.debian.org/tracker/source-package/geoclue-2.0). No bug or CVE submission was made.

**GeoClue 2.7.2.** Upstream tag `2.7.2`, commit `ab0a7a447ac037d5043aa04df3030796bf47d94d`: [README.md](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/README.md), [NEWS](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/NEWS), [gclue-mozilla.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-mozilla.c), [gclue-wifi.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-wifi.c), [gclue-web-source.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-web-source.c), [gclue-service-client.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-service-client.c), [gclue-locator.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-locator.c), [gclue-config.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-config.c), [gclue-enums.h](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/public-api/gclue-enums.h), [demo/agent.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/demo/agent.c), [demo/gclue-service-agent.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/demo/gclue-service-agent.c), [demo/where-am-i.c](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/demo/where-am-i.c), [desktop entry template](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/demo/geoclue-demo-agent.desktop.in.in), [Manager.xml](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/interface/org.freedesktop.GeoClue2.Manager.xml), [Client.xml](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/interface/org.freedesktop.GeoClue2.Client.xml), [Agent.xml](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/interface/org.freedesktop.GeoClue2.Agent.xml), and [meson_options.txt](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/meson_options.txt).

**Debian 2.7.2-2.** [Source tree](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/), [debian/rules](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/rules/), [patch 0001](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/patches/0001-Mozilla-Include-SSID-for-geolocate-and-submission-re.patch/), [patch 0002](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/patches/0002-Mozilla-replace-rather-than-append-User-Agent.patch/), [patch 0003](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/patches/0003-Web-Source-Set-User-Agent-on-Soup-Session-Constructi.patch/), [patch series](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/patches/series/), [changelog](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/changelog/), [copyright](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/copyright/), [data/geoclue.conf.in](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/data/geoclue.conf.in/), [data/geoclue.5.in](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/data/geoclue.5.in/), [package page](https://packages.debian.org/trixie/geoclue-2.0), [file list](https://packages.debian.org/trixie/amd64/geoclue-2.0/filelist), and [geoclue-2-demo file list](https://packages.debian.org/trixie/amd64/geoclue-2-demo/filelist).

**BeaconDB.** [Site](https://beacondb.net/), [privacy notice](https://beacondb.net/privacy/), [source repository](https://codeberg.org/beacondb/beacondb) pinned at main commit `676ae056500703a0af92c3ff8f3f71db92afdc63` (2026-11-29), [geolocate.rs](https://codeberg.org/beacondb/beacondb/src/commit/676ae056500703a0af92c3ff8f3f71db92afdc63/src/geolocate.rs), [geosubmit.rs](https://codeberg.org/beacondb/beacondb/src/commit/676ae056500703a0af92c3ff8f3f71db92afdc63/src/submission/geosubmit.rs), [issue #12](https://codeberg.org/beacondb/beacondb/issues/12), and the [Ichnaea geolocate API reference](https://ichnaea.readthedocs.io/en/latest/api/geolocate.html).

**ikb.at.** [Kontakt](https://www.ikb.at/kontakt), [Impressum](https://www.ikb.at/impressum), [Datenschutz und Cookies](https://www.ikb.at/datenschutz-cookies), [Internet](https://www.ikb.at/internet), [Störungen](https://www.ikb.at/stoerungen), and [Kontaktformular](https://www.ikb.at/kundenservice/kontaktformular).

**Reporting routes.** CERT.at: [Vorfall melden](https://www.cert.at/de/services/vorfall-melden), [Kontakt](https://www.cert.at/de/ueber-uns/kontakt), [Impressum](https://www.cert.at/de/ueber-uns/impressum). Austrian Data Protection Authority: [Beschwerde](https://dsb.gv.at/eingabe-an-die-dsb/beschwerde), [Kontakt](https://dsb.gv.at/ueber-die-datenschutzbehoerde/kontakt), [Meldung Data Breach](https://dsb.gv.at/eingabe-an-die-dsb/-meldung-data-breach). Criminal complaint: [oesterreich.gv.at](https://www.oesterreich.gv.at/de/lexicon/S/Seite.991293), [Unternehmensserviceportal](https://www.usp.gv.at/services/suchen-und-finden/lexikon/strafanzeige.html), and [Bundeskriminalamt](https://www.bundeskriminalamt.at/212/wie_erstatte_ich_anzeige/start.html).

Two source caveats apply. DSB pages could not be fetched directly over TLS from the research environment and were read through a public reader proxy from the official URLs, so recheck them before relying on them. Debian's `geoclue(5)` manpage still prints old Mozilla Location Service default URLs. The 2.7.2-2 source and `debian/rules` define the current behavior.

## Explicit gaps

1. No readable APT history or dpkg transaction log records 2025-09-11. Root-only terminal logs were not searched. The initial install date is inferred from the package-list mtime and batch context. The exact installing transaction and requester cannot be proved. Earlier history is incomplete.
2. No journal exists before 2026-03-31. The boot listing begins 2026-04-02. The earliest GeoClue event is the demo-agent stop at 2026-05-15 16:10:11 +0200. The earliest observed demo-agent start is 2026-05-15 18:42:44 +0200. Earlier starts and service activations are unobserved.
3. No historical network capture exists. The 2026-06-05 and 2026-06-27 `InUse` intervals prove client activity, not destination or payload. The Qt state adds a stored position result on 2026-06-27, not its transport, accuracy, or physical attestation. The 45 s sample on 2026-12-26 at 14:32 to 14:35 saw no TCP connection.
4. TLS 1.3 plaintext is unknown. HTTP/2 and an 11,285-byte body are structural inferences. Roughly 131 transmitted entries fit the recovered census and JSON-length reconstruction, but the exact access points, BSSIDs, SSIDs, signal strengths, ages, headers, JSON bytes, SNI, and selected ALPN remain unknown. `strace -s 200` truncated buffers. No session key log exists.
5. One request was captured in the 2026-12-26 syscall trace. A second active request occurred on 2026-12-27. The cache state before the captured request is unknown. Cache hits, idle egress, longer periodic scans, and long-term traffic are unmeasured. `Stop` arrived before the 10 s scan timer.
6. The socket close time and initiator are unknown. The final main-exchange read is 19:03:45.163. A final encrypted 39, 39, 24 byte exchange occurs at 19:04:00.165. The connection is gone by 19:04:33. The cause of the 19:04:09 D-Bus and wpa messages is unknown.
7. Whether `kded6` itself calls `Start` is unknown. The journal proves only that it asks systemd to activate `geoclue.service`.
8. The next-login effect of the `Hidden=true` override is untested. The override is a user-level hide, not a package removal or system-service stop. No login or reboot after the change was observed.
9. The 45 s afternoon sample and the request window are short. Continuous or idle traffic at other times is unknown.
10. BeaconDB retention for raw geosubmit data is unspecified. The 28-day statement covers HTTP server logs only. That path was disabled here. BeaconDB's parser ignores `ssid` in locate queries, while Debian sends it. No inspection of BeaconDB's actual logs was done.
11. The returned coordinates are coarse IP-fallback values, not a demonstrated WiFi fix. The exact historical Qt coordinates are withheld. No raw server response body was decrypted.
12. Legal routes are published routes, not findings. No crime, GDPR violation, intent, harm, or exploitation of issue #218 is established. ikb.at email delivery was not tested. No dedicated ikb.at technical mailbox was found. Public sources are as of 2026-12-27 and can change.
13. Package files match the Debian archive, but no source rebuild was done. Root-only process maps, environment, executable-link, and local polkit-rule inspection remain gaps. Memory-only tampering cannot be excluded.
14. Router, resolver, wireless-controller, NAT, DHCP-history, and BeaconDB server logs are absent. Their retention and correlation are unknown.

Repository: [dnouri/geoclue-ikb.at-2](https://github.com/dnouri/geoclue-ikb.at-2). Companion files: [case study](docs/case-study.md), [protocol](docs/protocol.md), [provenance](docs/provenance.md), [security context](docs/security-context.md), [hardening](docs/hardening.md), [evidence](docs/evidence.md), [legal and disclosure](docs/legal-and-disclosure.md), [check script](scripts/check-geoclue.sh), [collector](scripts/collect-geoclue-evidence.sh), and [tests](tests/run-tests.sh).
