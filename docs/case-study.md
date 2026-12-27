# GeoClue timeline on the examined Debian system

**Scope.** This report reconstructs the lifecycle of `geoclue-2.0`, its system D-Bus service, and the bundled GeoClue Demo agent from package metadata, apt/dpkg logs, systemd/D-Bus files, journal records, and investigation captures. The 2026-12-26 syscall trace contains one active request. A second active request on 2026-12-27 is labeled separately. No request was sent during this cross-check integration. All timestamps are host local time. December timestamps are CET (UTC+1), summer timestamps are CEST (UTC+2). Raw evidence files are not reproduced. Wireless identifiers, local addresses, secret values, and historical coordinates are omitted. Evidence paths below name private case artifacts. Public hashes and sanitized derivatives are in `../evidence/`.

## Verdict

- **Installation.** The package is installed as `geoclue-2.0` version `2.7.2-2`; the demo agent is not a separate package but a file shipped by `geoclue-2.0`. The only surviving timestamp for its package registration is **2025-09-11 12:11:21 +0200**, the mtime of `/var/lib/dpkg/info/geoclue-2.0.list`, in a large Debian 13 desktop batch containing 2,250 package-list writes. The earlier 1,445-write subset is correct. No readable apt/dpkg transaction log records that date. **The date is verified as the last package registration event; calling it the initial install is a strong inference.**
- **Installation reason.** The package is marked `Auto-Installed: 1`; no installed package hard-depends on it, while installed `libqt5positioning5` **Recommends** `geoclue-2.0`. The evidence supports an automatic recommendation pull, most plausibly from the Qt positioning package or the desktop set. The exact requesting transaction is unprovable because readable logs were rotated out.
- **Upgrades.** No upgrade is recorded. The installed version is unchanged, the package-list mtime is still September 2025, and all surviving apt/dpkg logs (from 2025-12-03 onward) contain no GeoClue rows. **No upgrade since 2025-09-11 is inferred; pre-September-2025 history is a gap.**
- **Enablement and start.** There is no `systemctl enable` symlink: `geoclue.service` is a **static, D-Bus-activated** system service, and the demo agent is launched by the package-owned **XDG autostart** entry at graphical login. Surviving journal evidence shows 23 service starts and 23 demo-agent starts between 2026-05-15 and 2026-12-26; 22 service activations were requested by `kded6` and one by the night-light KCM in `systemsettings`.
- **Traffic.** Under an audit-created GeoClue client request at **2026-12-26 19:03:39 +0100**, the GeoClue service performed a passive Wi-Fi scan and then contacted `api.beacondb.net:443`, sending an encrypted **11,316-byte TLS application record**. The complete client side of the TLS session totals 12,783 bytes on the wire. This proves an on-demand lookup query left the machine; it does **not** prove the plaintext payload contents. The request was triggered by the audit client using the demo agent's `DesktopId`, not by the running demo-agent process itself.
- **Hiding and stopping.** On **2026-12-27 09:17:56 +0100**, the audit created a user autostart override with `Hidden=true` and stopped the demo-agent user unit. The demo agent remained stopped at final verification and live inspection. The **system `geoclue.service` was not stopped** and remains active; the package remains installed and unmodified.

## Timeline

