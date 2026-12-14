#!/bin/bash

set -u
umask 077

SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd -P)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd -P)"
LABEL="com.career-radar.naukri-smoke"
WAKE_LABEL="com.career-radar.naukri-wake-monitor"
PLIST_PATH="$HOME/Library/LaunchAgents/$LABEL.plist"
WAKE_PLIST_PATH="$HOME/Library/LaunchAgents/$WAKE_LABEL.plist"
RESULTS_DIR="${NAUKRI_RESULTS_DIR:-$SCRIPT_DIR/test-results}"
LOG_DIR="${NAUKRI_LOG_DIR:-$RESULTS_DIR}"
LEGACY_LOG_DIR="$HOME/Library/Logs/career-radar-naukri-smoke"
STATE_DIR="$HOME/Library/Application Support/Career Radar/Naukri Smoke Test"
LOCK_DIR="$STATE_DIR/scheduled.lock"
WAKE_MONITOR_BIN="$STATE_DIR/naukri-wake-monitor"
CREDENTIALS_FILE="${NAUKRI_CREDENTIALS_FILE:-$HOME/career-radar-secrets/naukri.credentials.json}"
RESUME_DIR="${NAUKRI_RESUME_DIR:-$HOME/career-radar-secrets/naukri-resume}"
LOGIN_URL="https://login.naukri.com/nLogin/Login.php"
CONNECTIVITY_URL="https://www.google.com/generate_204"
TRIGGER_COOLDOWN_SECONDS=60
NETWORK_WAIT_SECONDS=120
NETWORK_RETRY_SECONDS=5

export PATH="${PATH:-/usr/bin:/bin}:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

