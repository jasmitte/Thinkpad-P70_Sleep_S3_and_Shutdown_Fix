# My ThinkPad P70 Linux Power Fixes

I've been working on getting my Lenovo ThinkPad P70 running perfectly with Linux Mint 22.2. While it's a decent machine, I ran into some frustrating power-related issues that I wanted to document and share for anyone else in the same boat.

## My System Specifications
- **Laptop:** Lenovo ThinkPad P70
- **OS:** Linux Mint 22.2 (Wilma)
- **Kernel:** 6.14.0-37-generic
- **CPU/iGPU:** Intel Corporation HD Graphics P530
- **dGPU:** NVIDIA Corporation GM204GLM [Quadro M5000M]
- **Firmware:** N1DETC3W (Version 2.49, 2024-03-18)

## The Issues I Encountered
I noticed three critical problems on modern Linux kernels:
1.  **The Shutdown Hang:** Every time I tried to shut down, the system would just hang. The screen would go black, but the fans would keep spinning and the keyboard backlight stayed on. I had to force it to turn off manually.
2.  **S3 Sleep (Suspend-to-RAM) Failure:** The system would fail to resume from sleep, or enter a "suspend loop" where it tried repeatedly to sleep and failed.
3.  **Nvidia Driver Crashes:** Logs showed `NVRM: System Power Management attempted without driver procfs suspend interface` and `nvidia-suspend.service` crashing with `Signal 9`. This was caused by the Nvidia driver failing to save VRAM to disk, even with correct paths configured.

## The Solution (Stability over "Perfection")
Initially, I tried to make the Nvidia VRAM save/restore work (by fixing paths), but it proved unstable on this hardware/driver combination. 

**The reliable fix was to explicitly DISABLE Nvidia's power management features.**

By stopping the Nvidia driver from trying to be "smart" about saving video memory, the system lets the standard Linux kernel handle the power state, which works perfectly for S3 Sleep and Shutdown.

### The Automated Way
I wrote a script to automate all of this for myself. You can use it too:
1.  Clone this repository.
2.  Run the script with sudo:
    ```bash
    chmod +x fix_shutdown_sleep.sh
    sudo ./fix_shutdown_sleep.sh
    ```
3.  **Reboot** the system.

### Manual Steps (What the script does)

1.  **Kernel Parameters:**
    Edit `/etc/default/grub` and ensure `GRUB_CMDLINE_LINUX_DEFAULT` includes:
    ```text
    acpi=force intel_iommu=off nvidia-drm.modeset=1
    ```
    (Crucially, **remove** `nvidia.NVreg_PreserveVideoMemoryAllocations=1` if present).

2.  **Disable Nvidia Memory Preservation:**
    Create/Edit `/etc/modprobe.d/nvidia-power-management.conf`:
    ```text
    options nvidia NVreg_PreserveVideoMemoryAllocations=0
    ```
    Then run:
    ```bash
    sudo update-initramfs -u
    ```

3.  **Disable Nvidia Services:**
    Prevent the driver services from interfering:
    ```bash
    sudo systemctl disable --now nvidia-suspend.service
    sudo systemctl disable --now nvidia-hibernate.service
    sudo systemctl disable --now nvidia-resume.service
    ```

4.  **Disable Legacy Script:**
    There is a fallback script that might force the resume logic anyway. Make it non-executable:
    ```bash
    sudo chmod -x /lib/systemd/system-sleep/nvidia
    ```

5.  **Reboot.**

## Verification
After rebooting:
- **Shutdown:** Should happen cleanly in seconds.
- **Sleep:** Closing the lid or selecting "Suspend" should work, and opening the lid/pressing power should wake it up instantly.