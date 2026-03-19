# CachyOS Personalization & Fixes

A collection of scripts and tweaks for a highly customized CachyOS environment, specifically geared toward non-systemd setups using the Limine bootloader and BTRFS.

## 🔋 BTRFS + Limine Hibernation Fix (No Systemd)

Getting Linux to correctly suspend-to-disk (hibernate) using a BTRFS swap file can be incredibly tricky, especially when you aren't using `systemd-logind` to manage power states and Limine to boot.

This script automates the fix by:
1. Automatically finding your exact BTRFS Swap Offset and Partition UUID.
2. Injecting the necessary `resume`, `resume_offset`, and `mem_sleep_default=deep` parameters directly into your active `limine.conf`.
3. Adding the `resume` hook to `mkinitcpio` and rebuilding your boot image.

### Prerequisites
* CachyOS (or Arch Linux)
* BTRFS filesystem
* A pre-created swap file located at `/swap/swapfile`
* Limine Bootloader

### Quick Start (One-Line Execution)
To download and run the hibernation fix instantly, paste this into your terminal:

```bash
curl -sSL [https://raw.githubusercontent.com/YOUR-USERNAME/cachyos-personalization/main/power-management/btrfs-limine-hibernate.sh](https://raw.githubusercontent.com/YOUR-USERNAME/cachyos-personalization/main/power-management/btrfs-limine-hibernate.sh) | sudo bash