usage() {
  cat <<'EOF'
Usage:
  run-naukri-smoke.command                  Run visibly now
  run-naukri-smoke.command --install-schedule
                                             Run on lid wake, user login, and daily at 8:00 AM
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

wait_for_network() {
  local started_epoch elapsed remaining timeout attempt http_status curl_result
  started_epoch="$(date '+%s')"
  attempt=0
  http_status="000"
  curl_result=0
  printf 'NETWORK WAIT START | target=internet-connectivity | expected_http_status=204 | max_seconds=%s\n' \
    "$NETWORK_WAIT_SECONDS"

  while :; do
    elapsed=$(( $(date '+%s') - started_epoch ))
    remaining=$((NETWORK_WAIT_SECONDS - elapsed))
    if [ "$remaining" -le 0 ]; then
      printf 'NETWORK WAIT FAILED | timeout_seconds=%s | attempts=%s | expected_http_status=204 | last_http_status=%s | last_curl_exit=%s\n' \
        "$NETWORK_WAIT_SECONDS" "$attempt" "$http_status" "$curl_result"
      return 1
    fi

    timeout=5
    [ "$remaining" -ge "$timeout" ] || timeout="$remaining"
    attempt=$((attempt + 1))
    http_status="$(curl --silent --show-error --output /dev/null \
      --connect-timeout "$timeout" --max-time "$timeout" \
      --write-out '%{http_code}' "$CONNECTIVITY_URL" 2>/dev/null)"
    curl_result=$?
    if [ "$curl_result" -eq 0 ] && [ "$http_status" = "204" ]; then
      elapsed=$(( $(date '+%s') - started_epoch ))
      printf 'NETWORK READY | target=internet-connectivity | http_status=%s | wait_seconds=%s | attempts=%s\n' \
        "$http_status" "$elapsed" "$attempt"
      printf 'TARGET CHECK | Naukri reachability will be verified by the Playwright browser.\n'
      return 0
    fi

    printf 'NETWORK WAIT RETRY | elapsed_seconds=%s | attempt=%s | expected_http_status=204 | http_status=%s | curl_exit=%s\n' \
      "$(( $(date '+%s') - started_epoch ))" "$attempt" "${http_status:-000}" "$curl_result"
    elapsed=$(( $(date '+%s') - started_epoch ))
    remaining=$((NETWORK_WAIT_SECONDS - elapsed))
    if [ "$remaining" -gt 0 ]; then
      timeout="$NETWORK_RETRY_SECONDS"
      [ "$remaining" -ge "$timeout" ] || timeout="$remaining"
      sleep "$timeout"
    fi
  done
}

run_test() {
  validate_credentials
  cd "$SCRIPT_DIR" || fail "Could not open $SCRIPT_DIR"
  export NAUKRI_CREDENTIALS_FILE="$CREDENTIALS_FILE"
  export NAUKRI_RESUME_DIR="$RESUME_DIR"
  export NAUKRI_REPO_ROOT="$REPO_ROOT"
  export BASE_URL="${BASE_URL:-$LOGIN_URL}"
  export PLAYWRIGHT_NO_COPY_PROMPT=1

  if [ "${1:-manual}" = "scheduled" ]; then
    export HEADLESS=false
    export NAUKRI_MANUAL_VERIFICATION=true
    printf 'Starting scheduled Naukri browser flow at %s\n' "$(date)"
  else
    export HEADLESS="${HEADLESS:-false}"
    export NAUKRI_MANUAL_VERIFICATION="${NAUKRI_MANUAL_VERIFICATION:-true}"
    printf 'Starting visible Naukri browser flow at %s\n' "$(date)"
  fi

  if [ -n "${NAUKRI_RESUME_FILE:-}" ]; then
    printf 'RESUME MODE | one external resume file found; running login/upload/logout flow.\n'
    npm test -- --trace off tests/naukri-resume-update.spec.js
  else
    printf 'RESUME MODE | no supported resume file found; running login/logout only.\n'
    npm test -- --trace off tests/naukri-login.spec.js
  fi
}

write_run_summary() {
  local status started_at finished_at duration exit_code summary_path temporary_summary
  status="$1"
  started_at="$2"
  finished_at="$3"
  duration="$4"
  exit_code="$5"

  mkdir -p "$RESULTS_DIR" || fail "Could not create the Playwright results directory."
  summary_path="$RESULTS_DIR/run-summary.json"
  temporary_summary="$summary_path.tmp.$$"
  cat > "$temporary_summary" <<EOF
{
  "status": "$status",
  "trigger": "$trigger",
  "flow": "$run_flow",
  "startedAt": "$started_at",
  "finishedAt": $finished_at,
  "durationSeconds": $duration,
  "exitCode": $exit_code
}
EOF
  chmod 600 "$temporary_summary" ||
    fail "Could not secure the run summary."
  mv -f "$temporary_summary" "$summary_path" ||
    fail "Could not save the run summary."
}

append_run_history() {
  local entry
  entry="$1"
  if [ "$LOG_DIR" = "$RESULTS_DIR" ]; then
    printf '%s\n' "$entry" >> "$RESULTS_DIR/run-history.log" ||
      fail "Could not append to the run history."
    chmod 600 "$RESULTS_DIR/run-history.log" ||
      fail "Could not secure the run history."
  else
    if [ ! -e "$RESULTS_DIR/run-history.log" ] && [ -f "$LOG_DIR/run-history.log" ]; then
      cat "$LOG_DIR/run-history.log" > "$RESULTS_DIR/run-history.log" ||
        fail "Could not initialize the Playwright run history."
    fi
    printf '%s\n' "$entry" >> "$RESULTS_DIR/run-history.log" ||
      fail "Could not append to the Playwright run history."
    printf '%s\n' "$entry" >> "$LOG_DIR/run-history.log" ||
      fail "Could not append to the Naukri run history."
    chmod 600 "$RESULTS_DIR/run-history.log" "$LOG_DIR/run-history.log" ||
      fail "Could not secure the Naukri run histories."
  fi
}

copy_legacy_logs() {
  [ "$RESULTS_DIR" = "$LEGACY_LOG_DIR" ] && return 0
  [ -d "$LEGACY_LOG_DIR" ] || return 0
  mkdir -p "$RESULTS_DIR" || fail "Could not create the Playwright results directory."
  find "$LEGACY_LOG_DIR" -maxdepth 1 -type f \
    \( -name 'run-[0-9]*.log' -o -name 'run-history.log' \
      -o -name 'wake-monitor-*.log' -o -name 'scheduler-events-*.log' \
      -o -name 'standard-out.log' -o -name 'standard-error.log' \
      -o -name 'wake-monitor-stdout.log' -o -name 'wake-monitor-stderr.log' \) \
    -exec cp -n {} "$RESULTS_DIR/" \; ||
    fail "Could not copy existing local logs into the Playwright results directory."
  find "$RESULTS_DIR" -maxdepth 1 -type f \
    \( -name 'run-[0-9]*.log' -o -name 'run-history.log' \
      -o -name 'wake-monitor-*.log' -o -name 'scheduler-events-*.log' \
      -o -name 'standard-out.log' -o -name 'standard-error.log' \
      -o -name 'wake-monitor-stdout.log' -o -name 'wake-monitor-stderr.log' \) \
    -exec chmod 600 {} \;
}

run_test_logged() {
  local trigger run_mode started_at started_epoch run_log result finished_at duration run_count history_entry network_result resume_file selection_output flow
  mkdir -p "$LOG_DIR" || fail "Could not create the Naukri log directory."
  chmod 700 "$LOG_DIR" || fail "Could not secure the Naukri log directory."

  started_at="$(date '+%Y-%m-%dT%H:%M:%S%z')"
  started_epoch="$(date '+%s')"
  trigger="$1"
  run_mode="$2"
  copy_legacy_logs
  prune_logs
  run_log="$LOG_DIR/run-$(date '+%Y%m%d-%H%M%S')-$$.log"
  printf 'RUN START | %s | trigger=%s | log=%s\n' \
    "$started_at" "$trigger" "$run_log" | tee -a "$run_log"
  if selection_output="$(
    cd "$SCRIPT_DIR" &&
      NAUKRI_RESUME_DIR="$RESUME_DIR" NAUKRI_REPO_ROOT="$REPO_ROOT" node -e '
        const { findResumeFile } = require("./tests/helpers/resume-file");
        try {
          process.stdout.write(
            findResumeFile(process.env.NAUKRI_RESUME_DIR, process.env.NAUKRI_REPO_ROOT) || ""
          );
        } catch (error) {
          console.error(error.message);
          process.exitCode = 1;
        }
      ' 2>&1
  )"; then
    resume_file="$selection_output"
    if [ -n "$resume_file" ]; then
      flow="resume-upload"
      export NAUKRI_RESUME_FILE="$resume_file"
    else
      flow="login-logout"
      unset NAUKRI_RESUME_FILE
    fi
    network_result=0
  else
    flow="resume-file-selection-failed"
    network_result=1
  fi
  run_flow="$flow"
  printf 'RUN FLOW | %s\n' "$flow" | tee -a "$run_log"
  if [ "$flow" = "resume-file-selection-failed" ]; then
    printf 'RESUME FILE ERROR | %s\n' "$selection_output" | tee -a "$run_log"
  fi
  write_run_summary "running" "$started_at" null null null

  if [ "$network_result" -eq 0 ] && [ "$trigger" != "manual" ]; then
    wait_for_network 2>&1 | tee -a "$run_log" >/dev/null
    network_result=${PIPESTATUS[0]}
  fi

  if [ "$network_result" -ne 0 ]; then
    result="$network_result"
  elif [ "$trigger" = "manual" ]; then
    run_test "$run_mode" 2>&1 | tee -a "$run_log"
    result=${PIPESTATUS[0]}
  else
    run_test "$run_mode" 2>&1 | tee -a "$run_log" >/dev/null
    result=${PIPESTATUS[0]}
  fi

  finished_at="$(date '+%Y-%m-%dT%H:%M:%S%z')"
  duration=$(( $(date '+%s') - started_epoch ))
  finished_at_json="\"$finished_at\""
  run_count="$(find "$LOG_DIR" -type f -name 'run-[0-9]*.log' | wc -l | tr -d '[:space:]')"
  if [ "$result" -eq 0 ]; then
    write_run_summary "passed" "$started_at" "$finished_at_json" "$duration" "$result"
    printf 'RUN END | %s | result=passed | exit=%s | duration_seconds=%s | run_count=%s\n' \
      "$finished_at" "$result" "$duration" "$run_count" | tee -a "$run_log"
    history_entry="$finished_at | trigger=$trigger | flow=$flow | result=passed | duration_seconds=$duration"
  else
    write_run_summary "failed" "$started_at" "$finished_at_json" "$duration" "$result"
    printf 'RUN END | %s | result=failed | exit=%s | duration_seconds=%s | run_count=%s\n' \
      "$finished_at" "$result" "$duration" "$run_count" | tee -a "$run_log"
    history_entry="$finished_at | trigger=$trigger | flow=$flow | result=failed | exit=$result | duration_seconds=$duration"
  fi

  append_run_history "$history_entry"
  chmod 600 "$run_log" "$LOG_DIR/run-history.log" ||
    fail "Could not secure the Naukri run logs."
  return "$result"
}

