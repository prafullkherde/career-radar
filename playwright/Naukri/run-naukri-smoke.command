#!/bin/bash

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd -P)"
LABEL="com.career-radar.naukri-smoke"
PLIST_PATH="$HOME/Library/LaunchAgents/$LABEL.plist"
LOG_DIR="$HOME/Library/Logs/career-radar-naukri-smoke"
STATE_DIR="$HOME/Library/Application Support/Career Radar/Naukri Smoke Test"
LOCK_DIR="$STATE_DIR/scheduled.lock"
CREDENTIALS_FILE="${NAUKRI_CREDENTIALS_FILE:-$HOME/career-radar-secrets/naukri.credentials.json}"
LOGIN_URL="https://login.naukri.com/nLogin/Login.php"

export PATH="${PATH:-/usr/bin:/bin}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

usage() {
  cat <<'EOF'
Usage:
  run-naukri-smoke.command                  Run visibly now
  run-naukri-smoke.command --install-schedule
                                             Run on login/wake and daily at 8:00 AM
  run-naukri-smoke.command --uninstall-schedule
  run-naukri-smoke.command --status
EOF
}

fail() {
  printf 'ERROR: %s\n' "$1" >&2
  exit 1
}

validate_credentials() {
  [ -f "$CREDENTIALS_FILE" ] ||
    fail "Credential file not found: $CREDENTIALS_FILE"

  cd "$SCRIPT_DIR" || fail "Could not open $SCRIPT_DIR"
  NAUKRI_CREDENTIALS_FILE="$CREDENTIALS_FILE" node -e '
    const { loadCredentials } = require("./credentials");
    try {
      if (!loadCredentials()) process.exitCode = 1;
    } catch (error) {
      console.error(error.message);
      process.exitCode = 1;
    }
  ' || fail "Credential file is invalid. Check its JSON and non-empty username/password fields."
}

run_test() {
  validate_credentials
  cd "$SCRIPT_DIR" || fail "Could not open $SCRIPT_DIR"
  export NAUKRI_CREDENTIALS_FILE="$CREDENTIALS_FILE"
  export BASE_URL="${BASE_URL:-$LOGIN_URL}"
  export NAUKRI_LOCAL_RUN=true
  export PLAYWRIGHT_NO_COPY_PROMPT=1

  if [ "${1:-manual}" = "scheduled" ]; then
    export HEADLESS=false
    export NAUKRI_MANUAL_VERIFICATION=true
    printf 'Starting scheduled Naukri login/logout check at %s\n' "$(date)"
  else
    export HEADLESS="${HEADLESS:-false}"
    export NAUKRI_MANUAL_VERIFICATION="${NAUKRI_MANUAL_VERIFICATION:-true}"
    printf 'Starting visible Naukri login/logout check at %s\n' "$(date)"
  fi

  npm test -- --trace off
}

run_scheduled_once() {
  mkdir -p "$STATE_DIR" || fail "Could not create scheduler state directory."
  local today existing_pid
  today="$(date '+%Y-%m-%d')"

  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    existing_pid=""
    if [ -f "$LOCK_DIR/pid" ]; then
      existing_pid="$(cat "$LOCK_DIR/pid")"
    fi
    if [[ "$existing_pid" =~ ^[0-9]+$ ]] && kill -0 "$existing_pid" 2>/dev/null; then
      printf 'Scheduled Naukri run is already active (pid %s); skipping duplicate.\n' "$existing_pid"
      return 0
    fi
    rm -f "$LOCK_DIR/pid"
    rmdir "$LOCK_DIR" 2>/dev/null ||
      fail "Could not clear a stale Naukri scheduler lock."
    mkdir "$LOCK_DIR" || fail "Could not acquire the Naukri scheduler lock."
  fi

  printf '%s\n' "$$" > "$LOCK_DIR/pid"
  trap 'rm -f "$LOCK_DIR/pid"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT

  if [ -f "$STATE_DIR/last-scheduled-date" ] &&
    [ "$(cat "$STATE_DIR/last-scheduled-date")" = "$today" ]; then
    printf 'Naukri check already ran today (%s); skipping duplicate trigger.\n' "$today"
    return 0
  fi

  printf '%s\n' "$today" > "$STATE_DIR/last-scheduled-date.tmp.$$"
  mv "$STATE_DIR/last-scheduled-date.tmp.$$" "$STATE_DIR/last-scheduled-date"

  if run_test scheduled; then
    /usr/bin/osascript -e 'display notification "Login/logout check passed." with title "Career Radar Naukri"' >/dev/null 2>&1 || true
  else
    local result=$?
    /usr/bin/osascript -e 'display notification "Login/logout check failed. See the Naukri smoke-test log." with title "Career Radar Naukri"' >/dev/null 2>&1 || true
    return "$result"
  fi
}

