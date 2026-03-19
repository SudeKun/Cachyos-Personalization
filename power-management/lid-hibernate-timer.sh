#!/bin/bash
# lid-hibernate-timer.sh
# Waits 5 minutes after lid close, then triggers hibernation.

# Wait 300 seconds (5 minutes)
sleep 300

# Check if the lid is still closed using ACPI state
if grep -q "closed" /proc/acpi/button/lid/*/state; then
    echo "Lid still closed. Triggering hibernation..."
    echo disk | tee /sys/power/state
else
    echo "Lid was opened. Canceling hibernation."
    exit 0
fi