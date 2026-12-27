#!/usr/bin/env bash
set -u
LC_ALL=C
export LC_ALL

DEMO_AGENT=/usr/libexec/geoclue-2.0/demos/agent
DESKTOP_NAME=geoclue-demo-agent.desktop
ROOT=${GEOCLUE_ROOT:-}
ROOT=${ROOT%/}
WANT_LOGS=0

usage() {
  cat <<'EOF'
Usage: check-geoclue.sh [--logs]
  --logs   include bounded recent matching journal entries (last 24h, max 20 per source)
  --help   show this help

Read-only: does not request location, start or stop services, edit files,
change configuration, contact a remote host, or scan wireless networks.
Requires no root privileges. Assessment labels: AFFECTED, HIDDEN OVERRIDE, UNAFFECTED, UNKNOWN.
Exit status is 0 when the check completes, regardless of the assessment.
Environment: GEOCLUE_ROOT prefixes system paths for offline fixture checks.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --logs)
      WANT_LOGS=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      printf 'check-geoclue.sh: unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

now_utc() {
  date -u +%Y-%m-%dT%H:%M:%SZ
}

HOME_DIR=${HOME:-}
USER_NAME=$(id -un 2>/dev/null || printf '%s' "${USER:-}")
HOST_NAME=$(uname -n 2>/dev/null || true)
if [ -z "$HOST_NAME" ] && [ -r /proc/sys/kernel/hostname ]; then
  IFS= read -r HOST_NAME < /proc/sys/kernel/hostname || true
fi
HOST_SHORT=${HOST_NAME%%.*}

sanitize() {
  awk -v home="$HOME_DIR" -v user="$USER_NAME" -v host="$HOST_NAME" -v short="$HOST_SHORT" '
    function repl(s, find, rep,    out, pos) {
      if (find == "") return s
      out = ""
      while ((pos = index(s, find)) > 0) {
        out = out substr(s, 1, pos - 1) rep
        s = substr(s, pos + length(find))
      }
      return out s
    }
    function word(s, find, rep,    out, i, n, before, after) {
      if (find == "") return s
      n = length(find)
      out = ""
      while ((i = index(s, find)) > 0) {
        before = ""
        if (i > 1) before = substr(s, i - 1, 1)
        after = substr(s, i + n, 1)
        if ((before == "" || before !~ /[A-Za-z0-9_]/) && (after == "" || after !~ /[A-Za-z0-9_]/)) {
          out = out substr(s, 1, i - 1) rep
          s = substr(s, i + n)
        } else {
          out = out substr(s, 1, i - 1 + n)
          s = substr(s, i + n)
        }
      }
      return out s
    }
    {
      line = $0
      if (home != "" && home != "/") line = repl(line, home, "~")
      gsub(/\/(home|Users)\/[^\/[:space:]]+/, "~", line)
      gsub(/\/root\//, "~/", line)
      if (user != "") line = word(line, user, "<user>")
      if (host != "") line = repl(line, host, "<host>")
      if (short != "" && short != host) line = repl(line, short, "<host>")
      gsub(/[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]:[0-9A-Fa-f][0-9A-Fa-f]/, "<mac>", line)
      print line
    }'
}

sanitize_line() {
  printf '%s\n' "$1" | sanitize
}

sanitize_logs() {
  sanitize | awk '
    function redact_quotes(s,    out, i, j) {
      out = ""
      while ((i = index(s, "\047")) > 0) {
        out = out substr(s, 1, i - 1)
        s = substr(s, i + 1)
        j = index(s, "\047")
        if (j == 0) return out "\047" s
        out = out "\047<redacted>\047"
        s = substr(s, j + 1)
      }
      return out s
    }
    { print redact_quotes($0) }'
}

redact_url() {
  raw=$1
  case "$raw" in
    "")
      printf '%s' "unset"
      return
      ;;
  esac
  val=${raw%%#*}
  has_query=0
  case "$val" in
    *\?*)
      has_query=1
      val=${val%%\?*}
      ;;
  esac
  case "$val" in
    *://*@*)
      scheme=${val%%://*}
      rest=${val#*://}
      rest=${rest#*@}
      val="$scheme://<redacted>@$rest"
      ;;
  esac
  if [ "$has_query" -eq 1 ]; then
    printf '%s?<redacted>' "$val"
  else
    printf '%s' "$val"
  fi
}

desktop_value() {
  file=$1
  key=$2
  awk -v wanted="$key" '
    function trim(s) {
      sub(/^[ \t\r]+/, "", s)
      sub(/[ \t\r]+$/, "", s)
      return s
    }
    /^[ \t]*\[/ {
      sec = $0
      sub(/^[ \t]*\[/, "", sec)
      sub(/\].*$/, "", sec)
      in_main = (trim(sec) == "Desktop Entry")
      next
    }
    in_main {
      eq = index($0, "=")
      if (eq > 0) {
        k = trim(substr($0, 1, eq - 1))
        v = trim(substr($0, eq + 1))
        if (k == wanted) value = v
      }
    }
    END { printf "%s", value }
  ' "$file"
}

desktop_program() {
  value=$1
  value=${value//\\s/ }
  if [ "${value#\"}" != "$value" ]; then
    value=${value#\"}
    program=${value%%\"*}
    remainder=${value#*\"}
    if [ -n "$remainder" ] && [[ "$remainder" != [[:space:]]* ]]; then
      printf '%s' "$program$remainder"
    else
      printf '%s' "$program"
    fi
  else
    printf '%s' "${value%%[[:space:]]*}"
  fi
}

printf 'GeoClue demo-agent check (read-only; no location request)\n'
printf 'Collected: %s\n\n' "$(now_utc)"

printf 'Package:\n'
manager_found=0
pkg_ver=""
if command -v dpkg-query >/dev/null 2>&1; then
  manager_found=1
  if pkg_info=$(dpkg-query -W -f='${Status} ${Version}' geoclue-2.0 2>/dev/null); then
    case "$pkg_info" in
      *"install ok installed"*)
        pkg_ver=${pkg_info#install ok installed}
        pkg_ver=${pkg_ver# }
        printf '  dpkg: geoclue-2.0 installed (%s)\n' "$(sanitize_line "$pkg_ver")"
        ;;
      *)
        printf '  dpkg: geoclue-2.0 not installed (%s)\n' "$(sanitize_line "$pkg_info")"
        ;;
    esac
  else
    printf '  dpkg: geoclue-2.0 not installed\n'
  fi
fi
if command -v rpm >/dev/null 2>&1; then
  manager_found=1
  if rpm_info=$(rpm -q --qf '%{NAME}-%{VERSION}-%{RELEASE}' geoclue2 2>/dev/null); then
    printf '  rpm: geoclue2 installed (%s)\n' "$(sanitize_line "$rpm_info")"
  else
    printf '  rpm: geoclue2 not installed (or rpm database unavailable)\n'
  fi
fi
if command -v pacman >/dev/null 2>&1; then
  manager_found=1
  if pacman_info=$(pacman -Q geoclue 2>/dev/null); then
    printf '  pacman: geoclue installed (%s)\n' "$(sanitize_line "$pacman_info")"
  else
    printf '  pacman: geoclue not installed\n'
  fi
fi
if [ "$manager_found" -eq 0 ]; then
  printf '  no supported package manager command found (dpkg-query, rpm, pacman)\n'
fi

beacon_string=""
if [ -r "$ROOT/usr/libexec/geoclue" ] && command -v strings >/dev/null 2>&1; then
  beacon_string=$(strings -a "$ROOT/usr/libexec/geoclue" 2>/dev/null | grep -aoE 'https://[A-Za-z0-9./:_?&=-]*beacondb\.net[A-Za-z0-9./:_?&=-]*' | head -n 1 || true)
fi
if [ -n "$beacon_string" ]; then
  printf '  compiled BeaconDB string: %s\n' "$(sanitize_line "$(redact_url "$beacon_string")")"
  case "$beacon_string" in
    *'/v1/geol')
      printf '  compiled string note: the stored string ends at /v1/geol; Debian source defines /v1/geolocate\n'
      ;;
  esac
elif [ "$pkg_ver" = "2.7.2-2" ]; then
  printf '  compiled default source: Debian 2.7.2-2 rules set https://api.beacondb.net/v1/geolocate\n'
else
  printf '  compiled BeaconDB string: not found or binary not readable\n'
fi

printf 'Demo binary:\n'
if [ -x "$ROOT$DEMO_AGENT" ]; then
  printf '  present (executable): %s\n' "$DEMO_AGENT"
elif [ -f "$ROOT$DEMO_AGENT" ]; then
  printf '  present (not executable): %s\n' "$DEMO_AGENT"
else
  printf '  absent: %s\n' "$DEMO_AGENT"
fi

system_file="$ROOT/etc/xdg/autostart/$DESKTOP_NAME"
user_file="${XDG_CONFIG_HOME:-$HOME_DIR/.config}/autostart/$DESKTOP_NAME"
system_present=0
system_unreadable=0
system_exec=""
system_hidden=""
system_exec_match=0
system_hidden_true=0
user_present=0
user_unreadable=0
user_exec=""
user_hidden=""
user_exec_match=0
user_hidden_true=0

if [ -e "$system_file" ]; then
  system_present=1
  if [ -r "$system_file" ]; then
    system_exec=$(desktop_program "$(desktop_value "$system_file" "Exec")")
    system_hidden=$(desktop_value "$system_file" "Hidden")
  else
    system_unreadable=1
  fi
fi
if [ -e "$user_file" ]; then
  user_present=1
  if [ -r "$user_file" ]; then
    user_exec=$(desktop_program "$(desktop_value "$user_file" "Exec")")
    user_hidden=$(desktop_value "$user_file" "Hidden")
  else
    user_unreadable=1
  fi
fi

case "$system_exec" in
  "$DEMO_AGENT") system_exec_match=1 ;;
esac
case "$user_exec" in
  "$DEMO_AGENT") user_exec_match=1 ;;
esac
case "$system_hidden" in
  [Tt][Rr][Uu][Ee]) system_hidden_true=1 ;;
esac
case "$user_hidden" in
  [Tt][Rr][Uu][Ee]) user_hidden_true=1 ;;
esac

effective_enabled=0
hidden_override=0
state_unknown=0
effective_reason="no autostart entry"

if [ "$user_present" -eq 1 ]; then
  if [ "$user_unreadable" -eq 1 ]; then
    state_unknown=1
    effective_reason="user entry unreadable"
  elif [ "$user_hidden_true" -eq 1 ]; then
    if [ "$user_exec_match" -eq 1 ] || [ "$system_exec_match" -eq 1 ]; then
      hidden_override=1
      effective_reason="suppressed by Hidden=true user override"
    else
      effective_reason="Hidden=true user entry without a demo Exec"
    fi
  elif [ "$user_exec_match" -eq 1 ]; then
    effective_enabled=1
    effective_reason="user entry"
  elif [ -n "$user_exec" ]; then
    effective_reason="user entry Exec does not match demo path"
  else
    effective_reason="user entry without Exec overrides system entry"
  fi
else
  if [ "$system_exec_match" -eq 1 ] && [ "$system_hidden_true" -eq 0 ]; then
    effective_enabled=1
    effective_reason="system entry"
  elif [ "$system_exec_match" -eq 1 ] && [ "$system_hidden_true" -eq 1 ]; then
    hidden_override=1
    effective_reason="suppressed by Hidden=true system entry"
  elif [ "$system_present" -eq 1 ] && [ "$system_unreadable" -eq 1 ]; then
    state_unknown=1
    effective_reason="system entry unreadable"
  fi
fi

hidden_display() {
  if [ -z "$1" ]; then
    printf 'unset'
  else
    sanitize_line "$1"
  fi
}

printf 'Autostart:\n'
if [ "$system_present" -eq 0 ]; then
  printf '  system: absent (%s)\n' "$(sanitize_line "$system_file")"
elif [ "$system_unreadable" -eq 1 ]; then
  printf '  system: present but unreadable (%s)\n' "$(sanitize_line "$system_file")"
else
  printf '  system: present (%s; Exec=%s; Hidden=%s)\n' \
    "$(sanitize_line "$system_file")" \
    "$(sanitize_line "$system_exec")" \
    "$(hidden_display "$system_hidden")"
fi
if [ "$user_present" -eq 0 ]; then
  printf '  user: absent (%s)\n' "$(sanitize_line "$user_file")"
elif [ "$user_unreadable" -eq 1 ]; then
  printf '  user: present but unreadable (%s)\n' "$(sanitize_line "$user_file")"
else
  printf '  user: present (%s; Exec=%s; Hidden=%s)\n' \
    "$(sanitize_line "$user_file")" \
    "$(sanitize_line "$user_exec")" \
    "$(hidden_display "$user_hidden")"
fi
if [ "$state_unknown" -eq 1 ]; then
  printf '  effective: unknown (%s)\n' "$effective_reason"
elif [ "$effective_enabled" -eq 1 ]; then
  printf '  effective: enabled (%s)\n' "$effective_reason"
elif [ "$hidden_override" -eq 1 ]; then
  printf '  effective: disabled (%s)\n' "$effective_reason"
else
  printf '  effective: disabled (%s)\n' "$effective_reason"
fi

process_count=0
process_pids=""
for pdir in "$ROOT/proc"/[0-9]*; do
  [ -d "$pdir" ] || continue
  cmdline_file="$pdir/cmdline"
  [ -r "$cmdline_file" ] || continue
  argv0=""
  IFS= read -r -d '' argv0 < "$cmdline_file" 2>/dev/null || true
  if [ "$argv0" = "$DEMO_AGENT" ]; then
    process_count=$((process_count + 1))
    pid=${pdir##*/}
    if [ -z "$process_pids" ]; then
      process_pids=$pid
    else
      process_pids="$process_pids,$pid"
    fi
  fi
done
printf 'Process:\n'
if [ "$process_count" -gt 0 ]; then
  printf '  running (PIDs: %s; exact argv0 %s)\n' "$process_pids" "$DEMO_AGENT"
else
  printf '  not running (exact argv0 %s)\n' "$DEMO_AGENT"
fi

printf 'Systemd user units:\n'
systemd_ok=0
if command -v systemctl >/dev/null 2>&1; then
  if systemctl --user show --property=Version --value >/dev/null 2>&1; then
    systemd_ok=1
  fi
fi
if [ "$systemd_ok" -eq 1 ]; then
  printf '  available\n'
  for unit in 'geoclue-demo-agent.service' 'app-geoclue\x2ddemo\x2dagent@autostart.service'; do
    unit_out=$(systemctl --user show --property=LoadState --property=ActiveState --property=SubState -- "$unit" 2>/dev/null)
    load_state=""
    active_state=""
    sub_state=""
    while IFS='=' read -r key value; do
      case "$key" in
        LoadState) load_state=$value ;;
        ActiveState) active_state=$value ;;
        SubState) sub_state=$value ;;
      esac
    done <<< "$unit_out"
    printf '  %s: %s (%s/%s)\n' "$unit" \
      "${active_state:-unknown}" \
      "${load_state:-unknown}" \
      "${sub_state:-unknown}"
  done
  extra_units=$(systemctl --user list-units --all --no-legend --no-pager --type=service '*geoclue*' 2>/dev/null)
  if [ -n "$extra_units" ]; then
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      case "$line" in
        *geoclue-demo-agent.service*) ;;
        *'app-geoclue\x2ddemo\x2dagent@autostart.service'*) ;;
        *) printf '  other: %s\n' "$(sanitize_line "$line")" ;;
      esac
    done <<< "$extra_units"
  fi
else
  printf '  unavailable (systemctl --user not reachable or systemctl not installed)\n'
fi

conf_main="$ROOT/etc/geoclue/geoclue.conf"
conf_files=()
config_unreadable=0
if [ -r "$conf_main" ]; then
  conf_files+=("$conf_main")
elif [ -e "$conf_main" ]; then
  config_unreadable=1
fi
conf_d_files=()
if [ -e "$ROOT/etc/geoclue/conf.d" ] && { [ ! -r "$ROOT/etc/geoclue/conf.d" ] || [ ! -x "$ROOT/etc/geoclue/conf.d" ]; }; then
  config_unreadable=1
fi
shopt -s dotglob
for file in "$ROOT"/etc/geoclue/conf.d/*.conf; do
  [ -e "$file" ] || continue
  conf_d_files+=("$file")
done
shopt -u dotglob
while IFS= read -r file; do
  if [ -r "$file" ]; then
    conf_files+=("$file")
  else
    config_unreadable=1
  fi
done < <(if [ "${#conf_d_files[@]}" -gt 0 ]; then printf '%s\n' "${conf_d_files[@]}" | LC_ALL=C sort; fi)
wifi_enable=true
wifi_url=""
wifi_url_set=0
submit_data=false
submission_url=""
nmea_enable=true
static_enable=true
config_error=0
whitelist=""
if [ "${#conf_files[@]}" -gt 0 ]; then
  cfg_values=$(awk '
    function trim(s) {
      sub(/^[ \t\r]+/, "", s)
      sub(/[ \t\r]+$/, "", s)
      return s
    }
    function norm_bool(v) {
      if (v == "true" || v == "1") return "true"
      if (v == "false" || v == "0") return "false"
      return ""
    }
    BEGIN {
      bad_any = 0
      sec = ""
      wifi_enable = "true"
      submit_data = "false"
      nmea_enable = "true"
      static_enable = "true"
      wifi_url_set = 0
    }
    FNR == 1 { sec = "" }
    /^[ \t]*\[/ {
      if ($0 !~ /\][ \t\r]*$/) bad_any = 1
      sec = $0
      sub(/^[ \t]*\[/, "", sec)
      sub(/\].*$/, "", sec)
      sec = trim(sec)
      next
    }
    /^[ \t]*[#;]/ {
      if (sec == "" && $0 ~ /^[ \t]*;/) bad_any = 1
      next
    }
    /^[ \t]*$/ { next }
    {
      eq = index($0, "=")
      if (eq == 0) {
        bad_any = 1
        next
      }
      key = trim(substr($0, 1, eq - 1))
      val = trim(substr($0, eq + 1))
      if (sec == "") bad_any = 1
      if (seen[FILENAME, sec, key]++) bad_any = 1
      if (sec == "wifi" && key == "enable") {
        b = norm_bool(val)
        if (b != "") wifi_enable = b
      }
      if (sec == "wifi" && key == "url") {
        wifi_url = val
        wifi_url_set = 1
      }
      if (sec == "wifi" && key == "submit-data") {
        b = norm_bool(val)
        if (b != "") submit_data = b
      }
      if (sec == "wifi" && key == "submission-url") submission_url = val
      if (sec == "network-nmea" && key == "enable") {
        b = norm_bool(val)
        if (b != "") nmea_enable = b
      }
      if (sec == "static-source" && key == "enable") {
        b = norm_bool(val)
        if (b != "") static_enable = b
      }
      if (sec == "agent" && key == "whitelist") whitelist = val
    }
    END {
      print wifi_enable
      print wifi_url
      print submit_data
      print submission_url
      print nmea_enable
      print static_enable
      print wifi_url_set + 0
      print bad_any + 0
      print whitelist
    }
  ' "${conf_files[@]}")
  {
    IFS= read -r wifi_enable || true
    IFS= read -r wifi_url || true
    IFS= read -r submit_data || true
    IFS= read -r submission_url || true
    IFS= read -r nmea_enable || true
    IFS= read -r static_enable || true
    IFS= read -r wifi_url_set || true
    IFS= read -r config_error || true
    IFS= read -r whitelist || true
  } <<< "$cfg_values"
fi

printf 'GeoClue config:\n'
if [ "${#conf_files[@]}" -eq 0 ]; then
  printf '  unreadable or absent (%s and conf.d/*.conf)\n' "$conf_main"
  if [ "$config_unreadable" -eq 1 ]; then
    printf '  lookup path: UNKNOWN because configuration is unreadable\n'
  fi
else
  printf '  files:'
  for file in "${conf_files[@]}"; do
    printf ' %s' "$(sanitize_line "$file")"
  done
  printf '\n'
  wifi_effective=$wifi_enable
  if [ "$wifi_url_set" -eq 1 ] && [ -z "$wifi_url" ]; then
    wifi_effective=false
  fi
  if [ "$config_unreadable" -eq 1 ] || [ "$config_error" -eq 1 ]; then
    printf '  wifi enable: UNKNOWN; static-source enable: UNKNOWN; network-nmea enable: UNKNOWN\n'
    printf '  lookup path: UNKNOWN because configuration is unreadable or malformed\n'
  else
    printf '  wifi enable: %s (configured %s); static-source enable: %s; network-nmea enable: %s\n' \
      "$(sanitize_line "$wifi_effective")" "$(sanitize_line "$wifi_enable")" \
      "$(sanitize_line "${static_enable:-unset}")" "$(sanitize_line "${nmea_enable:-unset}")"
    case "$wifi_effective" in
      true|1)
        printf '  lookup path: WiFi source selected; other sources not assessed\n'
        ;;
      *)
        case "$static_enable" in
          true|1)
            printf '  lookup path: static source selected over GeoIP-only WiFi; other sources not assessed\n'
            ;;
          false|0)
            printf '  lookup path: CITY GeoIP-only WiFi source selected; other sources not assessed\n'
            ;;
          *)
            printf '  lookup path: undetermined because static-source is unset\n'
            ;;
        esac
        ;;
    esac
  fi
  if [ "$wifi_url_set" -eq 1 ] && [ -z "$wifi_url" ]; then
    printf '  wifi url: explicitly empty; GeoClue disables WiFi and 3G\n'
  elif [ -n "$wifi_url" ]; then
    printf '  wifi url: %s\n' "$(sanitize_line "$(redact_url "$wifi_url")")"
  else
    printf '  wifi url: unset (compiled default; see BeaconDB inspection above)\n'
  fi
  if [ -n "$submission_url" ]; then
    printf '  submission url: %s\n' "$(sanitize_line "$(redact_url "$submission_url")")"
  else
    printf '  submission url: unset (compiled-in default not inspected)\n'
  fi
  whitelist_match=no
  case ";$whitelist;" in
    *";geoclue-demo-agent;"*) whitelist_match=yes ;;
  esac
  printf '  submit-data: %s; demo agent whitelisted: %s\n' \
    "$(sanitize_line "${submit_data:-unset}")" "$whitelist_match"
fi

if [ "$WANT_LOGS" -eq 1 ]; then
  printf 'Logs (last 24h, priority info or higher, max 20 lines per source):\n'
  if command -v journalctl >/dev/null 2>&1; then
    user_logs=$(journalctl --user --no-pager -q -o cat -p info -n 20 --since "-24 hours" "_EXE=$DEMO_AGENT" 2>/dev/null)
    user_rc=$?
    if [ "$user_rc" -ne 0 ]; then
      printf '  demo agent (user journal): unavailable (journalctl exit %s)\n' "$user_rc"
    elif [ -z "$user_logs" ]; then
      printf '  demo agent (user journal): no matching entries\n'
    else
      printf '  demo agent (user journal):\n'
      printf '%s\n' "$user_logs" | sanitize_logs | sed 's/^/    /'
    fi
    system_logs=$(journalctl --system --no-pager -q -o cat -p info -n 20 --since "-24 hours" -u geoclue.service 2>/dev/null)
    system_rc=$?
    if [ "$system_rc" -ne 0 ]; then
      printf '  geoclue.service (system journal): unavailable (journalctl exit %s)\n' "$system_rc"
    elif [ -z "$system_logs" ]; then
      printf '  geoclue.service (system journal): no matching entries\n'
    else
      printf '  geoclue.service (system journal):\n'
      printf '%s\n' "$system_logs" | sanitize_logs | sed 's/^/    /'
    fi
  else
    printf '  journalctl not available\n'
  fi
else
  printf 'Logs: omitted (pass --logs for bounded recent entries)\n'
fi

printf '\n'
if [ "$process_count" -gt 0 ]; then
  if [ "$effective_enabled" -eq 1 ]; then
    printf 'Assessment: AFFECTED: demo agent running (PID %s); autostart enabled (%s)\n' "$process_pids" "$effective_reason"
  elif [ "$hidden_override" -eq 1 ]; then
    printf 'Assessment: AFFECTED: demo agent running (PID %s); autostart %s\n' "$process_pids" "$effective_reason"
  else
    printf 'Assessment: AFFECTED: demo agent running (PID %s); %s\n' "$process_pids" "$effective_reason"
  fi
elif [ "$effective_enabled" -eq 1 ]; then
  printf 'Assessment: AFFECTED: demo agent not running; autostart enabled (%s)\n' "$effective_reason"
elif [ "$state_unknown" -eq 1 ]; then
  printf 'Assessment: UNKNOWN: demo agent not running; %s\n' "$effective_reason"
elif [ "$hidden_override" -eq 1 ]; then
  printf 'Assessment: HIDDEN OVERRIDE: demo agent not running; %s\n' "$effective_reason"
else
  printf 'Assessment: UNAFFECTED: demo agent not running; %s\n' "$effective_reason"
fi
