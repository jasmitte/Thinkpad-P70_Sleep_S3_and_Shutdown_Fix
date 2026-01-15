#!/bin/bash

# ThinkPad P70 Shutdown & S3 Sleep Fixer
# Targeted for Linux Mint 22.2 / Ubuntu 24.04
# Author: Anders (via Gemini CLI)

set -e

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root (sudo ./fix_shutdown_sleep.sh)"
  exit 1
fi

echo "Starting ThinkPad P70 Power Fixes..."

# 1. Update GRUB Configuration
GRUB_FILE="/etc/default/grub"
BACKUP_FILE="/etc/default/grub.bak.$(date +%F_%T)"
PARAMS="acpi=force intel_iommu=off nvidia-drm.modeset=1 nvidia.NVreg_PreserveVideoMemoryAllocations=1"

echo "Backing up GRUB config to $BACKUP_FILE..."
cp "$GRUB_FILE" "$BACKUP_FILE"

# Check if params already exist to avoid duplication (simple check)
if grep -q "nvidia.NVreg_PreserveVideoMemoryAllocations=1" "$GRUB_FILE"; then
    echo "GRUB parameters appear to be already set. Skipping modification."
else
    echo "Appending kernel parameters..."
    # This sed command appends the params to the existing GRUB_CMDLINE_LINUX_DEFAULT line
    # It assumes the line ends with a quote.
    sed -i "s/GRUB_CMDLINE_LINUX_DEFAULT=\"\(.*\)\"/GRUB_CMDLINE_LINUX_DEFAULT=\"\1 $PARAMS\"/" "$GRUB_FILE"
    echo "Updating GRUB..."
    update-grub
fi

# 2. Fix Nvidia VRAM Temporary Path
NVIDIA_CONF="/etc/modprobe.d/nvidia-graphics-drivers-kms.conf"
if [ -f "$NVIDIA_CONF" ]; then
    echo "Checking Nvidia configuration for correct TemporaryFilePath..."
    if grep -q "NVreg_TemporaryFilePath=/var$" "$NVIDIA_CONF"; then
        echo "Fixing incorrect TemporaryFilePath in $NVIDIA_CONF..."
        sed -i 's|NVreg_TemporaryFilePath=/var$|NVreg_TemporaryFilePath=/var/tmp|' "$NVIDIA_CONF"
        echo "Updating initramfs..."
        update-initramfs -u
    elif grep -q "NVreg_TemporaryFilePath=/var/tmp" "$NVIDIA_CONF"; then
         echo "TemporaryFilePath already set correctly."
    else
         echo "Appending TemporaryFilePath to $NVIDIA_CONF..."
         echo "options nvidia NVreg_TemporaryFilePath=/var/tmp" >> "$NVIDIA_CONF"
         echo "Updating initramfs..."
         update-initramfs -u
    fi
else
    echo "Nvidia config file not found. Creating /etc/modprobe.d/nvidia-power-fix.conf..."
    echo "options nvidia NVreg_TemporaryFilePath=/var/tmp" > /etc/modprobe.d/nvidia-power-fix.conf
    echo "Updating initramfs..."
    update-initramfs -u
fi

# 3. Enable Nvidia Services
echo "Enabling Nvidia power management services..."
systemctl enable nvidia-suspend.service
systemctl enable nvidia-hibernate.service
systemctl enable nvidia-resume.service

echo "--------------------------------------------------------"
echo "Fixes applied successfully."
echo "Please REBOOT your system to activate the changes."
echo "After reboot, verify S3 sleep by running: cat /sys/power/mem_sleep"
echo "Expected output: s2idle [deep]"
echo "--------------------------------------------------------"
