# Control GeoClue lookups

A location service should follow an explicit choice by the person using the computer. The controls below separate authorization, wireless scanning, web lookup, fixed location, desktop requests, and the daemon. Turning off one does not turn off the others.

Commands in this guide change the system. Review them before running them. Back up any file you change. These procedures were not run on the examined system.

## Choose the control by its effect

| Measure | What it changes | What it does not change |
| --- | --- | --- |
| Hide or stop the demo agent | Removes the packaged authorization prompt and can leave clients waiting for an agent | Does not stop GeoClue, wireless scans, or BeaconDB lookups. It is not a patch for issue #218 |
| Set `[wifi] enable=false` while `[static-source] enable=true` | Prevents the WiFi/Web source from running. A valid static file can supply a chosen fixed location | Other enabled sources and clients remain. The fixed location is your declared value, not a measurement |
| Disable both WiFi and the static source | Creates a CITY-accuracy GeoIP-only web source in GeoClue 2.7.2 | Does not reliably stop BeaconDB. An empty JSON query can still leave the machine |
| Turn off KDE Night Light automatic location | Removes the documented KDE integration seen activating GeoClue | The captured request came from an investigation client. Other local applications can still call GeoClue |
| Override `[wifi] url=` | Changes the remote endpoint | Still scans and sends a query to the chosen endpoint |
| Set `[wifi] url=` to an empty value | Makes the URL unreachable in the 2.7.2 source, so the WiFi source reports no available accuracy | Is version-specific and is not the preferred control. Test source behavior and the GeoIP-only path before relying on it |
| Block `api.beacondb.net` with DNS, a router, or a firewall | Prevents or disrupts the remote request to that name or address | GeoClue can still scan and try. Addresses can change. Other clients of the same name or address can also be cut off |
| Mask or remove GeoClue | Stops the GeoClue path | Clients lose GeoClue. Other location services in browsers and applications remain |

The static-source trap deserves emphasis. In GeoClue 2.7.2, `gclue-locator.c` creates a CITY-accuracy web source for GeoIP when WiFi is disabled and no static source is available. Disabling more sources can therefore preserve a remote query rather than eliminate it.

Sources:

