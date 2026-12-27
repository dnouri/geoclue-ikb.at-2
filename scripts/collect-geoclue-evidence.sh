#!/usr/bin/env bash
set -u
LC_ALL=C
export LC_ALL

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
DEMO_AGENT=/usr/libexec/geoclue-2.0/demos/agent
DESKTOP_NAME=geoclue-demo-agent.desktop
ROOT=${GEOCLUE_ROOT:-}
ROOT=${ROOT%/}
export GEOCLUE_ROOT="$ROOT"
WANT_LOGS=0
OUTDIR=""
umask 077

usage() {
  cat <<'EOF'
Usage: collect-geoclue-evidence.sh [--logs] [--output DIR]
  --logs          include bounded recent matching journal entries (last 24h, max 20 per source)
  --output DIR    write bundle into DIR (default: ./geoclue-evidence-<UTC timestamp>)
  --help          show this help

Read-only collection: does not request location, start or stop services, edit
system configuration, contact a remote host, or scan wireless networks.
Requires no root privileges. Output is sanitized and hashed with SHA-256.
Environment: GEOCLUE_ROOT prefixes system paths for offline fixture checks.
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --logs)
      WANT_LOGS=1
      shift
      ;;
    --output)
      if [ "$#" -lt 2 ]; then
        printf 'collect-geoclue-evidence.sh: --output requires a directory\n' >&2
        usage >&2
        exit 2
      fi
      OUTDIR=$2
      shift 2
      ;;
    --output=*)
      OUTDIR=${1#--output=}
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      printf 'collect-geoclue-evidence.sh: unknown argument: %s\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if ! command -v sha256sum >/dev/null 2>&1; then
  printf 'collect-geoclue-evidence.sh: sha256sum is required\n' >&2
  exit 1
fi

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

if [ -z "$OUTDIR" ]; then
  OUTDIR="geoclue-evidence-$(date -u +%Y%m%dT%H%M%SZ)"
fi
if [ -e "$OUTDIR" ] || [ -L "$OUTDIR" ]; then
  printf 'collect-geoclue-evidence.sh: output path already exists: %s\n' "$OUTDIR" >&2
  exit 1
fi
if ! mkdir -m 700 "$OUTDIR"; then
  printf 'collect-geoclue-evidence.sh: cannot create a new mode-700 output directory: %s\n' "$OUTDIR" >&2
  exit 1
fi
if ! chmod 700 "$OUTDIR"; then
  printf 'collect-geoclue-evidence.sh: cannot restrict output directory: %s\n' "$OUTDIR" >&2
  exit 1
fi

run_probe() {
  target=$1
  shift
  stamp=$(now_utc)
  output=$("$@" 2>&1)
  status=$?
  {
    printf '# collected_utc: %s\n' "$stamp"
    printf '# command: %s\n' "$(printf '%q ' "$@" | sanitize)"
    printf '# exit_status: %s\n' "$status"
    printf '# --- output ---\n'
    if [ -n "$output" ]; then
      if [ "$target" = "logs.txt" ]; then
        printf '%s\n' "$output" | sanitize_logs
      else
        printf '%s\n' "$output" | sanitize
      fi
    else
      printf '(no output)\n'
    fi
  } >> "$OUTDIR/$target"
}

COLLECTED_UTC=$(now_utc)
if [ "$WANT_LOGS" -eq 1 ]; then
  LOG_FLAG_TEXT="requested"
else
  LOG_FLAG_TEXT="omitted"
fi
cat > "$OUTDIR/README.txt" <<EOF
GeoClue demo-agent evidence bundle
collected_utc: $COLLECTED_UTC
collection_flags: logs=$LOG_FLAG_TEXT
scope: read-only local check for the GeoClue demo-agent condition

Redaction:
- home paths are replaced with ~
- user names are replaced with <user>
- host names are replaced with <host>
- MAC/BSSID-like hex tokens are replaced with <mac>
- URL query strings and userinfo in GeoClue configuration output are replaced with <redacted>

Privacy and side effects:
- no location request is sent to GeoClue
- no service is started, stopped, or restarted
- no configuration is changed
- no remote host is contacted
- no wireless scan is performed
- no root privileges are required for the basic bundle

Files:
- README.txt: this scope and limits statement
- check.txt: output of check-geoclue.sh
- package.txt: local package-manager query output
- autostart.txt: system and user geoclue-demo-agent.desktop entries and keys
- processes.txt: exact argv0 /usr/libexec/geoclue-2.0/demos/agent matches from /proc
- systemd-user.txt: systemctl --user queries when available
- geoclue-config.txt: relevant GeoClue configuration keys with URL secrets redacted
- logs.txt: optional bounded matching journal entries, or a note that logs were omitted
- manifest.sha256: SHA-256 hashes of every other file in this bundle

Headers in each evidence file record the UTC timestamp, command, and exit status.
manifest.sha256 does not include a hash of itself. Verify from inside the bundle
with: sha256sum -c manifest.sha256

Limits:
- this is a current-state observation, not proof of past activity
- process detection reads readable /proc/<pid>/cmdline entries and matches exact argv0
  only; uninterruptible or hidden /proc entries and alternate invocation paths are missed
- package checks use whichever of dpkg-query, rpm, or pacman are available
- autostart checks only /etc/xdg/autostart/geoclue-demo-agent.desktop and the user
  autostart path for that filename; other desktop environments and NotShowIn are not evaluated
- systemd user state is collected only when systemctl --user is reachable; system-wide
  geoclue.service state is not collected
- GeoClue configuration reads /etc/geoclue/geoclue.conf and /etc/geoclue/conf.d/*.conf;
  check.txt also records the compiled BeaconDB string when the daemon binary is readable
- optional logs cover the last 24 hours, priority info or higher, at most 20 matching
  lines from the exact demo executable in the user journal and geoclue.service in the
  system journal; journal permissions may limit system results
- log output also masks single-quoted tokens and MAC/BSSID-like tokens; free-text log messages can still contain other details emitted by GeoClue or the agent
EOF

if [ -f "$SCRIPT_DIR/check-geoclue.sh" ]; then
  if [ "$WANT_LOGS" -eq 1 ]; then
    run_probe check.txt bash "$SCRIPT_DIR/check-geoclue.sh" --logs
  else
    run_probe check.txt bash "$SCRIPT_DIR/check-geoclue.sh"
  fi
else
  run_probe check.txt printf '%s\n' 'check-geoclue.sh not found next to collector'
fi

run_probe package.txt bash -c 'if command -v dpkg-query >/dev/null 2>&1; then echo "dpkg-query: $(command -v dpkg-query)"; else echo "dpkg-query: not found"; fi; if command -v rpm >/dev/null 2>&1; then echo "rpm: $(command -v rpm)"; else echo "rpm: not found"; fi; if command -v pacman >/dev/null 2>&1; then echo "pacman: $(command -v pacman)"; else echo "pacman: not found"; fi'
if command -v dpkg-query >/dev/null 2>&1; then
  run_probe package.txt dpkg-query -W -f='${Status} ${Version}' geoclue-2.0
fi
if command -v rpm >/dev/null 2>&1; then
  run_probe package.txt rpm -q --qf '%{NAME} %{VERSION}-%{RELEASE}' geoclue2
fi
if command -v pacman >/dev/null 2>&1; then
  run_probe package.txt pacman -Q geoclue
fi

sys_desktop="$ROOT/etc/xdg/autostart/$DESKTOP_NAME"
run_probe autostart.txt bash -c 'sys=$1; echo "system file: $sys"; if [ -r "$sys" ]; then echo "system: present"; grep -nE "^[[:space:]]*(Type|Exec|Hidden)[[:space:]]*=" "$sys" || true; elif [ -e "$sys" ]; then echo "system: present but unreadable"; else echo "system: absent"; fi' _ "$sys_desktop"
run_probe autostart.txt bash -c 'u="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/geoclue-demo-agent.desktop"; echo "user file: $u"; if [ -r "$u" ]; then echo "user: present"; grep -nE "^[[:space:]]*(Type|Exec|Hidden)[[:space:]]*=" "$u" || true; elif [ -e "$u" ]; then echo "user: present but unreadable"; else echo "user: absent"; fi'

run_probe processes.txt bash -c 'for d in "${GEOCLUE_ROOT:-}/proc"/[0-9]*; do [ -d "$d" ] || continue; p=${d##*/}; a=; IFS= read -r -d "" a < "$d/cmdline" 2>/dev/null || true; if [ "$a" = "/usr/libexec/geoclue-2.0/demos/agent" ]; then printf "match pid=%s argv0=%s\n" "$p" "$a"; fi; done'

