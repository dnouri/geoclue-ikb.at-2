# Package, KDE, and historical-state provenance

The examined desktop location path uses stock Debian, KDE, and Qt components. The captured request itself came from an investigation client. Package ownership and process maps explain the desktop integration without requiring a separate location-client process. They do not explain away the network disclosure. Stock code can still send data that the user did not expect.

## Installation timeline

The retained Debian installer data describes a Debian 12 installation on 2025-07-09 with 282 packages. It contains no GeoClue, KDE daemon, Plasma workspace, or Qt positioning package. GeoClue arrived later.

The APT source file was written with Debian 13 entries on 2025-09-11 at 11:32 +0200. Package metadata then changed in a large desktop batch. The file `/var/lib/dpkg/info/geoclue-2.0.list` has a verified modification and birth timestamp of 2025-09-11 12:11:21.335992643 +0200.

The complete batch contains 2,250 `.list` writes between 11:41:49 and 12:55:20. These are package-registration events, not proof of 2,250 first installations.

| Phase start | Writes in the phase | Boundary used for the count |
| --- | ---: | --- |
| 11:41 | 697 | 11:41:00 up to 11:50:00 |
| 12:01 | 1,445 | 12:01:00 up to 12:13:00 |
| 12:38 | 65 | 12:38:00 up to 12:39:00 |
| 12:43 | 30 | 12:43:00 up to 12:44:00 |
| 12:45 | 3 | 12:45:00 up to 12:46:00 |
| 12:55 | 10 | 12:55:00 up to 12:56:00 |
| Total | 2,250 | 11:41:49 through 12:55:20 |

GeoClue belongs to the 1,445-write phase. The earlier report counted the 1,445 writes between 12:00 and 12:20. That subset remains correct.

Related package-registration times show the desktop stack arriving in the same batch.

| Component | Registration time on 2025-09-11, +0200 |
| --- | --- |
| Qt 6 positioning and its GeoClue2 plugin | 12:04:37 |
| Qt 5 positioning library | 12:06:26 |
| `kded6` | 12:08:17 |
| `geoclue-2.0` | 12:11:21 |
| `plasma-workspace` | 12:43:15 |

The machine added the i386 architecture during the same batch at 12:45:55. Four other metadata files in the recovered listing belong to the next day and are not counted in the 2,250 rows.

See [the sanitized batch summary](../evidence/installation-batch.tsv).

## Why GeoClue was installed

APT marks `geoclue-2.0` as `Auto-Installed: 1`. The installed `libqt5positioning5` package has `Recommends: geoclue-2.0`. No installed package has a hard dependency on it. An automatic recommendation pull is therefore the best-supported explanation.

The runtime KDE client uses Qt 6, while the surviving recommendation belongs to Qt 5. Those are different packages. The Qt 6 plugin does not prove which package requested GeoClue in September. A since-removed package could also have participated in the original transaction.

Readable APT history and dpkg logs begin on 2025-12-03. They contain no later GeoClue installation, upgrade, or removal through 2026-12-27. The exact September command and requester remain unknown. APT terminal logs are root-only and were not searched, so the precise statement is that no readable APT history or dpkg log records the event. Log rotation explains the missing readable history.

The earliest retained APT extended-state backup already marks GeoClue as automatic. Shell history cannot date or identify the transaction. PackageKit and Plasma Discover were installed, but the surviving evidence does not choose between them and an APT command.

## Package integrity

The downloaded Debian package has SHA-256 `5985a3d5e4b31aae1c5c038f7a8004a3de6c66cf6416f527cb0f0c82d4330207`. The saved trixie `InRelease` metadata verifies with the Debian archive keyring. The package index entry covers that package hash.

The installed daemon has SHA-256 `b5144ce1008187a1e18268c59b686ef065cf42eb05b54a64d29d2b90f3c8d4d8`. The demo authorization agent has SHA-256 `902d0fbf614a7c985a9a98918c41bcbe52a30088ff743996a68f5dfced999908`.

All 23 regular files in the package match the saved archive extraction and recorded installed-file hashes. The archive also has 33 directory entries. All 20 md5sum entries and three conffiles match, and `dpkg -V geoclue-2.0` returns no deviation. The three conffiles are the main configuration, the XDG autostart entry, and the AppArmor profile.