| When (host local) | Event | Status |
| --- | --- | --- |
| 2024-12-22 10:11:37 +0100 | Package payload mtimes: service binary, config, unit, D-Bus service file (archive/build times, not install time). Autostart desktop file mtime 2024-12-24 18:06:58 +0100. | VERIFIED |
| 2025-09-11 12:11:21.336 +0200 | `/var/lib/dpkg/info/geoclue-2.0.list` written; 1,445 `.list` files written in the 12:00 to 12:20 window. Best evidence of installation/registration. | VERIFIED timestamp; INFERRED initial install |
| 2025-12-03 23:37:37 +0100 | Oldest surviving apt/dpkg rotation begins; no GeoClue entry through 2026-12-27. | VERIFIED |
| 2026-03-31 18:10:16 +0200 | First retained line in the full-journal capture (not GeoClue). Boot listing at 14:33 began with boot `-23` at 2026-04-02 09:47:01 CEST. | VERIFIED |
| 2026-05-15 16:10:11 +0200 | Earliest GeoClue journal event: demo agent stopping/stopped at end of a long boot. Its prior start is outside retained logs. | VERIFIED event; GAP prior start |
| 2026-05-15 18:42:44 +0200 | First observed demo-agent start; repeated at subsequent graphical logins. | VERIFIED |
| 2026-06-05 01:06:55 +0200 | First observed `geoclue.service` start, activated over system D-Bus by `systemsettings` night-light KCM. Demo agent logs "in use" 01:07:00 to 01:07:12; service exits 01:08:12 after 60 s unused. | VERIFIED |
| 2026-06-11 09:48:40 +0200 | First observed `kded6` activation; this becomes the dominant login-time activator. | VERIFIED |
| 2026-06-27 03:42:03 to 03:42:21 +0200 | Demo agent logs another "Geolocation service in use" / "not in use" interval. A 41-byte Qt state file stores a position result timestamped 03:42:12 inside this interval. No historical network capture exists for it. | VERIFIED log and stored result. GAP traffic, accuracy, and physical presence |
| 2026-12-26 14:21:32 +0100 | Desktop session starts; `kded6` activates `geoclue.service`; demo agent starts. Audit at 14:32 to 14:35 sees both processes, no GeoClue TCP connections in a 45 s sample, demo-agent fds only local sockets, no user GeoClue config directories. | VERIFIED |
| 2026-12-26 14:58:19 +0100 | Demo agent and `geoclue.service` stop (session teardown before later reboot). | VERIFIED |
| 2026-12-26 18:14:47 to 48 +0100 | New boot: `kded6` activates `geoclue.service` (PID 4036); demo agent starts (PID 4172). Both remain running into the trap. | VERIFIED |
| 2026-12-26 19:03:39 +0100 | Audit creates fresh GeoClue client with `DesktopId=geoclue-demo-agent`, calls `Start()`. The running demo agent is not the client and is left running. | VERIFIED |
| 2026-12-26 19:03:39 to 45 +0100 | GeoClue requests a passive Wi-Fi scan via `wpa_supplicant`; resolves `api.beacondb.net` (A + AAAA), connects to TCP 443, completes TLS, sends 11,316-byte encrypted record at 19:03:45.099. Location update returns at 19:03:45 with a 25,000 m IP-fallback result labelled as derived from Wi-Fi data. Client calls `Stop`/`DeleteClient`. No TCP connections before or after. | VERIFIED observation; payload INFERRED |
| 2026-12-27 09:17:56 +0100 | Hardening creates `~/.config/autostart/geoclue-demo-agent.desktop` with `Hidden=true` and stops the demo-agent user unit. User journal records Stopping/Stopped at 09:17:56. | VERIFIED |
| 2026-12-27 10:00:47 +0100 | Final hardening evidence: demo-agent process count 0, override present; verification checks pass. | VERIFIED |
| 2026-12-27 12:16 +0100 | Live read-only check: `geoclue.service` still active (PID 4036, up since 2026-12-26 18:14:47), demo agent absent, package `2.7.2-2` installed, `dpkg -V` clean, override file present (mtime 09:17:56, mode 664). | VERIFIED |
| 2026-12-27, after the override | A second active probe stalls in `CreateClient` until a demo agent is temporarily started, then returns the same coarse fallback. The temporary agent is stopped again. | VERIFIED active test. GAP next-login behavior |
| 2026-12-27, later research | Debian archive signature, package hashes, 23 regular files, KDE plugin ownership, and the upstream issue #218 code and fix are checked directly. | VERIFIED package and source facts. GAP historical exploitation |

## Claims and evidence pointers

Evidence paths below are relative to the audit `evidence/` directory unless marked **live** (read-only inspection on 2026-12-27).

