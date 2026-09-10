#!/bin/bash
# watchdog_loop.sh - Monitor llama-stack.service and trigger reset on failure

# Configuration via environment variables (set in .env or systemd)
SERVICE_NAME="llama-stack.service"
RESET_SCRIPT="./reset_pcie.sh"
NOTIFY_SCRIPT="./notify_telegram.sh"
ARDUINO_NOTIFY_SCRIPT="./arduino_notify.py"
LOG_FILE="./worker-log.txt"
CHECK_INTERVAL=30  # seconds

# Function to log with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Function to notify the optional Arduino R4 WiFi status LED.
# Best-effort only: never blocks or fails the watchdog loop if the Arduino
# hardware/serial port is not present (see arduino_notify.py).
notify_led() {
    local status="$1"
    if [ -f "$ARDUINO_NOTIFY_SCRIPT" ]; then
        python3 "$ARDUINO_NOTIFY_SCRIPT" --status "$status" 2>>"$LOG_FILE" || true
    fi
}

# Function to check for OOM in dmesg (since last check)
check_oom() {
    # Use dmesg -t to get timestamps, grep for OOM kill messages
    # We'll check since last run by storing the last dmesg timestamp in a file
    local last_check_file="/tmp/watchdog_last_dmesg_check"
    local current_dmesg=$(dmesg -t | grep -i "out of memory\|kill process.*llama\|oom-kill\|oom killer")
    if [ -z "$current_dmesg" ]; then
        return 1
    fi
    # If we have a previous check, compare to avoid repeated alerts
    if [ -f "$last_check_file" ]; then
        local last_dmesg=$(cat "$last_check_file")
        if [ "$current_dmesg" = "$last_dmesg" ]; then
            return 1
        fi
    fi
    echo "$current_dmesg" > "$last_check_file"
    return 0
}

log "Watchdog loop started for service $SERVICE_NAME"

while true; do
    # Check service status
    if ! systemctl is-active --quiet "$SERVICE_NAME"; then
        log "Service $SERVICE_NAME is not active. Triggering reset."
        notify_led "error"
        "$RESET_SCRIPT"
        "$NOTIFY_SCRIPT" "ALERT: Service $SERVICE_NAME was not active. Reset triggered."
        sleep $CHECK_INTERVAL
        continue
    fi

    if systemctl is-failed --quiet "$SERVICE_NAME"; then
        log "Service $SERVICE_NAME has failed. Triggering reset."
        notify_led "error"
        "$RESET_SCRIPT"
        "$NOTIFY_SCRIPT" "ALERT: Service $SERVICE_NAME has failed. Reset triggered."
        sleep $CHECK_INTERVAL
        continue
    fi

    # Check for OOM conditions
    if check_oom; then
        log "OOM condition detected in dmesg. Triggering reset."
        notify_led "error"
        "$RESET_SCRIPT"
        "$NOTIFY_SCRIPT" "ALERT: OOM detected for $SERVICE_NAME. Reset triggered."
        sleep $CHECK_INTERVAL
        continue
    fi

    # Service is healthy
    notify_led "ok"
    sleep $CHECK_INTERVAL
done