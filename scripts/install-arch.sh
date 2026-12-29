#!/bin/bash
# Install p4note kernel 7.3.8-exynos4 into Arch Linux ARM (from launcher store).
# Does NOT flash BOOT, reboot, or change /boot/p4note/default.
set -euo pipefail

KREL="7.3.8-exynos4"
DIR="$(cd "$(dirname "$0")" && pwd)"
BACKUP="/root/p4note-${KREL}-backup-$(date +%Y%m%d-%H%M%S)"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
for f in zImage dtb modules.tar.zst config-exynos4; do
    [ -f "$DIR/$f" ] || { echo "missing $DIR/$f" >&2; exit 1; }
done
[ -d "$DIR/arch-overlay" ] || { echo "missing $DIR/arch-overlay" >&2; exit 1; }
command -v zstd >/dev/null 2>&1 || { echo "zstd not found (needed to unpack modules.tar.zst)" >&2; exit 1; }

. /etc/os-release 2>/dev/null || true
echo "== target: ${PRETTY_NAME:-unknown} =="

mkdir -p "$BACKUP"
echo "[1/7] modules -> /usr/lib/modules/$KREL"
if [ -d "/usr/lib/modules/$KREL" ]; then
    mv "/usr/lib/modules/$KREL" "$BACKUP/modules-$KREL"
fi
tar -I zstd -xf "$DIR/modules.tar.zst" -C /usr/lib/modules
[ -d "/usr/lib/modules/$KREL/kernel" ] || { echo "modules archive did not create $KREL" >&2; exit 1; }
if command -v depmod >/dev/null 2>&1; then
    depmod -a "$KREL"
elif [ -x /sbin/depmod ]; then
    /sbin/depmod -a "$KREL"
fi
# Quick sanity: expected modules exist and carry the right vermagic.
for m in snd-soc-midas-wm1811 snd-soc-wm8994 isa1200 zram; do
    modfile=$(find "/usr/lib/modules/$KREL" -name "${m}.ko*" -print -quit || true)
    [ -n "$modfile" ] || { echo "missing module $m in $KREL" >&2; exit 1; }
done
if command -v modinfo >/dev/null 2>&1; then
    v=$(modinfo -F vermagic "/usr/lib/modules/$KREL/kernel/fs/ext4/ext4.ko.zst" 2>/dev/null || modinfo -F vermagic "$(find "/usr/lib/modules/$KREL" -name 'ext4.ko*' | head -1)")
    echo "    vermagic: $v"
    case "$v" in "$KREL "*) ;; *) echo "bad vermagic" >&2; exit 1;; esac
fi

echo "[2/7] audio / UCM / firmware overlay (from postmarketOS 7.3.8)"
while IFS= read -r -d '' f; do
    rel="${f#"$DIR/arch-overlay/"}"
    dst="/$rel"
    if [ -e "$dst" ] && [ ! -e "$BACKUP/overlay/$rel" ]; then
        mkdir -p "$BACKUP/overlay/$(dirname "$rel")"
        cp -a "$dst" "$BACKUP/overlay/$rel"
    fi
    install -D -m "$(stat -c %a "$f")" "$f" "$dst"
done < <(find "$DIR/arch-overlay" -type f -print0)
# firmware for MFC under /lib/firmware as well (some tools look there)
if [ -d /lib/firmware ] && [ ! -e /lib/firmware/s5p-mfc.fw ]; then
    cp -a /usr/lib/firmware/s5p-mfc.fw /lib/firmware/s5p-mfc.fw
fi

echo "[3/7] locate launcher store"
STORE=""
for d in /boot/p4note /p4note; do
    if [ -d "$d" ]; then STORE="$d"; break; fi
done
if [ -z "$STORE" ]; then
    STORE=/boot/p4note
    mkdir -p "$STORE"
fi
echo "    store: $STORE"

echo "[4/7] install zImage + dtb"
TARGET="$STORE/arch-7.3.8"
mkdir -p "$TARGET"
OLDCMD=""
if [ -d "$TARGET" ] && [ -f "$TARGET/cmdline" ]; then OLDCMD="$TARGET/cmdline"; fi
if [ -z "$OLDCMD" ]; then
    for c in "$STORE"/arch*/cmdline; do
        [ -f "$c" ] && { OLDCMD="$c"; break; }
    done
fi
cp "$DIR/zImage" "$TARGET/zImage"
cp "$DIR/dtb" "$TARGET/dtb"
cp "$DIR/config-exynos4" "$TARGET/config"
if [ -n "$OLDCMD" ] && [ -f "$OLDCMD" ]; then
    cp -a "$OLDCMD" "$TARGET/cmdline"
else
    printf '%s\n' 'console=tty1 root=LABEL=ARCH_ROOT rw rootfstype=ext4 rootwait loglevel=7' > "$TARGET/cmdline"
fi

echo "[5/7] build Arch initramfs for $KREL"
if ! command -v mkinitcpio >/dev/null 2>&1; then
    echo "mkinitcpio not found; copy the current Arch initramfs into $TARGET/initramfs.img manually" >&2
else
    CONF="$BACKUP/mkinitcpio.conf"
    if [ -f /etc/mkinitcpio.conf ]; then
        cp -a /etc/mkinitcpio.conf "$CONF"
        sed -i -E 's/^MODULES=.*/MODULES=(ext4)/' "$CONF"
    else
        printf '%s\n' 'MODULES=(ext4)' 'FILES=(/usr/lib/firmware/s5p-mfc.fw)' 'HOOKS=(base udev autodetect modconf block filesystems fsck)' > "$CONF"
    fi
    mkinitcpio -k "$KREL" -c "$CONF" -g "$TARGET/initramfs.img"
fi
[ -s "$TARGET/initramfs.img" ] || { echo "missing $TARGET/initramfs.img" >&2; exit 1; }

echo "[6/7] checksums"
(
    cd "$TARGET"
    sha256sum zImage dtb initramfs.img cmdline config > SHA256SUMS
    cat SHA256SUMS
)

echo "[7/7] done (BOOT/default untouched)"
cat <<MSG

New launcher menu entry: $TARGET
  zImage:    $(stat -c%s "$TARGET/zImage") bytes
  dtb:       $(stat -c%s "$TARGET/dtb") bytes
  initramfs: $(stat -c%s "$TARGET/initramfs.img") bytes
Backup: $BACKUP
Reboot into the launcher menu and pick "Arch Linux ARM" (dir arch-7.3.8).
MSG
