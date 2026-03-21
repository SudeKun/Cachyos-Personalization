#!/bin/bash
# btrfs-limine-hibernate-pro.sh
# Complete Auto-RAM Detection + Swap Management + Hibernation Logic

if [ "$EUID" -ne 0 ]; then
  echo "Error: Please run this script with sudo."
  exit 1
fi

echo "--- [1/7: Detecting System RAM] ---"
# Get total RAM in megabytes
TOTAL_RAM_MB=$(free -m | awk '/^Mem:/{print $2}')
# Calculate Swap = RAM + 2048MB (2GB) for safety margin
REQUIRED_SWAP_MB=$((TOTAL_RAM_MB + 2048))
SWAP_SIZE="${REQUIRED_SWAP_MB}M"

echo "Detected RAM: ${TOTAL_RAM_MB}MB"
echo "Target Swap Size: ${SWAP_SIZE}"

SWAP_MOUNT="/swap"
SWAP_FILE="$SWAP_MOUNT/swapfile"

echo "--- [2/7: Pre-Flight Kernel Check] ---"
if ! grep -q "disk" /sys/power/state; then
    echo "Warning: Kernel/BIOS might not support hibernation (disk mode)."
fi

echo "--- [3/7: BTRFS Swapfile Allocation] ---"
if ! findmnt "$SWAP_MOUNT" > /dev/null; then
    echo "Error: $SWAP_MOUNT not mounted. Is the @swap subvolume in /etc/fstab?"
    exit 1
fi

# Deactivating and recreating to ensure fresh NOCOW extents
swapoff "$SWAP_FILE" 2>/dev/null
rm -f "$SWAP_FILE"

truncate -s 0 "$SWAP_FILE"
chattr +C "$SWAP_FILE"        # Force NOCOW (Disable Copy-on-Write)
btrfs property set "$SWAP_FILE" compression "" 
fallocate -l "$SWAP_SIZE" "$SWAP_FILE"
chmod 600 "$SWAP_FILE"
mkswap "$SWAP_FILE"
swapon "$SWAP_FILE"
echo "Swapfile ready: $SWAP_SIZE at $SWAP_FILE"

echo "--- [4/7: Calculating Mapping Data] ---"
UUID=$(findmnt -no UUID -T "$SWAP_FILE")
OFFSET=$(btrfs inspect-internal map-swapfile -r "$SWAP_FILE")
echo "Target UUID: $UUID | Offset: $OFFSET"

echo "--- [5/7: Configuring mkinitcpio & Limine] ---"
# Inject 'resume' hook
if ! grep -q "resume" /etc/mkinitcpio.conf; then
    sed -i 's/\(udev \)/\1resume /' /etc/mkinitcpio.conf
    echo "Added 'resume' hook to mkinitcpio."
fi

# Patch Limine Config
LIMINE_FILE=$(find /boot -name "limine.conf" | head -n 1)
if [ -n "$LIMINE_FILE" ]; then
    # Clean old entries
    sed -i -E 's/ ?resume=UUID=[^ ]+//g; s/ ?resume_offset=[^ ]+//g; s/ ?mem_sleep_default=[^ ]+//g' "$LIMINE_FILE"
    # Append new parameters to the cmdline
    sed -i "/cmdline:/ s/$/ resume=UUID=$UUID resume_offset=$OFFSET mem_sleep_default=deep/" "$LIMINE_FILE"
    echo "Limine configuration patched: $LIMINE_FILE"
else
    echo "Critical: limine.conf not found!"
    exit 1
fi

echo "--- [6/7: Filesystem Scrub & Initramfs Rebuild] ---"
echo "Starting BTRFS scrub (Waiting for completion...)"
btrfs scrub start -B /
mkinitcpio -P

echo "--- [7/7: Final Validation Test] ---"
if grep -q "resume=UUID=$UUID" "$LIMINE_FILE" && grep -q "resume_offset=$OFFSET" "$LIMINE_FILE"; then
    echo "SUCCESS: Configuration verified in limine.conf."
else
    echo "ERROR: Configuration mismatch detected in limine.conf!"
    exit 1
fi

echo "--------------------------------------------------"
echo "Done! Your system is now hibernation-ready."
echo "Auto-detected RAM and configured ${SWAP_SIZE} swap."
echo "Please reboot before testing 'systemctl hibernate'."