run_probe systemd-user.txt bash -c 'if command -v systemctl >/dev/null 2>&1; then echo "systemctl: $(command -v systemctl)"; else echo "systemctl: not found"; fi'
if command -v systemctl >/dev/null 2>&1; then
  run_probe systemd-user.txt systemctl --user show --property=Version --value
  run_probe systemd-user.txt systemctl --user show --property=Id --property=LoadState --property=ActiveState --property=SubState geoclue-demo-agent.service 'app-geoclue\x2ddemo\x2dagent@autostart.service'
  run_probe systemd-user.txt systemctl --user list-units --all --no-legend --no-pager --type=service '*geoclue*'
  run_probe systemd-user.txt systemctl --user list-unit-files --no-legend --no-pager '*geoclue*'
fi

run_probe geoclue-config.txt bash -O dotglob -c 'for f in "${GEOCLUE_ROOT:-}/etc/geoclue/geoclue.conf" "${GEOCLUE_ROOT:-}"/etc/geoclue/conf.d/*.conf; do if [ -r "$f" ]; then echo "file: $f"; sed -n -E -e "/^[[:space:]]*\[/p" -e "/^[[:space:]]*(url|submission-url|submit-data)[[:space:]]*=/p" "$f" | sed -E "s#[?][^[:space:]]*#?<redacted>#g; s#://[^/@[:space:]]*@#://<redacted>@#g"; fi; done'

