# p4note-kernel

Kernel recipes, patches and install scripts for the Samsung Galaxy Note 10.1
(`p4note`, Exynos 4412) on mainline Linux 7.3.8.

## Contents

- `pmaports/linux-exynos4/` — postmarketOS APKBUILD, armv7 config and the p4note
  patch set (`0001`–`0020`): BTF, compressed boot ATAGS frame limit, media/MC
  ida_free, Exynos4 camera/ISP, `fw_devlink`, WM1811 FLL1 lock, p4note DTS
  enablement, ISA1200 haptic, CPU/GPU OPP limits (1.6/1.7 GHz, no 1.8 GHz),
  panel rotation, Lima polling property, USB device-mode PHY/pinctrl, DPI
  orientation, and p4note USB device-mode pins.
- `pmaports/linux-postmarketos-exynos4-7.3/` — recipe for the pmOS 7.3.8 kernel
  (`7.3.8-postmarketos-exynos4`).
- `arch/PKGBUILD` — Arch Linux ARM package recipe for `7.3.8-exynos4`; it pulls
  `config-exynos4.armv7` and the patches from `../pmaports/linux-exynos4`.
- `scripts/install-arch.sh`, `install-pmos.sh` — install a prebuilt kernel bundle
  (zImage, dtb, modules.tar.zst, initramfs, config) into the launcher store and
  create a backup; they do not touch BOOT, `/boot/p4note/default` or reboot.
- `scripts/build-full-initramfs.sh` — builds the enlarged pmOS 7.3.8 initramfs
  (all 610 modules + BCM4334/MFC/FIMC-IS firmware + `p4note-camera.conf`).

Full kernel source trees and binary firmware are not included. Apply the patches
to vanilla `linux-7.3.8.tar.xz`.

See [README_RU.md](README_RU.md) for details (Russian).

## License

GPL-2.0-or-later — see [LICENSE](LICENSE).
