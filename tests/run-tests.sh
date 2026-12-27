#!/usr/bin/env bash
# Fixture tests for the GeoClue demo-agent check and evidence scripts.
set -u
LC_ALL=C
export LC_ALL

BASE=$(cd "$(dirname "$0")/.." && pwd)
CHECK="$BASE/scripts/check-geoclue.sh"
COLLECT="$BASE/scripts/collect-geoclue-evidence.sh"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/geoclue-test.XXXXXX")
PASS_COUNT=0
FAIL_COUNT=0

cleanup() {
  rm -rf "$WORK"
}
trap cleanup EXIT

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  printf 'PASS: %s\n' "$1"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  printf 'FAIL: %s\n' "$1"
}

assert_contains() {
  description=$1
  text=$2
  needle=$3
  case "$text" in
    *"$needle"*) pass "$description" ;;
    *) fail "$description (missing expected text)" ;;
  esac
}

assert_not_contains() {
  description=$1
  text=$2
  needle=$3
  case "$text" in
    *"$needle"*) fail "$description (found unexpected text)" ;;
    *) pass "$description" ;;
  esac
}

assert_eq() {
  description=$1
  actual=$2
  expected=$3
  if [ "$actual" = "$expected" ]; then
    pass "$description"
  else
    fail "$description (expected $expected, got $actual)"
  fi
}

snapshot_tree() {
  root=$1
  (
    cd "$root" || exit 1
    find . -type f -exec sha256sum {} + | LC_ALL=C sort
  )
}

make_bin() {
  bin=$1
  mkdir -p "$bin"
  cat > "$bin/id" <<'SH'
#!/usr/bin/env bash
case "${1:-}" in
  -un) printf '%s\n' "${FAKE_USER_NAME:-alice}" ;;
  -u) printf '%s\n' 1000 ;;
  *) /usr/bin/id "$@" ;;
esac
SH
  cat > "$bin/uname" <<'SH'
#!/usr/bin/env bash
case "${1:-}" in
  -n) printf '%s\n' "${FAKE_HOST_NAME:-testhost}" ;;
  *) /usr/bin/uname "$@" ;;
esac
SH
  cat > "$bin/dpkg-query" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'dpkg-query %s\n' "$*" >> "$FAKE_TRACE"; fi
if [ "${FAKE_DPKG_STATUS:-uninstalled}" = "installed" ]; then
  printf 'install ok installed %s\n' "${FAKE_DPKG_VERSION:-9.9.9-test}"
  exit 0
fi
printf 'dpkg-query: no packages found matching geoclue-2.0\n' >&2
exit 1
SH
  cat > "$bin/systemctl" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'systemctl %s\n' "$*" >> "$FAKE_TRACE"; fi
case " $* " in
  *" start "*|*" stop "*|*" restart "*|*" reload "*|*" enable "*|*" disable "*|*" mask "*|*" unmask "*)
    if [ -n "${FAKE_FORBIDDEN_TRACE:-}" ]; then printf 'systemctl %s\n' "$*" >> "$FAKE_FORBIDDEN_TRACE"; fi
    ;;
esac
if [ "${FAKE_SYSTEMD_UNAVAILABLE:-0}" = "1" ]; then
  printf 'Failed to connect to bus: No medium found\n' >&2
  exit 1
fi
case " $* " in
  *" --property=Version "*) printf '999-test\n'; exit 0 ;;
esac
if printf '%s\n' "$@" | grep -qx 'show'; then
  for argument in "$@"; do
    case "$argument" in
      --*|show|--user|--) continue ;;
    esac
    case "$argument" in
      geoclue-demo-agent.service)
        printf 'Id=geoclue-demo-agent.service\n'
        if [ "${FAKE_SYSTEMD_ACTIVE:-0}" = "1" ] && [ "${FAKE_SYSTEMD_WHICH:-app}" = "main" ]; then
          printf 'LoadState=loaded\nActiveState=active\nSubState=running\n'
        else
          printf 'LoadState=not-found\nActiveState=inactive\nSubState=dead\n'
        fi
        ;;
      'app-geoclue\x2ddemo\x2dagent@autostart.service')
        printf 'Id=app-geoclue\\x2ddemo\\x2dagent@autostart.service\n'
        if [ "${FAKE_SYSTEMD_ACTIVE:-0}" = "1" ] && [ "${FAKE_SYSTEMD_WHICH:-app}" = "app" ]; then
          printf 'LoadState=loaded\nActiveState=active\nSubState=running\n'
        else
          printf 'LoadState=not-found\nActiveState=inactive\nSubState=dead\n'
        fi
        ;;
    esac
  done
  exit 0