| # | Claim | Verdict | Exact evidence pointers |
| --- | --- | --- | --- |
| 1 | `geoclue-2.0` 2.7.2-2 is installed (`install ok installed`); `geoclue-2-demo` is not installed; demo agent binary belongs to `geoclue-2.0`. | VERIFIED | `background/dpkg-install-dates.txt:18-19`; **live** `dpkg-query -W geoclue-2.0`, `dpkg -L geoclue-2.0`, `dpkg-query -W geoclue-2-demo` |
| 2 | Package metadata `geoclue-2.0.list` mtime is 2025-09-11 12:11:21.335992643 +0200. | VERIFIED | `background/dpkg-install-dates.txt:37`; **live** `stat /var/lib/dpkg/info/geoclue-2.0.list` |
| 3 | Installation occurred in a large package-registration batch on 2025-09-11; 1,445 `.list` files share the 12:00 to 12:20 window. | VERIFIED metadata; INFERRED initial install | **live** `stat /var/lib/dpkg/info/geoclue-2.0.list`, `find /var/lib/dpkg/info -maxdepth 1 -name '*.list' -newermt '2025-09-11 12:00:00' ! -newermt '2025-09-11 12:20:00'`; compare `background/dpkg-install-dates.txt:33,37,41` |
| 4 | Earliest surviving apt/dpkg logs start 2025-12-03 and contain no GeoClue transaction; no upgrade is recorded. | VERIFIED log absence; INFERRED no upgrade after 2025-09-11 | **live** `/var/log/apt/history.log*` (oldest `Start-Date` 2025-12-03 23:37:37), `/var/log/dpkg.log*` (oldest 2025-12-03 23:37:37), `zgrep -i geoclue` both; `background/apt-search-all.txt:42-43`; `background/apt-history.txt` (tail window) |
| 5 | Pre-2025-09-11 install history and the exact installing apt transaction are missing. | GAP | Earliest apt/dpkg rotation 2025-12-03; **live** `/var/log/apt/history.log*`, `/var/log/dpkg.log*` |
| 6 | Package file mtimes in December 2024 reflect package archive/build times, not install time; config/unit/autostart files match packaged checksums (no local edit). | VERIFIED | `background/pkg-provenance.txt:27-29`; `background/geoclue-egress.txt:43-44`; **live** `stat` of `/usr/libexec/geoclue`, `/etc/geoclue/geoclue.conf`, `/etc/xdg/autostart/geoclue-demo-agent.desktop`; `dpkg -V geoclue-2.0` (empty, rc 0) |
| 7 | Package is marked automatically installed; the only current installed reverse relation is `libqt5positioning5` **Recommends** `geoclue-2.0`; no installed package hard-depends on it. | VERIFIED | **live** `/var/lib/apt/extended_states:1081-1083` (`Auto-Installed: 1`); `/var/lib/dpkg/status` (libqt5positioning5 block, `Recommends: geoclue-2.0`); `apt-cache show libqt5positioning5`; `apt-cache rdepends --installed geoclue-2.0` |
| 8 | Installation was pulled in automatically via recommendations, most plausibly linked to `libqt5positioning5`/desktop base; exact requester is not provable. | INFERRED | Row 7; missing 2025-09-11 apt logs (row 5) |
| 9 | `geoclue.service` is static/D-Bus activated, not enabled by symlink; its unit and D-Bus activation file are package-owned. | VERIFIED | `malware/systemd_system.txt:92`; `malware/systemd_system.txt:646`; **live** `/usr/lib/systemd/system/geoclue.service`, `/usr/share/dbus-1/system-services/org.freedesktop.GeoClue2.service`, `systemctl is-enabled geoclue.service` = `static` |
| 10 | Demo agent is enabled by package-owned `/etc/xdg/autostart/geoclue-demo-agent.desktop` and runs as generated user unit `app-geoclue\x2ddemo\x2dagent@autostart.service`; no user override existed before hardening. | VERIFIED | `background/autostart.txt:6-10,29`; `malware/autostart_xdg.txt:47-51,179`; `malware/systemd_user.txt:13,297`; `background/journal-greps.txt:85-100` |
| 11 | Earliest retained journal boundary is 2026-03-31; boot listing begins 2026-04-02; earlier logs are rotated out. | VERIFIED | `malware/journal_full.txt:6` (first retained line); `background/journal-boots.txt:11`; **live** `journalctl --user --list-boots` begins 2026-12-16 after vacuum |
| 12 | Earliest GeoClue journal event is 2026-05-15 16:10:11 +0200 (demo-agent stop); earliest observed demo-agent start is 2026-05-15 18:42:44 +0200. | VERIFIED | `malware/journal_full.txt:776375,776405,779602,779639`; `background/journal-service-history.txt:14-18` |
| 13 | Demo-agent start before 2026-03-31/2026-05-15 is not directly logged. | GAP | Row 11; `malware/journal_full.txt:776375` is earliest GeoClue line |
| 14 | Captured journal contains 23 demo-agent start events, 18 stop events, 23 `geoclue.service` start events, and 16 stop events plus one 60 s idle shutdown; pattern is login-time autostart and D-Bus activation, shutdown on session end/boot. | VERIFIED | `malware/journal_full.txt` (lines 776375 to 5060327; activations 1112436 to 5060241; stops 1219906 to 5056809); `background/sudo-journal-services.txt:130-160`; `background/journal-service-history.txt:19` |
| 15 | Of 23 `geoclue.service` activations, 22 were requested by `kded6` and one by `systemsettings` night-light KCM; no other requester appears. | VERIFIED | `malware/journal_full.txt:1112435-1112438` and all `Activating via systemd: service name='org.freedesktop.GeoClue2'` lines; summarized in `background/sudo-journal-history.txt:39-79` |
| 16 | Demo agent logged historical active use only on 2026-06-05 and 2026-06-27; historical query destinations/traffic are unknown. | VERIFIED logs; GAP traffic | `malware/journal_full.txt:1112439-1112449,1781726-1781731` |
| 17 | At 2026-12-26 14:32 to 14:35 both processes ran; no GeoClue TCP connections appeared in the 45 s sample; demo-agent fds were local sockets only. | VERIFIED observation (45 s limit) | `background/findings.md:53,100-101`; `background/geoclue.txt:67-69`; `background/geoclue-egress.txt:8-17`; `background/geoclue-live.txt:6-17` |
| 18 | Config enables `wifi` and other providers, whitelists `geoclue-demo-agent`, sets `submit-data=false`, and has empty `conf.d`; no user GeoClue config/state dirs existed. | VERIFIED | `background/geoclue.txt:6-23,56-74`; `background/geoclue-strings.txt:32,45`; `background/geoclue-egress.txt:39-44` |
| 19 | `geoclue.service` was D-Bus activated at 2026-12-26 18:14:47 +0100 and demo agent started 18:14:48; both active at trap pre-state 19:03:37. | VERIFIED | `background/current-journal-boot.txt:47-51`; `traps-network/geoclue-live.txt:26-36`; `traps-network/findings.md:5` |
| 20 | At 19:03:39 an audit-created client with `DesktopId=geoclue-demo-agent` called `Start`; this was not the running demo-agent process (PID 4172 remained running). | VERIFIED | `traps-network/geoclue-trigger.txt:1-9,13-15`; `traps-network/findings.md:36-39`; `traps-network/geoclue-live.txt:16-25` |
| 21 | Trigger caused a passive Wi-Fi scan, DNS A/AAAA for `api.beacondb.net`, TCP/443 connect, TLS handshake, and an 11,316-byte encrypted TLS application record at 19:03:45.099; the complete client side totals 12,783 bytes across 12 TLS records to one TCP endpoint, with no other remote TCP host and no TCP pre/post. | VERIFIED | `traps-network/geoclue-strace.txt:49,2275,3198,3202,3203-3207,3211,3231-3235,3242,4067-4068`; `traps-network/findings.md:37-41`; `traps-network/geoclue-live.txt:1-50`; `verify/independent-review.md:25` |
| 22 | Location update returned at 19:03:45 (25,000 m accuracy, IP-fallback description based on Wi-Fi data); trigger epoch `1798308225` matches 19:03:45 +0100. | VERIFIED | `traps-network/geoclue-trigger.txt:10-12`; **live** `date -d @1798308225 -Is` |
| 23 | Plaintext payload contained Wi-Fi geolocate data/JSON-like fields; TLS content remains unknown, and the 11,316-byte encrypted record must not be equated with JSON length. | INFERRED payload; GAP exact fields | `traps-network/geoclue-strings.txt:32,45`; `traps-network/geoclue-strace.txt:49,2275,2305,3235`; `traps-network/findings.md:39-41` |
| 24 | One request was captured in the 2026-12-26 syscall trace. A second active request on 2026-12-27 is separate. Continuous/idle egress and cache behavior beyond those windows are unproven. | GAP | `traps-network/findings.md:41,94-99`; `background/findings.md:53` |
| 25 | On 2026-12-27 09:17:56 +0100 a user autostart override with `Hidden=true` was created and the demo-agent user unit stopped; final verification records process count 0 and override present. | VERIFIED | `hardening/before-user.txt:1-11`; `hardening/after-user.txt:19-29`; `hardening/final-state.txt:20-21`; `hardening/applied-summary.txt:19-20`; `verify/final-verify-pre-removal.txt:33-34`; `verify/final-verify-post-removal.txt:33-34`; `verify/independent-review.md:31`; **live** stat/cat of `~/.config/autostart/geoclue-demo-agent.desktop`, user journal 09:17:56 stop lines |
| 26 | The system `geoclue.service` was not stopped or removed; package `geoclue-2.0` remains installed and `dpkg -V` clean; live check at 2026-12-27 12:16 +0100 shows active PID 4036 since 2026-12-26 18:14:47 and no demo-agent process. | VERIFIED | `hardening/final-state.txt:20-21`; **live** `systemctl status geoclue.service`, `pgrep -af '^/usr/libexec/geoclue$'`, `dpkg-query -W geoclue-2.0`, `dpkg -V geoclue-2.0`, `pgrep -f '/usr/libexec/geoclue-2.0/demos/agent'` (no live agent) |
| 27 | Effect of the hidden override at the next graphical login is untested; it is a user-level hide, not a package removal or system-service stop. | GAP for next-login effect; VERIFIED current mechanics | `hardening/final-state.txt:20-21`; **live** override file content `Hidden=true`; no post-change login/reboot evidence |

