#!/bin/bash
# btrfs-limine-hibernate.sh
# Fixes Suspend-to-Disk for BTRFS + Limine Bootloader
# Optimized for Isolated Swap Subvolumes

if [ "$EUID" -ne 0 ]; then
  echo "Error: Please run this script with sudo."
  exit 1
fi

# 1/4: Fetching BTRFS Swap Offset and Partition UUID
# Note: Since we moved the swapfile to /swap/swapfile (on subvol=@swap)
# we fetch the UUID of the underlying partition.
SWAP_FILE="/swap/swapfile"

if [ ! -f "$SWAP_FILE" ]; then
    echo "Error: $SWAP_FILE not found. Ensure @swap subvolume is mounted to /swap."
    exit 1
fi

echo "1/4: Calculating BTRFS Swap Offset and UUID..."

# Get the UUID of the device holding the swapfile
UUID=$(findmnt -no UUID -T "$SWAP_FILE")
# Get the physical offset required for Btrfs hibernation
OFFSET=$(btrfs inspect-internal map-swapfile -r "$SWAP_FILE")

if [ -z "$OFFSET" ] || [ -z "$UUID" ]; then
    echo "Error: Failed to retrieve UUID or Offset. Is the filesystem Btrfs?"
    exit 1
fi

echo "Found UUID: $UUID | Offset: $OFFSET"

# 2/4: Ensuring 'resume' hook is in mkinitcpio.conf
echo "2/4: Checking mkinitcpio hooks..."
if ! grep -q "resume" /etc/mkinitcpio.conf; then
    # Adds 'resume' after 'udev' or 'base' to ensure it's early enough
    sed -i 's/\(udev \)/\1resume /' /etc/mkinitcpio.conf
    echo "Added 'resume' hook to /etc/mkinitcpio.conf."
else
    echo "'resume' hook already exists."
fi

# 3/4: Updating Limine Kernel Parameters
echo "3/4: Patching limine.conf..."
LIMINE_FILE=$(find /boot -name "limine.conf" | head -n 1)

if [ -z "$LIMINE_FILE" ]; then
    echo "Error: Could not find limine.conf in /boot."
    exit 1
fi

# Clean up existing parameters to prevent duplicates
sed -i -E 's/ ?resume=UUID=[^ ]+//g' "$LIMINE_FILE"
sed -i -E 's/ ?resume_offset=[^ ]+//g' "$LIMINE_FILE"
sed -i -E 's/ ?mem_sleep_default=[^ ]+//g' "$LIMINE_FILE"

# Append new parameters to the end of the cmdline: line
# This regex targets the line starting with 'cmdline:' and appends the new values
sed -i "/cmdline:/ s/$/ resume=UUID=$UUID resume_offset=$OFFSET mem_sleep_default=deep/" "$LIMINE_FILE"

echo "Parameters injected into $LIMINE_FILE"

# 4/4: Rebuilding initramfs
echo "4/4: Rebuilding initramfs (mkinitcpio -P)..."
mkinitcpio -P

echo "--------------------------------------------------"
echo "Success! Hibernation configured."
echo "UUID: $UUID"
echo "Offset: $OFFSET"
echo "Please reboot to verify hibernation support."