fi
case " $* " in
  *" list-units "*)
    if [ "${FAKE_SYSTEMD_ACTIVE:-0}" = "1" ] && [ "${FAKE_SYSTEMD_WHICH:-app}" = "app" ]; then
      printf '  app-geoclue\\x2ddemo\\x2dagent@autostart.service loaded active running Geoclue Demo agent\n'
    fi
    exit 0
    ;;
  *" list-unit-files "*)
    if [ "${FAKE_SYSTEMD_UNIT_FILE:-0}" = "1" ]; then
      printf 'geoclue-demo-agent.service enabled enabled\n'
      exit 0
    fi
    exit 1
    ;;
esac
exit 0
SH
  cat > "$bin/journalctl" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_JOURNAL_TRACE:-}" ]; then printf 'journalctl %s\n' "$*" >> "$FAKE_JOURNAL_TRACE"; fi
case " $* " in
  *" --user "*)
    case " $* " in
      *" _EXE=/usr/libexec/geoclue-2.0/demos/agent "*)
        printf 'Geolocation service not in use\n'
        printf "SSID for WiFi AP 'HomeNet' agent for %s on %s path %s/.config near aa:bb:cc:dd:ee:ff\n" "${FAKE_USER_NAME:-alice}" "${FAKE_HOST_NAME:-testhost}" "$HOME"
        ;;
      *) printf 'UNRELATED_MESSAGE\n' ;;
    esac
    ;;
  *" --system "*)
    case " $* " in
      *" -u geoclue.service "*)
        printf 'geoclue service message for %s on %s\n' "${FAKE_USER_NAME:-alice}" "${FAKE_HOST_NAME:-testhost}"
        ;;
      *) printf 'UNRELATED_MESSAGE\n' ;;
    esac
    ;;
  *) printf 'UNRELATED_MESSAGE\n' ;;
esac
SH
  for tool in curl wget busctl dbus-send ping nc iw nmcli pgrep geoclue; do
    cat > "$bin/$tool" <<'SH'