## Installation and dependency detail

`geoclue-2.0` is Debian 13 trixie package version `2.7.2-2`, installed size 462 KiB, with `libqt5positioning5` carrying `Recommends: geoclue-2.0`. The package's own `Recommends` (`avahi-daemon`, `iio-sensor-proxy`, `modemmanager`, `wpasupplicant`) are all installed, but those are outgoing recommendations, not reasons for GeoClue's presence. The `Auto-Installed: 1` flag proves it was not manually marked in the surviving APT state. The absence of a hard reverse dependency and the Qt 5 positioning recommendation make an automatic recommendation pull the best-supported explanation. The runtime Qt 6 plugin is a different package and does not identify the original requester.

A separate Debian 12 installer ran on 2025-07-09. The September batch contains 2,250 `.list` writes in six phases. GeoClue belongs to the 1,445-write phase that includes the Qt, KDE, networking, and GeoClue stack. These are registration events, not 2,250 proven first installations. Readable apt and dpkg logs from September 2025 were rotated away. Root-only terminal logs were not searched. The actual transaction and whether another since-removed package also requested GeoClue remain a gap.

The demo agent is part of `geoclue-2.0`: `/usr/libexec/geoclue-2.0/demos/agent` is in the package file list, and the separate `geoclue-2-demo` package contains other demonstrations. Its packaged XDG autostart desktop file appears at `/etc/xdg/autostart/geoclue-demo-agent.desktop`; it was present with no user override in the 2026-12-26 14:32 capture.

