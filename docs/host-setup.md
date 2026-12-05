# Host setup

This path is for Arch-based CachyOS using Limine and mkinitcpio. Adapt the
bootloader and initramfs commands for another distribution.

## 1. Prepare for rollback

Make a working bootable recovery option and record the current kernel command
line:

```bash
cat /proc/cmdline
efibootmgr
```

Back up existing files before replacing anything in `/etc/modprobe.d`,
`/etc/mkinitcpio.conf.d`, or `/etc/limine-entry-tool.d`.

Enable AMD IOMMU / SVM / virtualization in UEFI. The host must still show its
desktop on the integrated GPU after the NVIDIA driver is disabled.

## 2. Inspect isolation

From the repository:

```bash
./scripts/check-vfio-host.sh
```

The default PCI addresses match the reference Omen. Override them when needed:

```bash
GPU_BDF=0000:02:00.0 AUDIO_BDF=0000:02:00.1 ./scripts/check-vfio-host.sh
```

List all devices in the selected IOMMU group and stop if it includes bridges,
storage, networking, USB, audio, or other devices not intended for the VM.
Never pass only one function of a multifunction GPU group if the driver and
libvirt expect the complete device.

## 3. Install host packages

The reference CachyOS installation used:

```bash
sudo pacman -S --needed \
  qemu-full libvirt virt-manager edk2-ovmf dnsmasq iptables-nft swtpm
sudo systemctl enable --now libvirtd.service
sudo usermod -aG kvm,libvirt "$USER"
```

Log out and back in after changing groups. Enable the libvirt `default` network
only if using NAT networking; the supplied VM instead uses QEMU user networking.

## 4. Install VFIO files

Confirm the vendor/device IDs with `lspci -nn` and edit the copies in `host/`.
For the reference laptop:

```bash
sudo install -m 0644 host/modprobe.d/vfio-pci.conf /etc/modprobe.d/
sudo install -m 0644 host/mkinitcpio.conf.d/vfio.conf \
  /etc/mkinitcpio.conf.d/20-vfio.conf
sudo install -m 0644 host/limine-entry-tool.d/vfio.conf \
  /etc/limine-entry-tool.d/99-vfio.conf
sudo limine-update
```

The Limine snippet adds:

```text
amd_iommu=on iommu=pt
```

The modprobe snippet forces `vfio-pci` to claim `10de:2d19,10de:22eb`. The
soft dependency and early mkinitcpio loading prevent the NVIDIA host driver from
claiming the device first.

Reboot into the stock host.

## 5. Verify the new boot

```bash
./scripts/check-vfio-host.sh
lspci -nnk -s 01:00.0
lspci -nnk -s 01:00.1
lsmod | grep -E 'vfio|kvm'
```

Both NVIDIA functions should report `vfio-pci`. `amdgpu` should continue to own
the Radeon 610M at `07:00.0`. The host should not load `nvidia`, `nvidia_drm`,
or `nvidia_modeset`.

## Rollback

Remove the three installed files, regenerate the boot configuration, and
reboot:

```bash
sudo rm \
  /etc/modprobe.d/vfio-pci.conf \
  /etc/mkinitcpio.conf.d/20-vfio.conf \
  /etc/limine-entry-tool.d/99-vfio.conf
sudo limine-update
sudo reboot
```

This restores normal driver probing, provided no separate NVIDIA-blacklist or
firmware override remains.