The package is signed through Debian's archive metadata. This is not a separate signature on every binary and not a reproducible-build proof. A source rebuild was not performed. Direct `/proc/<pid>/maps`, environment, executable-link, and local polkit-rule inspection remained unavailable without root. Memory-only tampering cannot be excluded from the readable evidence. The strong conclusion is narrower and more useful. No altered package file is needed to explain the observed behavior.

The later user autostart override changes launch behavior. It does not modify packaged bytes. See [the package-integrity summary](../evidence/package-integrity.txt).

## The KDE and Qt request path

Package ownership and process maps establish this topology.

| Component | Path | Package and version | Runtime location |
| --- | --- | --- | --- |
| Night Light location plugin | `/usr/lib/x86_64-linux-gnu/qt6/plugins/kf6/kded/colorcorrectlocationupdater.so` | `plasma-workspace` 4:6.3.6-2 | Loaded inside `kded6` |
| Qt GeoClue2 plugin | `/usr/lib/x86_64-linux-gnu/qt6/plugins/position/libqtposition_geoclue2.so` | `libqt6positioning6-plugins` 6.8.2-3 | Loaded inside `kded6` |
| Qt 6 positioning library | `/usr/lib/x86_64-linux-gnu/libQt6Positioning.so.6.8.2` | `libqt6positioning6` 6.8.2-3 | Loaded inside `kded6` |
| GeoClue daemon | `/usr/libexec/geoclue` | `geoclue-2.0` 2.7.2-2 | Separate system service |
| Demo authorization agent | `/usr/libexec/geoclue-2.0/demos/agent` | `geoclue-2.0` 2.7.2-2 | Separate user process when enabled |

The captured `kded6` process maps include both plugins and `libQt6Positioning`. This explains why no standalone Night Light location client appears in the process table. KDE code calls GeoClue over the system bus. GeoClue then talks to `wpa_supplicant`, other sources, and the configured web endpoint.

The retained journal identifies `kded6` as the requester for 22 service activations and the Night Light settings module for one. Loaded libraries and activation do not record `CreateClient` or `Start`. They do not prove a fix or BeaconDB request at every login.

A lingering `/org/freedesktop/GeoClue2/Client/1` object was present while `InUse=false`. KDE is a plausible owner, but the saved evidence does not prove ownership or its thresholds. A D-Bus object is not a separate process.

## A historical Qt position result

A 41-byte Qt Positioning state file preserves a serialized `QGeoPositionInfo`. Its big-endian layout decodes as follows.

| Offset and size | Value |
| --- | --- |
| 8 bytes | Julian day |
| 4 bytes | Milliseconds since midnight |
| 1 byte | Local-time specifier |
| 8 bytes | Latitude as a big-endian double |
| 8 bytes | Longitude as a big-endian double |
| 8 bytes | Altitude as NaN |
| 4 bytes | Zero position-attribute count |

The stored local timestamp is **2026-06-27 03:42:12**. The retained journal records `Geolocation service in use` at 03:42:03 and `not in use` at 03:42:21. The stored result falls nine seconds after the interval begins and nine seconds before it ends.

Night Light's automatic values match the stored coordinates after rounding to two decimals. The packaged schema defaults are zero, so those automatic values are not stock defaults. The exact KWin assignment path was not traced.

This is strong evidence of a historical position result. It does not prove physical presence at the coordinates, position accuracy, a BeaconDB request, transport, request count, or cache state. The file's December modification time is not the June position time. Qt's client-side state file is separate from GeoClue's RAM-only daemon cache.

The exact historical coordinates are withheld. The public [redacted decode](../evidence/historical-position.txt) retains the layout, timestamp, hash, and evidence limits.

## What the network cannot tell us later

The laptop has no router, resolver, wireless-controller, NAT, DHCP-history, or BeaconDB server logs. Later lease state differs from earlier records and cannot establish event-time identity. A network observer could see DNS, destination, timing, sizes, and normally TLS SNI. The TLS request body remains hidden. Actual network-side logging, retention, and correlation remain unknown.