- [GeoClue 2.7.2 locator](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-locator.c)
- [GeoClue configuration loader](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-config.c)
- [GeoClue web source](https://gitlab.freedesktop.org/geoclue/geoclue/-/blob/2.7.2/src/gclue-web-source.c)

## Stop the WiFi/Web source

Create a drop-in that disables WiFi and keeps the static source available. This example also disables the other remote or radio sources. It leaves the static source enabled to avoid the GeoIP-only path.

```sh
set -e
if [ ! -d /etc/geoclue/conf.d ]; then
  sudo install -d /etc/geoclue/conf.d
fi
sudo tee /etc/geoclue/conf.d/99-no-wireless-web.conf >/dev/null <<'EOF'
[wifi]
enable=false
submit-data=false

[3g]
enable=false

[cdma]
enable=false

[modem-gps]
enable=false

[network-nmea]
enable=false

[static-source]
enable=true
EOF
sudo systemctl restart geoclue.service
```

With no readable `/etc/geolocation`, the static source supplies no fixed position. The intended result is no WiFi/Web lookup. Other applications can still use their own location services.

Check the resulting configuration without sending a request:

```sh
bash scripts/check-geoclue.sh
systemctl show geoclue.service -p ActiveState -p SubState
grep -RInE '^\[|^[[:space:]]*(enable|url|submit-data)=' \
  /etc/geoclue/geoclue.conf /etc/geoclue/conf.d/*.conf
```

The checker should report `lookup path: static source selected over GeoIP-only WiFi; other sources not assessed`. It reads configuration and the compiled endpoint. It does not ask GeoClue for a location. Its output does not prove that the daemon restarted or that no traffic occurred.

To reverse the change:

```sh
sudo rm /etc/geoclue/conf.d/99-no-wireless-web.conf
sudo systemctl restart geoclue.service
```

Removing a file is destructive. Back it up first if you want to preserve the exact override.

## Supply a fixed location instead

If applications need a location, create `/etc/geolocation` with four lines. Use your chosen latitude, longitude, altitude in metres, and accuracy in metres. The angle values below are placeholders, not instructions to claim a particular place.

```sh
set -e
if [ -e /etc/geolocation ]; then
  sudo test ! -e /etc/geolocation.before-geoclue
  sudo install -m 600 /dev/null /etc/geolocation.before-geoclue
  sudo cp /etc/geolocation /etc/geolocation.before-geoclue
fi
sudo install -m 600 -o geoclue -g geoclue /dev/null /etc/geolocation
printf '%s\n' '<latitude>' '<longitude>' '0' '1000' | sudo tee /etc/geolocation >/dev/null
sudo systemctl restart geoclue.service
```

The `set -e` line stops the sequence if the backup, private-file creation, or coordinate write fails. The restart runs only after those steps succeed. The backup test refuses to reuse an older backup name. The new backup is private before the current contents are copied. Restore `/etc/geolocation.before-geoclue` when reversing this run.

The install command creates the file with its final private permissions before any coordinates are written.

Keep `[static-source] enable=true` and `[wifi] enable=false`. A static value avoids the wireless query while giving applications a predictable answer. It also misleads applications about where you are. That is the purpose of a fixed location, so choose it knowingly.

To return to measured sources, restore the previous static file if a backup exists, then restore your prior source configuration. If no static file existed, remove the new file. Do not delete a pre-existing location file as part of reversal.

## Understand the empty-URL mechanism

In the 2.7.2 source, an explicitly empty effective `url` first makes the configuration loader disable WiFi and 3G. The web source also fails to parse the empty URL and marks it unreachable. The WiFi source reports accuracy `NONE`, so the locator does not start it for a client request.

This is not the preferred switch. It depends on source behavior and leaves a configuration that another component can override. The locator's GeoIP-only fallback also needs consideration when WiFi and static sources are both unavailable. Use the explicit source configuration above instead. Do not assume that an empty URL means no network traffic without testing the exact build.

## Hide only the demo authorization agent

Create `~/.config/autostart/geoclue-demo-agent.desktop` with:

```ini
[Desktop Entry]
Type=Application
Name=GeoClue Demo Agent
Exec=/usr/libexec/geoclue-2.0/demos/agent
Hidden=true
```

Find and stop the active user unit:

```sh
systemctl --user list-units --all '*geoclue*'
systemctl --user stop 'app-geoclue\x2ddemo\x2dagent@autostart.service'
```

If your desktop uses `geoclue-demo-agent.service`, stop that unit instead. A later active probe found that GeoClue 2.7.2 can leave `CreateClient` waiting when no user authorization agent is registered. Starting the agent again allowed that probe to continue. The next graphical login after the override was not observed.

To reverse the override, remove the user file and start the appropriate user unit or log in again. This change never stopped `geoclue.service`.

## Mask GeoClue

Masking prevents D-Bus activation and normal service start:

```sh
sudo systemctl mask --now geoclue.service
```

Clients that require GeoClue will fail or wait, depending on their implementation. This does not disable browser location services or another daemon.

To reverse it:

```sh
sudo systemctl unmask geoclue.service
sudo systemctl start geoclue.service
```

A manual start is only for testing. The stock unit is D-Bus activated when needed.

## Remove the package

Preview the transaction before removing anything:

```sh
apt-get -s purge geoclue-2.0
```

Read the package list. Recommendations and desktop integration vary by distribution. Do not use `--auto-remove` without reviewing what else disappears. Package removal does not remove every application's independent location service, and it does not patch another installed GeoClue version.

## Reduce desktop requests

Night Light is the documented KDE integration seen activating GeoClue. The captured request came from an investigation client, not from a measured Night Light `Start` call. Disable automatic location in the desktop's Night Light settings if you do not want that component to request updates. Leave the rest of GeoClue unchanged if other applications need it.

The retained journal proves KDE service activation, not a network query at every login. Disabling Night Light therefore removes a plausible requester, not a proven schedule of BeaconDB traffic.

## Block the endpoint

A DNS, router, hosts-file, or firewall rule can block `api.beacondb.net`. The correct rule depends on the local resolver and firewall. This guide does not give a universal command because a bad rule can disrupt unrelated name resolution or network policy.

Blocking has narrow semantics. GeoClue can still perform a wireless scan and attempt the query. A later address change can bypass a fixed-IP rule. A block does not remove the data from `wpa_supplicant`, and it does not control another application's endpoint.

## Verify the control you chose

Use the read-only checker and inspect the service:

```sh
bash scripts/check-geoclue.sh
systemctl show geoclue.service \
  -p LoadState -p ActiveState -p SubState -p UnitFileState
```

The checker reports the compiled BeaconDB string, the effective WiFi and static-source values, and the inferred source path. It does not inspect traffic or prove that no historical request occurred. A successful control change does not erase earlier disclosures.

For the separate local D-Bus disclosure in issue #218, use a distribution package containing the upstream 2.8.1 fix or a documented backport. Hiding the agent and blocking BeaconDB do not patch that bug. See [the security context](security-context.md).
