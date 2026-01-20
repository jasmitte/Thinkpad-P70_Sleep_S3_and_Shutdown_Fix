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

# 1. Update GRUB Configuration (Basic kernel parameters only)
# Removed 'nvidia.NVreg_PreserveVideoMemoryAllocations=1' as it causes crashes
GRUB_FILE="/etc/default/grub"
BACKUP_FILE="/etc/default/grub.bak.$(date +%F_%T)"
PARAMS="acpi=force intel_iommu=off nvidia-drm.modeset=1"

echo "Backing up GRUB config to $BACKUP_FILE..."
cp "$GRUB_FILE" "$BACKUP_FILE"

# Check if params already exist
if grep -q "nvidia-drm.modeset=1" "$GRUB_FILE" && grep -q "acpi=force" "$GRUB_FILE"; then
    echo "Basic GRUB parameters appear to be present."
else
    echo "Appending kernel parameters..."
    sed -i "s/GRUB_CMDLINE_LINUX_DEFAULT=\"\(.*\)\"/GRUB_CMDLINE_LINUX_DEFAULT=\"\1 $PARAMS\"/" "$GRUB_FILE"
    echo "Updating GRUB..."
    update-grub
fi

# Ensure the OLD crash-prone parameter is removed from GRUB if present
if grep -q "nvidia.NVreg_PreserveVideoMemoryAllocations=1" "$GRUB_FILE"; then
    echo "Removing legacy crash-prone parameter from GRUB..."
    sed -i 's/ nvidia.NVreg_PreserveVideoMemoryAllocations=1//g' "$GRUB_FILE"
    update-grub
fi


# 2. EXPLICITLY Disable Nvidia Memory Preservation & Fix Paths
# We disable memory preservation to stop the driver from trying to dump VRAM to disk (which hangs)
echo "Configuring Nvidia options..."

POWER_CONF="/etc/modprobe.d/nvidia-power-management.conf"
KMS_CONF="/etc/modprobe.d/nvidia-graphics-drivers-kms.conf"

# Force Disable Preservation
echo "options nvidia NVreg_PreserveVideoMemoryAllocations=0" > "$POWER_CONF"

# Ensure TemporaryFilePath is valid (even if we aren't using it, it's good hygiene)
if [ -f "$KMS_CONF" ]; then
    if grep -q "NVreg_PreserveVideoMemoryAllocations=1" "$KMS_CONF"; then
        # Comment out the enable line if it exists in the KMS conf
        sed -i 's/^options nvidia NVreg_PreserveVideoMemoryAllocations=1/# options nvidia NVreg_PreserveVideoMemoryAllocations=1/' "$KMS_CONF"
    fi
    
    if ! grep -q "NVreg_TemporaryFilePath=/var/tmp" "$KMS_CONF"; then
        echo "options nvidia NVreg_TemporaryFilePath=/var/tmp" >> "$KMS_CONF"
    fi
else
    echo "options nvidia NVreg_TemporaryFilePath=/var/tmp" >> "$KMS_CONF"
fi

echo "Updating initramfs..."
update-initramfs -u

# 3. Disable Nvidia Systemd Services
# These services try to coordinate the VRAM save/restore. Since that's broken, we kill them.
echo "Disabling Nvidia power management services..."
systemctl disable --now nvidia-suspend.service 2>/dev/null || true
systemctl disable --now nvidia-hibernate.service 2>/dev/null || true
systemctl disable --now nvidia-resume.service 2>/dev/null || true

# 4. Disable Legacy/Fallback Nvidia Script
# This script blindly tries to call the resume logic even if services are disabled.
LEGACY_SCRIPT="/lib/systemd/system-sleep/nvidia"
if [ -f "$LEGACY_SCRIPT" ] && [ -x "$LEGACY_SCRIPT" ]; then
    echo "Disabling legacy Nvidia sleep script ($LEGACY_SCRIPT)..."
    chmod -x "$LEGACY_SCRIPT"
fi

echo "--------------------------------------------------------"
echo "Fixes applied successfully."
echo "Please REBOOT your system to activate the changes."
echo "After reboot, S3 sleep and Shutdown should work reliably."
echo "--------------------------------------------------------"