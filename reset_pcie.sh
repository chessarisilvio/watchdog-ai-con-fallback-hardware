#!/bin/bash
# reset_pcie.sh - Reset PCIe lines of Tesla P40 and restart llama-stack.service
# This script is intended to be used in the watchdog AI with fallback hardware project.
# It resets the P40 GPU via PCIe and then restarts the llama-stack service.
#
# Environment variables:
#   PCIE_BUS_P40   - PCIe bus address of the P40 (e.g., 03:00.0). If not set, the script will attempt to auto-detect.
#   PCIE_RESET_CMD - The setpci command to execute for reset (e.g., "0x08=0x0010" to initiate FLR).
#                    If not set, the script will exit with an error.
#
# The script logs to reset_pcie.log in the same directory.

# Exit on any error
set -e

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
LOG_FILE="$SCRIPT_DIR/reset_pcie.log"

# Function to log with timestamp
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# Function to log error and exit
error_exit() {
    log "ERROR: $*"
    exit 1
}

# Determine PCIe bus address
if [ -n "$PCIE_BUS_P40" ]; then
    BUS="$PCIE_BUS_P40"
    log "Using PCIE_BUS_P40 from environment: $BUS"
else
    # Auto-detect Tesla P40 (assuming it's the only Tesla P40 or the one we want)
    # Use lspci to find the device. We look for "Tesla P40" in the description.
    # Note: lspci output format: Bus:Device.Function  Vendor:Device  Description
    # We extract the bus address (first field) for lines containing "Tesla P40"
    BUS=$(lspci -nn | grep -i "tesla p40" | head -n1 | awk '{print $1}')
    if [ -z "$BUS" ]; then
        error_exit "Failed to auto-detect Tesla P40 PCIe bus. Set PCIE_BUS_P40 environment variable."
    fi
    log "Auto-detected Tesla P40 at bus: $BUS"
fi

# Check if reset command is provided
if [ -z "$PCIE_RESET_CMD" ]; then
    error_exit "PCIE_RESET_CMD environment variable not set. Example: PCIE_RESET_CMD='0x08=0x0010' (for FLR)"
fi

log "Resetting PCIe device at bus $BUS with command: setpci -s $BUS $PCIE_RESET_CMD"

# Execute the reset command
if ! setpci -s "$BUS" "$PCIE_RESET_CMD"; then
    error_exit "setpci command failed for bus $BUS"
fi

log "PCIe reset completed successfully for bus $BUS"

# Restart the llama-stack service (user service)
log "Restarting llama-stack.service..."
if ! systemctl --user restart llama-stack.service; then
    error_exit "Failed to restart llama-stack.service"
fi

log "llama-stack.service restarted successfully"

log "Reset and restart sequence completed."

exit 0