prune_logs() {
  [ -d "$LOG_DIR" ] || return 0
  find "$LOG_DIR" -type f \
    \( -name 'run-[0-9]*.log' -o -name 'scheduler-events-*.log' -o -name 'wake-monitor-*.log' \) \
    -mtime +7 -delete
}

log_scheduler_event() {
  mkdir -p "$LOG_DIR" || fail "Could not create the Naukri log directory."
  chmod 700 "$LOG_DIR" || fail "Could not secure the Naukri log directory."
  printf '%s | %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$1" |
    tee -a "$LOG_DIR/scheduler-events-$(date '+%Y%m%d').log"
}

run_triggered_once() {
  mkdir -p "$STATE_DIR" || fail "Could not create scheduler state directory."
  local trigger existing_pid now last_trigger
  trigger="$1"

  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    existing_pid=""
    if [ -f "$LOCK_DIR/pid" ]; then
      existing_pid="$(cat "$LOCK_DIR/pid")"
    fi
    if [[ "$existing_pid" =~ ^[0-9]+$ ]] && kill -0 "$existing_pid" 2>/dev/null; then
      log_scheduler_event "$trigger trigger skipped; a Naukri run is already active (pid $existing_pid)."
      return 0
    fi
    rm -f "$LOCK_DIR/pid"
    if ! rmdir "$LOCK_DIR" 2>/dev/null || ! mkdir "$LOCK_DIR" 2>/dev/null; then
      log_scheduler_event "$trigger trigger skipped; another process is acquiring the run lock."
      return 0
    fi
  fi

  printf '%s\n' "$$" > "$LOCK_DIR/pid"
  trap 'rm -f "$LOCK_DIR/pid"; rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT

  now="$(date '+%s')"
  last_trigger=""
  if [ -f "$STATE_DIR/last-trigger-epoch" ]; then
    last_trigger="$(cat "$STATE_DIR/last-trigger-epoch")"
  fi
  if [[ "$last_trigger" =~ ^[0-9]+$ ]] &&
    [ "$now" -ge "$last_trigger" ] &&
    [ "$((now - last_trigger))" -lt "$TRIGGER_COOLDOWN_SECONDS" ]; then
    log_scheduler_event "$trigger trigger suppressed; another trigger ran within ${TRIGGER_COOLDOWN_SECONDS}s."
    return 0
  fi

  # A short cooldown handles near-simultaneous wake and missed-calendar notifications.
  printf '%s\n' "$now" > "$STATE_DIR/last-trigger-epoch.tmp.$$"
  mv "$STATE_DIR/last-trigger-epoch.tmp.$$" "$STATE_DIR/last-trigger-epoch" ||
    fail "Could not record the last Naukri trigger."

  if run_test_logged "$trigger" scheduled; then
    /usr/bin/osascript -e 'display notification "Login/logout check passed." with title "Career Radar Naukri"' >/dev/null 2>&1 || true
  else
    local result=$?
    /usr/bin/osascript -e 'display notification "Login/logout check failed. See the Naukri smoke-test log." with title "Career Radar Naukri"' >/dev/null 2>&1 || true
    return "$result"
  fi
}