install_schedule() {
  local node_path npm_path launch_path escaped_script escaped_repo escaped_log escaped_credentials
  node_path="$(command -v node)" || fail "Node.js is required. Install Node and rerun this command."
  npm_path="$(command -v npm)" || fail "npm is required. Install Node/npm and rerun this command."
  validate_credentials

  mkdir -p "$(dirname "$PLIST_PATH")" "$LOG_DIR" "$STATE_DIR" ||
    fail "Could not create LaunchAgent or log directories."
  if [ -e "$PLIST_PATH" ] &&
    ! /usr/libexec/PlistBuddy -c "Print :ProgramArguments:1" "$PLIST_PATH" 2>/dev/null |
      grep -Fqx "$SCRIPT_DIR/run-naukri-smoke.command"; then
    fail "A different LaunchAgent already uses $PLIST_PATH; it was not changed."
  fi

  launch_path="$(dirname "$node_path"):$(dirname "$npm_path"):/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
  escaped_script="$(printf '%s' "$SCRIPT_DIR/run-naukri-smoke.command" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
  escaped_repo="$(printf '%s' "$REPO_ROOT" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
  escaped_log="$(printf '%s' "$LOG_DIR" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
  escaped_credentials="$(printf '%s' "$CREDENTIALS_FILE" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"

  local temporary_plist
  temporary_plist="$(mktemp "$PLIST_PATH.XXXXXX")" ||
    fail "Could not create a temporary LaunchAgent file."
  cat > "$temporary_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>$escaped_script</string>
    <string>--scheduled</string>
  </array>
  <key>WorkingDirectory</key>
  <string>$escaped_repo</string>
  <key>RunAtLoad</key>
  <true/>
  <key>StartCalendarInterval</key>
  <dict>
    <key>Hour</key>
    <integer>8</integer>
    <key>Minute</key>
    <integer>0</integer>
  </dict>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>$launch_path</string>
    <key>NAUKRI_CREDENTIALS_FILE</key>
    <string>$escaped_credentials</string>
    <key>BASE_URL</key>
    <string>$LOGIN_URL</string>
    <key>HEADLESS</key>
    <string>false</string>
    <key>NAUKRI_MANUAL_VERIFICATION</key>
    <string>true</string>
  </dict>
  <key>StandardOutPath</key>
  <string>$escaped_log/standard-out.log</string>
  <key>StandardErrorPath</key>
  <string>$escaped_log/standard-error.log</string>
</dict>
</plist>
EOF

  plutil -lint "$temporary_plist" >/dev/null ||
    fail "Generated LaunchAgent plist is invalid: $temporary_plist"
  chmod 600 "$temporary_plist"
  mv -f "$temporary_plist" "$PLIST_PATH" ||
    fail "Could not install $PLIST_PATH"

  local launch_domain
  launch_domain="gui/$(id -u)"
  if launchctl print "$launch_domain/$LABEL" >/dev/null 2>&1; then
    launchctl bootout "$launch_domain/$LABEL" ||
      fail "Could not unload the existing Naukri LaunchAgent."
  fi
  launchctl bootstrap "$launch_domain" "$PLIST_PATH" ||
    fail "Could not load $PLIST_PATH"
  printf 'Installed and enabled: daily at 8:00 AM, and once when this user session starts.\n'
  printf 'If the Mac is asleep at 8:00, launchd runs the missed calendar event after wake.\n'
  printf 'Logs: %s\n' "$LOG_DIR"
}

uninstall_schedule() {
  local launch_domain
  launch_domain="gui/$(id -u)"
  if launchctl print "$launch_domain/$LABEL" >/dev/null 2>&1; then
    launchctl bootout "$launch_domain/$LABEL" ||
      fail "Could not unload the Naukri LaunchAgent."
  fi
  if [ -e "$PLIST_PATH" ]; then
    rm -f "$PLIST_PATH" || fail "Could not remove $PLIST_PATH"
  fi
  printf 'Naukri daily schedule removed.\n'
}

case "${1:-}" in
  --install-schedule)
    install_schedule
    ;;
  --uninstall-schedule)
    uninstall_schedule
    ;;
  --status)
    if launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1; then
      printf 'Naukri LaunchAgent is loaded: %s\n' "$PLIST_PATH"
    else
      printf 'Naukri LaunchAgent is not loaded.\n'
    fi
    ;;
  --scheduled)
    mkdir -p "$LOG_DIR"
    run_scheduled_once
    ;;
  --help|-h)
    usage
    ;;
  "")
    run_test manual
    result=$?
    if [ -t 0 ]; then
      printf '\nPress Return to close this window.'
      read -r _
    fi
    exit "$result"
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac
