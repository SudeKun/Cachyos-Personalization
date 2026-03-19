#!/bin/bash
# btrfs-limine-hibernate.sh
# Fixes Suspend-to-Disk for BTRFS + Limine Bootloader (Without systemd)

if [ "$EUID" -ne 0 ]; then
  echo "Error: Please run this script with sudo."
  exit 1
fi

echo "1/4: Fetching BTRFS Swap Offset and Partition UUID..."
SWAP_FILE="/swap/swapfile"
if [ ! -f "$SWAP_FILE" ]; then
    echo "Error: $SWAP_FILE not found. Please create your swap file first."
    exit 1
fi

UUID=$(findmnt -no UUID -T $SWAP_FILE)
OFFSET=$(btrfs inspect-internal map-swapfile -r $SWAP_FILE)
echo "Found UUID: $UUID | Offset: $OFFSET"

echo "2/4: Ensuring 'resume' hook is in mkinitcpio.conf..."
if ! grep -q "resume" /etc/mkinitcpio.conf; then
    sed -i 's/\(block \)/\1resume /' /etc/mkinitcpio.conf
    echo "Added 'resume' hook."
fi

echo "3/4: Updating Limine Kernel Parameters..."
LIMINE_FILE=$(find /boot -name "limine.conf" | head -n 1)
if [ -z "$LIMINE_FILE" ]; then
    echo "Error: Could not find limine.conf in /boot"
    exit 1
fi

# Remove old resume parameters if they exist, then append the new ones
sed -i -E 's/ resume=UUID=[^ ]+//g; s/ resume_offset=[^ ]+//g; s/ mem_sleep_default=[^ ]+//g' "$LIMINE_FILE"
sed -i "s/cmdline: .*/& resume=UUID=$UUID resume_offset=$OFFSET mem_sleep_default=deep/" "$LIMINE_FILE"

echo "4/4: Rebuilding initramfs..."
mkinitcpio -P

echo "----------------------------------------"
echo "Success! Hibernation parameters injected."
echo "Please reboot your system to apply changes."