install_schedule() {
  local node_path npm_path swiftc_path launch_path escaped_script escaped_repo escaped_log escaped_credentials escaped_resume_dir escaped_wake_monitor last_scheduled_date
  node_path="$(command -v node)" || fail "Node.js is required. Install Node and rerun this command."
  npm_path="$(command -v npm)" || fail "npm is required. Install Node/npm and rerun this command."
  swiftc_path="$(command -v swiftc)" ||
    fail "Swift/Xcode Command Line Tools are required to install lid-wake detection."
  validate_credentials
  copy_legacy_logs

  mkdir -p "$(dirname "$PLIST_PATH")" "$LOG_DIR" "$STATE_DIR" ||
    fail "Could not create LaunchAgent or log directories."
  chmod 700 "$STATE_DIR" ||
    fail "Could not secure the Naukri scheduler state directory."
  chmod 700 "$LOG_DIR" ||
    fail "Could not secure the Naukri log directory."
  touch "$LOG_DIR/standard-out.log" "$LOG_DIR/standard-error.log" \
    "$LOG_DIR/wake-monitor-stdout.log" "$LOG_DIR/wake-monitor-stderr.log" \
    "$LOG_DIR/run-history.log" ||
    fail "Could not initialize LaunchAgent log files."
  chmod 600 "$LOG_DIR/standard-out.log" "$LOG_DIR/standard-error.log" \
    "$LOG_DIR/wake-monitor-stdout.log" "$LOG_DIR/wake-monitor-stderr.log" \
    "$LOG_DIR/run-history.log" ||
    fail "Could not secure LaunchAgent log files."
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
  escaped_resume_dir="$(printf '%s' "$RESUME_DIR" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"
  escaped_wake_monitor="$(printf '%s' "$WAKE_MONITOR_BIN" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g')"

  "$swiftc_path" "$SCRIPT_DIR/naukri-wake-monitor.swift" \
    -framework AppKit -o "$WAKE_MONITOR_BIN" ||
    fail "Could not compile the macOS wake monitor."
  chmod 700 "$WAKE_MONITOR_BIN" ||
    fail "Could not secure the macOS wake monitor."

  local temporary_plist temporary_wake_plist
  temporary_plist="$(mktemp "$PLIST_PATH.XXXXXX")" ||
    fail "Could not create a temporary LaunchAgent file."
  temporary_wake_plist="$(mktemp "$WAKE_PLIST_PATH.XXXXXX")" ||
    fail "Could not create a temporary wake-monitor LaunchAgent file."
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
    <key>NAUKRI_RESUME_DIR</key>
    <string>$escaped_resume_dir</string>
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
  cat > "$temporary_wake_plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>$WAKE_LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>$escaped_wake_monitor</string>
    <string>$escaped_script</string>
    <string>$escaped_log</string>
  </array>
  <key>WorkingDirectory</key>
  <string>$escaped_repo</string>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>EnvironmentVariables</key>
  <dict>
    <key>PATH</key>
    <string>$launch_path</string>
    <key>NAUKRI_CREDENTIALS_FILE</key>
    <string>$escaped_credentials</string>
    <key>NAUKRI_RESUME_DIR</key>
    <string>$escaped_resume_dir</string>
    <key>NAUKRI_LOG_DIR</key>
    <string>$escaped_log</string>
    <key>BASE_URL</key>
    <string>$LOGIN_URL</string>
    <key>HEADLESS</key>
    <string>false</string>
    <key>NAUKRI_MANUAL_VERIFICATION</key>
    <string>true</string>
  </dict>
  <key>StandardOutPath</key>
  <string>$escaped_log/wake-monitor-stdout.log</string>
  <key>StandardErrorPath</key>
  <string>$escaped_log/wake-monitor-stderr.log</string>
</dict>
</plist>
EOF

  plutil -lint "$temporary_plist" >/dev/null ||
    fail "Generated LaunchAgent plist is invalid: $temporary_plist"
  plutil -lint "$temporary_wake_plist" >/dev/null ||
    fail "Generated wake-monitor LaunchAgent plist is invalid: $temporary_wake_plist"
  chmod 600 "$temporary_plist"
  chmod 600 "$temporary_wake_plist"
  mv -f "$temporary_plist" "$PLIST_PATH" ||
    fail "Could not install $PLIST_PATH"
  mv -f "$temporary_wake_plist" "$WAKE_PLIST_PATH" ||
    fail "Could not install $WAKE_PLIST_PATH"

  if [ ! -f "$STATE_DIR/last-trigger-epoch" ] &&
    [ -f "$STATE_DIR/last-scheduled-date" ]; then
    last_scheduled_date="$(cat "$STATE_DIR/last-scheduled-date")"
    if [ "$last_scheduled_date" = "$(date '+%Y-%m-%d')" ]; then
      printf '%s\n' "$(date '+%s')" > "$STATE_DIR/last-trigger-epoch.tmp.$$"
      mv "$STATE_DIR/last-trigger-epoch.tmp.$$" "$STATE_DIR/last-trigger-epoch" ||
        fail "Could not migrate the existing Naukri run guard."
    fi
  fi

  local launch_domain
  launch_domain="gui/$(id -u)"
  for agent_label in "$LABEL" "$WAKE_LABEL"; do
    if launchctl print "$launch_domain/$agent_label" >/dev/null 2>&1; then
      launchctl bootout "$launch_domain/$agent_label" ||
        fail "Could not unload the existing LaunchAgent $agent_label."
    fi
  done
  launchctl bootstrap "$launch_domain" "$PLIST_PATH" ||
    fail "Could not load $PLIST_PATH"
  launchctl bootstrap "$launch_domain" "$WAKE_PLIST_PATH" ||
    fail "Could not load $WAKE_PLIST_PATH"
  printf 'Installed and enabled: daily at 8:00 AM, at user login, and after each lid-open/system wake.\n'
  printf 'A 60-second overlap guard prevents duplicate browsers for simultaneous wake/calendar triggers.\n'
  printf 'If the Mac is asleep at 8:00, launchd runs the missed calendar event after wake.\n'
  printf 'Logs: %s\n' "$LOG_DIR"
}