#!/usr/bin/env bash
tool_name=${0##*/}
if [ -n "${FAKE_FORBIDDEN_TRACE:-}" ]; then printf '%s %s\n' "$tool_name" "$*" >> "$FAKE_FORBIDDEN_TRACE"; fi
printf '9999 /usr/libexec/geoclue-2.0/demos/agent\n'
SH
  done
  cat > "$bin/rpm" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'rpm %s\n' "$*" >> "$FAKE_TRACE"; fi
if [ "${FAKE_RPM_STATUS:-uninstalled}" = "installed" ]; then
  printf 'geoclue2-%s\n' "${FAKE_RPM_VERSION:-9.9.9-test}"
  exit 0
fi
printf 'package geoclue2 is not installed\n' >&2
exit 1
SH
  cat > "$bin/pacman" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'pacman %s\n' "$*" >> "$FAKE_TRACE"; fi
if [ "${FAKE_PACMAN_STATUS:-uninstalled}" = "installed" ]; then
  printf 'geoclue %s\n' "${FAKE_PACMAN_VERSION:-9.9.9-test}"
  exit 0
fi
printf 'error: package was not found\n' >&2
exit 1
SH
  chmod +x "$bin"/*
  rm -f "$bin/rpm" "$bin/pacman"
}

add_rpm_shim() {
  bin=$1
  cat > "$bin/rpm" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'rpm %s\n' "$*" >> "$FAKE_TRACE"; fi
if [ "${FAKE_RPM_STATUS:-uninstalled}" = "installed" ]; then
  printf 'geoclue2-%s\n' "${FAKE_RPM_VERSION:-9.9.9-test}"
  exit 0
fi
printf 'package geoclue2 is not installed\n' >&2
exit 1
SH
  chmod +x "$bin/rpm"
}

add_pacman_shim() {
  bin=$1
  cat > "$bin/pacman" <<'SH'
#!/usr/bin/env bash
if [ -n "${FAKE_TRACE:-}" ]; then printf 'pacman %s\n' "$*" >> "$FAKE_TRACE"; fi
if [ "${FAKE_PACMAN_STATUS:-uninstalled}" = "installed" ]; then
  printf 'geoclue %s\n' "${FAKE_PACMAN_VERSION:-9.9.9-test}"
  exit 0
fi
printf 'error: package was not found\n' >&2
exit 1
SH
  chmod +x "$bin/pacman"
}

write_config() {
  root=$1
  mkdir -p "$root/etc/geoclue"
  cat > "$root/etc/geoclue/geoclue.conf" <<'EOF'
[agent]
whitelist=geoclue-demo-agent;gnome-shell
[wifi]
enable=true
url=https://api.beacondb.org/v1/geolocate?key=SUPERSECRETKEY123
submission-url=https://secretuser:secretpass@example.invalid/v2/geosubmit?key=ANOTHERKEY456
submit-data=false
EOF
}

write_system_desktop() {
  root=$1
  hidden=${2:-}
  mkdir -p "$root/etc/xdg/autostart"
  {
    printf '[Desktop Entry]\n'
    printf 'Name=Geoclue Demo agent\n'
    printf 'Exec=/usr/libexec/geoclue-2.0/demos/agent\n'
    printf 'Type=Application\n'
    if [ -n "$hidden" ]; then
      printf 'Hidden=%s\n' "$hidden"
    fi
  } > "$root/etc/xdg/autostart/geoclue-demo-agent.desktop"
}

write_user_desktop() {
  home=$1
  content=$2
  mkdir -p "$home/.config/autostart"
  printf '%s\n' "$content" > "$home/.config/autostart/geoclue-demo-agent.desktop"
}

write_demo_binary() {
  root=$1
  mkdir -p "$root/usr/libexec/geoclue-2.0/demos"
  printf '#!/bin/sh\n' > "$root/usr/libexec/geoclue-2.0/demos/agent"
  chmod +x "$root/usr/libexec/geoclue-2.0/demos/agent"
  mkdir -p "$root/proc"
}

assert_bundle_headers() {
  bundle=$1
  files="check.txt package.txt autostart.txt processes.txt systemd-user.txt geoclue-config.txt logs.txt"
  ok_headers=1
  for file_name in $files; do
    file_path="$bundle/$file_name"
    if [ ! -f "$file_path" ]; then
      ok_headers=0
    elif ! grep -q '^# command: ' "$file_path"; then
      ok_headers=0
    elif ! grep -Eq '^# collected_utc: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$file_path"; then
      ok_headers=0
    elif ! grep -q '^# exit_status: [0-9][0-9]*$' "$file_path"; then
      ok_headers=0
    fi
  done
  if [ "$ok_headers" -eq 1 ]; then
    pass "bundle records UTC timestamp, command, and exit status in every evidence file"
  else
    fail "bundle records UTC timestamp, command, and exit status in every evidence file"
  fi
}

assert_bundle_sanitized() {
  bundle=$1
  home_path=$2
  all_text=$(cat "$bundle"/README.txt "$bundle"/check.txt "$bundle"/package.txt "$bundle"/autostart.txt "$bundle"/processes.txt "$bundle"/systemd-user.txt "$bundle"/geoclue-config.txt "$bundle"/logs.txt "$bundle"/manifest.sha256)
  assert_not_contains "bundle has no fixture user name" "$all_text" "alice"
  assert_not_contains "bundle has no fixture host name" "$all_text" "testhost"
  assert_not_contains "bundle has no fixture home path" "$all_text" "$home_path"
  assert_not_contains "bundle has no /home-style path" "$all_text" "/home/"
  assert_not_contains "bundle has no MAC/BSSID-like token" "$all_text" "aa:bb:cc:dd:ee:ff"
  assert_not_contains "bundle has no config URL key secret" "$all_text" "SUPERSECRETKEY123"
  assert_not_contains "bundle has no drop-in URL key secret" "$all_text" "DROPINSECRET789"
  assert_not_contains "bundle has no submission secret" "$all_text" "ANOTHERKEY456"
  assert_not_contains "bundle has no URL password" "$all_text" "secretpass"
  assert_not_contains "bundle has no unrelated log marker" "$all_text" "UNRELATED_MESSAGE"
  assert_not_contains "bundle has no quoted SSID" "$all_text" "HomeNet"
  assert_contains "bundle contains redacted log user marker" "$all_text" "<user>"
  assert_contains "bundle contains redacted log host marker" "$all_text" "<host>"
  assert_contains "bundle contains redacted MAC marker" "$all_text" "<mac>"
  assert_contains "bundle masks URL query" "$all_text" "?<redacted>"
}

# --- Affected fixture -------------------------------------------------------
t1="$WORK/affected"
root="$t1/root"
home="$t1/home"
bin="$t1/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
write_config "$root"
mkdir -p "$root/etc/geoclue/conf.d"
cat > "$root/etc/geoclue/conf.d/90-local.conf" <<'EOF'
[wifi]
url=https://dropin.example.invalid/v1/geolocate?key=DROPINSECRET789
EOF
write_system_desktop "$root"
write_demo_binary "$root"
mkdir -p "$root/proc/1234" "$root/proc/1235" "$root/proc/1236"
printf '%s\0' '/usr/libexec/geoclue-2.0/demos/agent' > "$root/proc/1234/cmdline"
printf '%s\0' '/usr/libexec/geoclue-2.0/demos/agent-helper' > "$root/proc/1235/cmdline"
printf '%s\0%s\0%s\0' '/bin/bash' '-c' '/usr/libexec/geoclue-2.0/demos/agent' > "$root/proc/1236/cmdline"
trace="$t1/systemctl.trace"
forbid="$t1/forbidden.trace"
jtrace="$t1/journal.trace"
: > "$trace"
: > "$forbid"
: > "$jtrace"
before=$(snapshot_tree "$root")

out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_DPKG_VERSION=9.9.9-test \
  FAKE_SYSTEMD_ACTIVE=1 FAKE_SYSTEMD_WHICH=app \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$CHECK" 2>&1)
rc=$?
after=$(snapshot_tree "$root")

assert_eq "affected check exits 0" "$rc" "0"
assert_contains "affected assessment is AFFECTED" "$out" "Assessment: AFFECTED: demo agent running (PID 1234); autostart enabled (system entry)"
assert_contains "affected detects exact demo path" "$out" "running (PIDs: 1234; exact argv0 /usr/libexec/geoclue-2.0/demos/agent)"
assert_not_contains "affected ignores path prefix lookalike" "$out" "1235"
assert_not_contains "affected ignores interpreter argv0" "$out" "1236"
assert_contains "affected package reports dpkg installed" "$out" "dpkg: geoclue-2.0 installed (9.9.9-test)"
assert_contains "affected system autostart present" "$out" "system: present (/"
assert_contains "affected system autostart enabled" "$out" "effective: enabled (system entry)"
assert_contains "affected systemd active unit" "$out" "app-geoclue\\x2ddemo\\x2dagent@autostart.service: active (loaded/running)"
assert_contains "affected config uses drop-in endpoint" "$out" "wifi url: https://dropin.example.invalid/v1/geolocate?<redacted>"
assert_contains "affected config redacts submission credentials" "$out" "submission url: https://<redacted>@example.invalid/v2/geosubmit?<redacted>"
assert_not_contains "affected config hides main secret" "$out" "SUPERSECRETKEY123"
assert_not_contains "affected config hides drop-in secret" "$out" "DROPINSECRET789"
assert_not_contains "affected config hides submission secret" "$out" "ANOTHERKEY456"
assert_not_contains "affected config hides URL password" "$out" "secretpass"
assert_not_contains "affected check has no user name" "$out" "alice"
assert_not_contains "affected check has no host name" "$out" "testhost"
assert_not_contains "affected check has no fixture home path" "$out" "$home"
assert_contains "affected check omitted logs by default" "$out" "Logs: omitted"
assert_eq "affected fixture unchanged by check" "$before" "$after"
assert_eq "affected check did not invoke forbidden tools" "$(cat "$forbid")" ""
assert_eq "affected check did not call journalctl by default" "$(cat "$jtrace")" ""

out_logs=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=1 FAKE_SYSTEMD_WHICH=app \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$CHECK" --logs 2>&1)
rc_logs=$?
assert_eq "affected check --logs exits 0" "$rc_logs" "0"
assert_contains "check --logs shows exact demo journal line" "$out_logs" "Geolocation service not in use"
assert_contains "check --logs redacts user" "$out_logs" "SSID for WiFi AP '<redacted>' agent for <user> on <host> path ~/.config near <mac>"
assert_not_contains "check --logs redacts quoted SSID" "$out_logs" "HomeNet"
assert_not_contains "check --logs has no unrelated journal message" "$out_logs" "UNRELATED_MESSAGE"
assert_not_contains "check --logs leaks no user name" "$out_logs" "alice"
assert_not_contains "check --logs leaks no host name" "$out_logs" "testhost"
assert_not_contains "check --logs leaks no MAC" "$out_logs" "aa:bb:cc:dd:ee:ff"
assert_contains "check --logs passed exact _EXE filter" "$(cat "$jtrace")" "_EXE=/usr/libexec/geoclue-2.0/demos/agent"
assert_contains "check --logs passed geoclue.service unit filter" "$(cat "$jtrace")" "-u geoclue.service"

: > "$forbid"
: > "$jtrace"
: > "$trace"
bundle="$t1/bundle"
out_collect=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_DPKG_VERSION=9.9.9-test \
  FAKE_SYSTEMD_ACTIVE=1 FAKE_SYSTEMD_WHICH=app \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$COLLECT" --logs --output "$bundle" 2>&1)
rc_collect=$?
after_collect=$(snapshot_tree "$root")
assert_eq "affected collector exits 0" "$rc_collect" "0"
assert_eq "affected fixture unchanged by collector" "$before" "$after_collect"
for required in README.txt check.txt package.txt autostart.txt processes.txt systemd-user.txt geoclue-config.txt logs.txt manifest.sha256; do
  if [ -f "$bundle/$required" ]; then
    pass "bundle contains $required"
  else
    fail "bundle contains $required"
  fi
done
if (cd "$bundle" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
  pass "bundle manifest verifies with sha256sum -c"
else
  fail "bundle manifest verifies with sha256sum -c"
fi
assert_bundle_headers "$bundle"
assert_bundle_sanitized "$bundle" "$home"
assert_contains "bundle check records AFFECTED assessment" "$(cat "$bundle/check.txt")" "Assessment: AFFECTED: demo agent running (PID 1234); autostart enabled (system entry)"
assert_contains "bundle autostart shows system Exec" "$(cat "$bundle/autostart.txt")" "Exec=/usr/libexec/geoclue-2.0/demos/agent"
assert_contains "bundle autostart shows absent user entry" "$(cat "$bundle/autostart.txt")" "user: absent"
assert_contains "bundle processes records exact match" "$(cat "$bundle/processes.txt")" "match pid=1234 argv0=/usr/libexec/geoclue-2.0/demos/agent"
assert_not_contains "bundle processes omits lookalike" "$(cat "$bundle/processes.txt")" "1235"
assert_contains "bundle systemd records active unit" "$(cat "$bundle/systemd-user.txt")" "ActiveState=active"
assert_contains "bundle config masks both URLs" "$(cat "$bundle/geoclue-config.txt")" "url=https://dropin.example.invalid/v1/geolocate?<redacted>"
assert_contains "bundle logs include matching demo entry" "$(cat "$bundle/logs.txt")" "Geolocation service not in use"
assert_contains "bundle logs mask quoted SSID" "$(cat "$bundle/logs.txt")" "WiFi AP '<redacted>'"
assert_contains "bundle logs include matching service entry" "$(cat "$bundle/logs.txt")" "geoclue service message"
assert_contains "bundle journal filters exact demo executable" "$(cat "$jtrace")" "_EXE=/usr/libexec/geoclue-2.0/demos/agent"
assert_contains "bundle journal filters geoclue.service" "$(cat "$jtrace")" "-u geoclue.service"
assert_contains "bundle journal request limits priority" "$(cat "$jtrace")" "-p info"
assert_eq "affected collector did not invoke forbidden tools" "$(cat "$forbid")" ""

# --- Unaffected fixture -----------------------------------------------------
t2="$WORK/unaffected"
root="$t2/root"
home="$t2/home"
bin="$t2/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
mkdir -p "$root/proc"
before=$(snapshot_tree "$root")
forbid="$t2/forbidden.trace"
jtrace="$t2/journal.trace"
trace="$t2/systemctl.trace"
: > "$forbid"
: > "$jtrace"
: > "$trace"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_SYSTEMD_ACTIVE=0 \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$CHECK" 2>&1)
rc=$?
after=$(snapshot_tree "$root")
assert_eq "unaffected check exits 0" "$rc" "0"
assert_contains "unaffected assessment is UNAFFECTED" "$out" "Assessment: UNAFFECTED: demo agent not running; no autostart entry"
assert_contains "unaffected reports dpkg not installed" "$out" "dpkg: geoclue-2.0 not installed"
assert_contains "unaffected reports binary absent" "$out" "absent: /usr/libexec/geoclue-2.0/demos/agent"
assert_contains "unaffected reports system autostart absent" "$out" "system: absent"
assert_contains "unaffected reports user autostart absent" "$out" "user: absent"
assert_contains "unaffected reports process not running" "$out" "not running (exact argv0 /usr/libexec/geoclue-2.0/demos/agent)"
assert_contains "unaffected reports config absent" "$out" "unreadable or absent ("
assert_not_contains "unaffected check has no user name" "$out" "alice"
assert_not_contains "unaffected check has no host name" "$out" "testhost"
assert_eq "unaffected fixture unchanged" "$before" "$after"
assert_eq "unaffected check invoked no forbidden tools" "$(cat "$forbid")" ""
assert_eq "unaffected check did not call journalctl" "$(cat "$jtrace")" ""

out_unavail=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_SYSTEMD_UNAVAILABLE=1 \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$CHECK" 2>&1)
assert_eq "unaffected check with unreachable user systemd exits 0" "$?" "0"
assert_contains "check handles unavailable user systemd" "$out_unavail" "unavailable (systemctl --user not reachable or systemctl not installed)"

bundle="$t2/bundle"
out_collect=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_SYSTEMD_ACTIVE=0 \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$COLLECT" --output "$bundle" 2>&1)
rc_collect=$?
assert_eq "unaffected collector exits 0" "$rc_collect" "0"
assert_eq "unaffected fixture unchanged by collector" "$before" "$(snapshot_tree "$root")"
if (cd "$bundle" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
  pass "unaffected bundle manifest verifies"
else
  fail "unaffected bundle manifest verifies"
fi
assert_bundle_headers "$bundle"
assert_contains "unaffected bundle check records UNAFFECTED" "$(cat "$bundle/check.txt")" "Assessment: UNAFFECTED"
assert_contains "unaffected bundle logs note omission" "$(cat "$bundle/logs.txt")" "logs omitted; rerun with --logs"
assert_contains "unaffected bundle config notes absence" "$(cat "$bundle/geoclue-config.txt")" "(no output)"
assert_eq "unaffected collector did not call journalctl" "$(cat "$jtrace")" ""

# --- Hidden override fixture ------------------------------------------------
t3="$WORK/hidden"
root="$t3/root"
home="$t3/home"
bin="$t3/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
write_config "$root"
write_system_desktop "$root"
write_user_desktop "$home" "[Desktop Entry]
Type=Application
Name=Geoclue Demo Agent
Hidden=true"
write_demo_binary "$root"
before=$(snapshot_tree "$root")
forbid="$t3/forbidden.trace"
jtrace="$t3/journal.trace"
trace="$t3/systemctl.trace"
: > "$forbid"
: > "$jtrace"
: > "$trace"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=0 \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$CHECK" 2>&1)
rc=$?
assert_eq "hidden override check exits 0" "$rc" "0"
assert_contains "hidden override assessment" "$out" "Assessment: HIDDEN OVERRIDE: demo agent not running; suppressed by Hidden=true user override"
assert_contains "hidden override reports user Hidden=true" "$out" "user: present (~/.config/autostart/geoclue-demo-agent.desktop; Exec=; Hidden=true)"
assert_contains "hidden override disables effective autostart" "$out" "effective: disabled (suppressed by Hidden=true user override)"
assert_contains "hidden override process not running" "$out" "not running (exact argv0 /usr/libexec/geoclue-2.0/demos/agent)"
assert_not_contains "hidden override is not labelled AFFECTED assessment" "$out" "Assessment: AFFECTED"
assert_eq "hidden fixture unchanged by check" "$before" "$(snapshot_tree "$root")"
assert_eq "hidden check invoked no forbidden tools" "$(cat "$forbid")" ""

bundle="$t3/bundle"
out_collect=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=0 \
  FAKE_TRACE="$trace" FAKE_FORBIDDEN_TRACE="$forbid" FAKE_JOURNAL_TRACE="$jtrace" \
  bash "$COLLECT" --output "$bundle" 2>&1)
assert_eq "hidden collector exits 0" "$?" "0"
assert_eq "hidden fixture unchanged by collector" "$before" "$(snapshot_tree "$root")"
if (cd "$bundle" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
  pass "hidden bundle manifest verifies"
else
  fail "hidden bundle manifest verifies"
fi
assert_bundle_headers "$bundle"
assert_bundle_sanitized "$bundle" "$home"
assert_contains "hidden bundle check records HIDDEN OVERRIDE" "$(cat "$bundle/check.txt")" "Assessment: HIDDEN OVERRIDE"
assert_contains "hidden bundle autostart records Hidden=true" "$(cat "$bundle/autostart.txt")" "Hidden=true"
if grep -q "^match pid=" "$bundle/processes.txt"; then fail "hidden bundle processes has no match"; else pass "hidden bundle processes has no match"; fi

# --- Hidden override with running process ----------------------------------
t4="$WORK/hidden-running"
root="$t4/root"
home="$t4/home"
bin="$t4/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
write_config "$root"
write_system_desktop "$root"
write_user_desktop "$home" "[Desktop Entry]
Type=Application
Hidden=true"
write_demo_binary "$root"
mkdir -p "$root/proc/4321"
printf '%s\0' '/usr/libexec/geoclue-2.0/demos/agent' > "$root/proc/4321/cmdline"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=0 \
  bash "$CHECK" 2>&1)
assert_contains "running process beats hidden override" "$out" "Assessment: AFFECTED: demo agent running (PID 4321); autostart suppressed by Hidden=true user override"

# --- Hidden=false user entry does not suppress system entry ----------------
t5="$WORK/hidden-false"
root="$t5/root"
home="$t5/home"
bin="$t5/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
write_system_desktop "$root"
write_user_desktop "$home" "[Desktop Entry]
Type=Application
Hidden=false"
write_demo_binary "$root"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=0 \
  bash "$CHECK" 2>&1)
assert_contains "Hidden=false user entry leaves system autostart active" "$out" "Assessment: AFFECTED: demo agent not running; autostart enabled (system entry)"

# --- System Hidden=true entry ----------------------------------------------
t6="$WORK/system-hidden"
root="$t6/root"
home="$t6/home"
bin="$t6/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
write_system_desktop "$root" "true"
write_demo_binary "$root"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=installed FAKE_SYSTEMD_ACTIVE=0 \
  bash "$CHECK" 2>&1)
assert_contains "system Hidden=true is a hidden override" "$out" "Assessment: HIDDEN OVERRIDE: demo agent not running; suppressed by Hidden=true system entry"

# --- rpm and pacman package checks -----------------------------------------
t7="$WORK/pkg-rpm"
root="$t7/root"
home="$t7/home"
bin="$t7/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
add_rpm_shim "$bin"
mkdir -p "$root/proc"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_RPM_STATUS=installed FAKE_RPM_VERSION=9.9.9-rpmtest \
  FAKE_SYSTEMD_ACTIVE=0 \
  bash "$CHECK" 2>&1)
assert_contains "check detects rpm package" "$out" "rpm: geoclue2 installed (geoclue2-9.9.9-rpmtest)"
assert_contains "check reports dpkg absent alongside rpm" "$out" "dpkg: geoclue-2.0 not installed"

bundle="$t7/bundle"
out_collect=$(HOME="$t7/home" PATH="$t7/bin:$PATH" GEOCLUE_ROOT="$t7/root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_RPM_STATUS=installed FAKE_RPM_VERSION=9.9.9-rpmtest \
  FAKE_SYSTEMD_ACTIVE=0 \
  bash "$COLLECT" --output "$bundle" 2>&1)
assert_eq "rpm-fixture collector exits 0" "$?" "0"
assert_contains "collector records rpm command" "$(cat "$bundle/package.txt")" "rpm -q --qf"
assert_contains "collector captures rpm installed output" "$(cat "$bundle/package.txt")" "geoclue2-9.9.9-rpmtest"
if (cd "$bundle" && sha256sum -c manifest.sha256 >/dev/null 2>&1); then
  pass "rpm-fixture bundle manifest verifies"
else
  fail "rpm-fixture bundle manifest verifies"
fi

t8="$WORK/pkg-pacman"
root="$t8/root"
home="$t8/home"
bin="$t8/bin"
mkdir -p "$root" "$home"
make_bin "$bin"
add_pacman_shim "$bin"
mkdir -p "$root/proc"
out=$(HOME="$home" PATH="$bin:$PATH" GEOCLUE_ROOT="$root" \
  FAKE_USER_NAME=alice FAKE_HOST_NAME=testhost \
  FAKE_DPKG_STATUS=uninstalled FAKE_PACMAN_STATUS=installed FAKE_PACMAN_VERSION=9.9.9-pactest \
  FAKE_SYSTEMD_ACTIVE=0 \
  bash "$CHECK" 2>&1)
assert_contains "check detects pacman package" "$out" "pacman: geoclue installed (geoclue 9.9.9-pactest)"

# --- Degenerate fixture: no package manager, no systemctl, no config -------
t9="$WORK/minimal"
root="$t9/root"
home="$t9/home"
bin="$t9/bin"
mkdir -p "$root/proc" "$home" "$bin"
cat > "$bin/id" <<'SH'
#!/usr/bin/env bash
case "${1:-}" in -un) printf 'alice\n' ;; -u) printf '1000\n' ;; *) /usr/bin/id "$@" ;; esac
SH
cat > "$bin/uname" <<'SH'
#!/usr/bin/env bash
case "${1:-}" in -n) printf 'testhost\n' ;; *) /usr/bin/uname "$@" ;; esac
SH
chmod +x "$bin/id" "$bin/uname"
out=$(HOME="$home" PATH="$bin:/bin:/usr/bin" GEOCLUE_ROOT="$root" bash "$CHECK" --help 2>&1)
assert_contains "help exits cleanly" "$out" "Usage: check-geoclue.sh"
out=$(HOME="$home" PATH="$bin:/bin" GEOCLUE_ROOT="$root" bash "$CHECK" --bad-option 2>&1)
assert_eq "unknown option exits 2" "$?" "2"
assert_contains "unknown option explains error" "$out" "unknown argument"

printf '\nTESTS: %s passed, %s failed\n' "$PASS_COUNT" "$FAIL_COUNT"
if [ "$FAIL_COUNT" -ne 0 ]; then
  exit 1
fi