Package signature, hash, plugin-ownership, and historical-state details are in [the provenance report](provenance.md).

## Runtime and traffic interpretation

The journal pattern shows two separate mechanisms:

1. **System service:** `geoclue.service` is static and D-Bus activated. In the retained journal it starts at desktop sessions, predominantly when `kded6` requests `org.freedesktop.GeoClue2`, once from the night-light settings module. It stops on boot/session teardown, and once shut itself down after 60 seconds unused.
2. **Demo agent:** the package autostart entry launches `/usr/libexec/geoclue-2.0/demos/agent` as a user systemd autostart unit at graphical login. The journal proves starts and stops, and the agent logs service-use transitions, but the journal does not show the demo-agent process itself as the D-Bus activation requester.

The 2026-12-26 trap proves what a location lookup does on demand: after a fresh client request, GeoClue asks `wpa_supplicant` to perform a passive Wi-Fi scan, then resolves `api.beacondb.net` and opens TLS to port 443. The 11,316-byte encrypted record is an observation of encrypted bytes on the wire, not a measurement of JSON length. The binary strings include the BeaconDB endpoint path and `wifiAccessPoints`, making a Wi-Fi geolocate request the reasonable inference, but TLS plaintext, exact fields, and any BSSID/MAC values are unknown. `submit-data=false` disables a separate data-submission mode; it does not prevent the lookup query itself from leaving the machine. No idle egress was observed in the 45-second afternoon sample or before/after the 56-second trap window.

