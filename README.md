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
1.  **The Shutdown Hang:** Every time I tried to shut down, the system would just hang. The screen would go black, but the fans would keep spinning and the keyboard backlight stayed on. I had to force it to turn off manually, which is never ideal. It turned out to be a conflict between ACPI and my Nvidia drivers.
2.  **S3 Sleep (Suspend-to-RAM) Failure:** When I'd put the laptop to sleep (S3/Deep sleep), I couldn't get it to wake up properly. I'd just get a black screen because (I think)) the video memory wasn't being preserved correctly.
3.  **Nvidia Suspend Loop:** Even after enabling video memory preservation, the system would sometimes fail to suspend, retrying multiple times before succeeding or failing completely. Logs showed `NVRM: System Power Management attempted without driver procfs suspend interface`. This was caused by the Nvidia driver trying to save VRAM to `/var` (which is a directory) instead of a specific temporary file path.

## How I Fixed It
I found that the solution involves a combination of specific kernel parameters, enabling Nvidia-specific systemd services, and fixing the VRAM temporary path.

### The Automated Way
I wrote a script to automate all of this for myself. You can use it too:
1.  Clone this repository.
2.  Run the script with sudo:
    ```bash
    chmod +x fix_shutdown_sleep.sh
    sudo ./fix_shutdown_sleep.sh
    ```
3.  **Reboot** the system.

### If You Prefer Doing It Manually
Here are the steps I took:

1.  **Updating GRUB:**
    I edited `/etc/default/grub` and appended these parameters to `GRUB_CMDLINE_LINUX_DEFAULT`:
    ```text
    acpi=force intel_iommu=off nvidia-drm.modeset=1 nvidia.NVreg_PreserveVideoMemoryAllocations=1
    ```
2.  **Applying the Changes:**
    ```bash
    sudo update-grub
    ```
3.  **Fixing Nvidia VRAM Path:**
    The driver defaults to `/var` which causes errors. It needs to be set to `/var/tmp`.
    I edited `/etc/modprobe.d/nvidia-graphics-drivers-kms.conf` (or created a new file in `/etc/modprobe.d/`) to include:
    ```text
    options nvidia NVreg_TemporaryFilePath=/var/tmp
    ```
    Then update the initramfs:
    ```bash
    sudo update-initramfs -u
    ```

4.  **Enabling Nvidia Services:**
    I had to make sure these services were active to handle the power transitions:
    ```bash
    sudo systemctl enable nvidia-suspend.service
    sudo systemctl enable nvidia-hibernate.service
    sudo systemctl enable nvidia-resume.service
    ```
5.  **Rebooting.**

## Verification
Once I rebooted, I verified the sleep mode by running:
```bash
cat /sys/power/mem_sleep
```
I confirmed that `[deep]` was selected, which meant S3 sleep was finally working as intended.