uninstall_schedule() {
  local launch_domain agent_label
  launch_domain="gui/$(id -u)"
  for agent_label in "$LABEL" "$WAKE_LABEL"; do
    if launchctl print "$launch_domain/$agent_label" >/dev/null 2>&1; then
      launchctl bootout "$launch_domain/$agent_label" ||
        fail "Could not unload the LaunchAgent $agent_label."
    fi
  done
  [ ! -e "$PLIST_PATH" ] || rm -f "$PLIST_PATH" ||
    fail "Could not remove $PLIST_PATH"
  [ ! -e "$WAKE_PLIST_PATH" ] || rm -f "$WAKE_PLIST_PATH" ||
    fail "Could not remove $WAKE_PLIST_PATH"
  [ ! -e "$WAKE_MONITOR_BIN" ] || rm -f "$WAKE_MONITOR_BIN" ||
    fail "Could not remove the compiled wake monitor."
  printf 'Naukri schedule and lid-wake monitor removed.\n'
}

case "${1:-}" in
  --install-schedule)
    install_schedule
    ;;
  --uninstall-schedule)
    uninstall_schedule
    ;;
  --status)
    copy_legacy_logs
    if launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1; then
      printf 'Naukri LaunchAgent is loaded: %s\n' "$PLIST_PATH"
    else
      printf 'Naukri LaunchAgent is not loaded.\n'
    fi
    if launchctl print "gui/$(id -u)/$WAKE_LABEL" >/dev/null 2>&1; then
      printf 'Lid-wake monitor is loaded: %s\n' "$WAKE_PLIST_PATH"
    else
      printf 'Lid-wake monitor is not loaded.\n'
    fi
    prune_logs
    run_count=0
    if [ -d "$LOG_DIR" ]; then
      run_count="$(find "$LOG_DIR" -type f -name 'run-[0-9]*.log' | wc -l | tr -d '[:space:]')"
    fi
    printf 'Local test runs recorded in the last 7 days: %s\n' "$run_count"
    if [ -f "$LOG_DIR/run-history.log" ]; then
      chmod 600 "$LOG_DIR/run-history.log" ||
        fail "Could not secure the Naukri run history."
      printf 'Lifetime completed runs: %s\n' \
        "$(wc -l < "$LOG_DIR/run-history.log" | tr -d '[:space:]')"
    else
      printf 'Lifetime completed runs: 0\n'
    fi
    printf 'Permanent one-line history: %s/run-history.log\n' "$LOG_DIR"
    printf 'Per-run logs: %s/run-*.log\n' "$LOG_DIR"
    printf 'Wake-monitor logs: %s/wake-monitor-*.log\n' "$LOG_DIR"
    ;;
  --scheduled)
    run_triggered_once launchd
    ;;
  --wake)
    run_triggered_once lid-wake
    ;;
  --help|-h)
    usage
    ;;
  "")
    if run_test_logged manual manual; then
      result=0
    else
      result=$?
    fi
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
