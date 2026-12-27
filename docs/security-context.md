# Security context for GeoClue issue #218

The BeaconDB lookup and upstream issue #218 are different events. The lookup sends a wireless-derived query to a remote service. Issue #218 can disclose a client's location to other local processes on the system bus. Confusing them would produce the wrong fix.

No bug report, CVE request, disclosure message, or support ticket was submitted for this report.

## The local disclosure

GeoClue issue #218, "Leaks Location data on below threshold updates", describes a local information disclosure. A client must already have a location. When a later location falls below the client's nonzero time or distance threshold, affected code still changes the exported `Location` object. That mutation can emit a destinationless `PropertiesChanged` signal on the system bus. A local peer whose bus policy permits delivery can receive the changed location properties without being the authorized client.

The normal `LocationUpdated` signal is addressed to the client. The problem is the separate property-change broadcast. It does not send the location to BeaconDB, and it does not require a malicious server.

Upstream published the issue on 2025-12-11 and closed it on 2026-03-06. Merge request !216 contains commit `e2d5ae9ae5cd18d406cdf513e6a65fc09366ef23`, "service-client: Do not change Location prop on below threshold updates". The fix skips the exported-object mutation for below-threshold updates. Upstream released the fix in 2.8.1 on 2026-04-09.

Primary sources:

- [Issue #218](https://gitlab.freedesktop.org/geoclue/geoclue/-/work_items/218)
- [Merge request !216](https://gitlab.freedesktop.org/geoclue/geoclue/-/merge_requests/216)
- [Fix commit e2d5ae9a](https://gitlab.freedesktop.org/geoclue/geoclue/-/commit/e2d5ae9ae5cd18d406cdf513e6a65fc09366ef23)
- [GeoClue 2.8.1 release tag](https://gitlab.freedesktop.org/geoclue/geoclue/-/tags/2.8.1)

## The examined Debian build has the old code

The examined system runs Debian 13 trixie `geoclue-2.0` 2.7.2-2. Its three Debian patches add the SSID request field and adjust the HTTP User-Agent. None changes `gclue-service-client.c`. The patched Debian file matches upstream 2.7.2 byte for byte.

The old branch updates `priv->location` and returns when the new location is below threshold. The 2.8.1 branch instead logs that the location is below threshold and returns without updating the exported location. Direct comparison of the saved sources confirms that distinction.

Fifteen sampled upstream 2.x tags from 2.0.0 through 2.8.0 contain the old mutation. Saved 2.8.1 and 2.8.2 sources contain the fix. Not every intermediate tag was checked. The old 0.x and 1.x series was not established. A distributor can also backport the fix without changing the upstream base version. Assess a package by its complete distribution revision and patch record, not by the upstream number alone.

Sources:

- [Vulnerable branch in 2.7.2](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-service-client.c#L208)
- [Fixed branch in 2.8.1](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.8.1/src/gclue-service-client.c#L212)
- [Debian 2.7.2-2 source](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/)
- [Debian patch series](https://sources.debian.org/src/geoclue-2.0/2.7.2-2/debian/patches/series/)
- [Debian security tracker for geoclue-2.0](https://security-tracker.debian.org/tracker/source-package/geoclue-2.0)

## The observed request did not exercise issue #218

The investigation client set `DistanceThreshold=0` and `TimeThreshold=0`. It received one initial `LocationUpdated`, read the location, then called `Stop` and `DeleteClient`. A below-threshold update requires an applicable nonzero threshold. This request therefore did not exercise issue #218.

Two later `PropertiesChanged` messages in the trace came from the Wi-Fi supplicant interface. They were not GeoClue location-property broadcasts. Their cause remains unknown, but they do not show a location leak.

The evidence does not establish which thresholds the ordinary KDE client used. It does not show that any below-threshold update occurred. It identifies no unauthorized recipient. Package exposure is not proof of exploitation.

## CVE status at the research date

Saved checks on 2026-12-27 found no published CVE for GeoClue issue #218.

- The complete Debian Security Tracker JSON had no `geoclue-2.0` key. The source-package page showed no CVE or DSA rows.
- NVD keyword searches for `geoclue` and `geoclue2` returned zero results.
- The public CVE.org search page reported no results for `geoclue`.
- An authenticated CVE API endpoint returned an authorization error. That error is not a search result and was not counted as evidence.

These are dated observations, not a claim that no identifier can ever exist. They do not exclude an unpublished reservation or a later assignment. No CVSS score is needed to understand the case, and this report does not invent one.

## How to assess another computer

Read the complete package revision:

```sh
dpkg-query -W geoclue-2.0
```

Compare that revision with the distributor's source and patch record. A fixed upstream release, a distribution backport of commit `e2d5ae9a`, or an equivalent patch addresses the local disclosure. Use a supported distribution package channel. Do not mix distribution releases merely to chase a version number.

`scripts/check-geoclue.sh` prints the installed package version. Its `AFFECTED`, `HIDDEN OVERRIDE`, `UNAFFECTED`, and `UNKNOWN` labels describe the demo-agent autostart condition, not issue #218. Hiding the demo agent does not patch the daemon. Fixing issue #218 does not disable ordinary BeaconDB lookups.

Do not start a location client, subscribe to other clients' coordinates, or replay a location request to perform this check. Package and source inspection is enough to assess build exposure. Even a recorded below-threshold diagnostic would show branch execution, not receipt by another process.

## Control the two exposures separately

Use a GeoClue build containing the local-disclosure fix when the distribution provides one. Handle ordinary WiFi lookup control separately in [the hardening guide](hardening.md). The observed HTTPS request is not evidence that issue #218 was exploited, and fixing issue #218 does not stop that request path.