if [ "$WANT_LOGS" -eq 1 ]; then
  run_probe logs.txt bash -c 'if command -v journalctl >/dev/null 2>&1; then journalctl --user --no-pager -q -o cat -p info -n 20 --since "-24 hours" _EXE=/usr/libexec/geoclue-2.0/demos/agent; else echo "journalctl: not found"; fi'
  run_probe logs.txt bash -c 'if command -v journalctl >/dev/null 2>&1; then journalctl --system --no-pager -q -o cat -p info -n 20 --since "-24 hours" -u geoclue.service; else echo "journalctl: not found"; fi'
else
  run_probe logs.txt printf '%s\n' 'logs omitted; rerun with --logs'
fi

if ! (
  cd "$OUTDIR" || exit 1
  sha256sum README.txt check.txt package.txt autostart.txt processes.txt systemd-user.txt geoclue-config.txt logs.txt > manifest.sha256
); then
  printf 'collect-geoclue-evidence.sh: failed to write manifest.sha256\n' >&2
  exit 1
fi

chmod 700 "$OUTDIR" || exit 1
chmod 600 "$OUTDIR/README.txt" "$OUTDIR/check.txt" "$OUTDIR/package.txt" \
  "$OUTDIR/autostart.txt" "$OUTDIR/processes.txt" "$OUTDIR/systemd-user.txt" \
  "$OUTDIR/geoclue-config.txt" "$OUTDIR/logs.txt" "$OUTDIR/manifest.sha256" || exit 1

printf 'Sanitized evidence bundle written to: %s\n' "$OUTDIR"
printf 'Verify with: (cd %q && sha256sum -c manifest.sha256)\n' "$OUTDIR"
