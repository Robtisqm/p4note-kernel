# p4note-kernel

Рецепты, патчи и скрипты установки ядра для Samsung Galaxy Note 10.1 (p4note,
Exynos 4412) на mainline Linux 7.3.8.

## Состав

- `pmaports/linux-exynos4/` — APKBUILD, `config-exynos4.armv7` и патчи `0001`–`0020`:
  BTF, лимит ATAGS, camera/ISP, `fw_devlink`, WM1811 FLL1, DTS p4note, ISA1200
  haptic, OPP CPU/GPU (1.6/1.7 ГГц, без 1.8), поворот панели, Lima polling,
  USB device-mode PHY/pinctrl, ориентация DPI, пины USB device-mode.
- `pmaports/linux-postmarketos-exynos4-7.3/` — рецепт для ядра pmOS 7.3.8
  (`7.3.8-postmarketos-exynos4`).
- `arch/PKGBUILD` — рецепт Arch Linux ARM для `7.3.8-exynos4`; конфиг и патчи
  берутся из `../pmaports/linux-exynos4`.
- `scripts/install-arch.sh`, `install-pmos.sh` — установка готового бандла
  (`zImage`, `dtb`, `modules.tar.zst`, initramfs, config) в launcher-store с
  бэкапом; BOOT, `default` и `last-ok` не меняются, ребута нет.
- `scripts/build-full-initramfs.sh` — сборка расширенного initramfs pmOS 7.3.8
  (610 модулей + прошивки BCM4334/MFC/FIMC-IS + `p4note-camera.conf`).

Исходные деревья ядра и бинарные прошивки в репозиторий не входят. Патчи
применяются к vanilla `linux-7.3.8.tar.xz`.

Лицензия: GPL-2.0-or-later.