A second active probe on 2026-12-27, after the demo-agent override, first stalled in `CreateClient`. GeoClue 2.7.2 waited for an authorization agent for the user. Starting the demo agent temporarily allowed the request to proceed and returned the same coarse `ipf` fallback. The temporary agent was stopped again. This active test explains one effect of hiding the agent. It does not show what will happen at the next graphical login, and it is not part of the 2026-12-26 syscall trace.

## Time and log-retention caveats

- Host timezone is CET/CEST (UTC+1 in December, UTC+2 in summer); the system clock was NTP-synchronized and active at final inspection. Journal entries and evidence headers carry explicit offsets. The trigger's epoch value `1798308225` equals 2026-12-26 19:03:45 +0100, consistent with its local log line.
- The full-journal capture starts with retained entries dated 2026-03-31; the earlier `--list-boots` snapshot began at 2026-04-02. Earlier boots were already rotated out. During hardening, journal vacuuming reduced live history further: the still-present live user journal begins at 2026-12-16, so the preserved full-journal evidence file is essential for the May to December history.
- apt/dpkg log retention begins 2025-12-03, after the 2025-09-11 package registration. Therefore the install date rests on dpkg metadata mtime, not on a transaction log.
- Package-file mtimes from December 2024 are archive/build timestamps preserved by dpkg; they are not installation dates.

## Evidence integrity hashes

SHA-256 of small evidence inputs used in this report (paths relative to `evidence/`; only hashes are listed, raw contents not copied):

| Input | Bytes | SHA-256 |
| --- | ---: | --- |
| `background/geoclue.txt` | 1861 | `ca4527f549bebf626f0799d84f14e90e74ee669d4e2f55b99f49cd205df89ad5` |
| `background/geoclue-egress.txt` | 4062 | `a88b8f77ffeeb44b3f7d2206a4fbe74d9709e21f52914a4a291c11aefe34c191` |
| `background/geoclue-live.txt` | 2910 | `326f61feafd14acdf50e4ed5d259017f9dd90278ae1306935dfe8c5edb9fa060` |
| `background/geoclue-strings.txt` | 3232 | `e17f920e0bbcc7cba55f36f2fa493df984c6cd7efe0158467faddf5c9282ed3d` |
| `traps-network/geoclue-live.txt` | 2690 | `b6f37cf34867298655fe4413a5d370588f31c55815c4beaaeeb54475d0f6521a` |
| `traps-network/geoclue-trigger.txt` | 1276 | `01d60352727239dcbe801a49061ade95e09941b21190e41bf0f71ce6397f377f` |
| `traps-network/geoclue-strace.stderr` | 382 | `eb3858099168ebddb791fd8fd4f0a1de6dd2b94efd50dcbd483a1ed45654c795` |
| `hardening/applied-summary.txt` | 1465 | `096ded08d682c3601c5928ac095e515b62e2b0953355e88df9ae9b318ca07c50` |
| `hardening/final-state.txt` | 1947 | `e25466463ad43eb5a5fe25797e019332c854504e07ef3e8fb80fb6248fc67b12` |

## Remaining gaps

1. No readable APT history or dpkg transaction log records 2025-09-11. Root-only terminal logs were not searched. Initial install date is inferred from the package-list mtime and batch context.
2. Exact installation requester and which recommend/task pulled `geoclue-2.0` cannot be proved.
3. No journal before 2026-03-31; the first demo-agent start and earliest system-service activation are unobserved.
4. No historical network capture; the two 2026 historical "in use" intervals prove client activity, not destination or payload.
5. TLS payload fields are encrypted and unknown; the 11,316-byte record size is not a JSON length.
6. One request was captured in the 2026-12-26 syscall trace. A second active request occurred on 2026-12-27. Idle, cached, and long-term egress behavior remains unmeasured.
7. The next-login effect of the hidden demo-agent override has not been observed.
