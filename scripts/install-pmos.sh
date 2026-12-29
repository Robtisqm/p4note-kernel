#!/bin/sh
# Install p4note kernel 7.3.8-exynos4 into postmarketOS (6.x/r33+ style).
# Adds a menu entry in the launcher store; does NOT change /boot/p4note/default,
# /boot/p4note/last-ok, BOOT or reboot.
#
# What it changes:
#   /usr/lib/modules/7.3.8-exynos4                  (new modules)
#   /boot/initramfs-extra                           (adds 7.3.8-exynos4 module tree
#                                                    next to the old one; backup kept)
#   /boot/p4note/<entry>/{zImage,dtb,initramfs.img,cmdline,config}
set -eu

KREL="7.3.8-exynos4"
ENTRY="pmos-exynos4-7.3.8"
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP="/root/p4note-${KREL}-backup-${STAMP}"

[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }
for f in zImage dtb config-exynos4 modules.tar.zst initramfs-pmos.img; do
    [ -f "$DIR/$f" ] || { echo "missing $DIR/$f" >&2; exit 1; }
done

. /etc/os-release 2>/dev/null || true
echo "== target: ${PRETTY_NAME:-unknown} =="
mkdir -p "$BACKUP"

echo "[1/7] modules -> /usr/lib/modules/$KREL"
if [ -d "/usr/lib/modules/$KREL" ]; then
    mv "/usr/lib/modules/$KREL" "$BACKUP/modules-$KREL"
fi
tar -I zstd -xf "$DIR/modules.tar.zst" -C /usr/lib/modules
[ -d "/usr/lib/modules/$KREL/kernel" ] || { echo "archive did not create $KREL" >&2; exit 1; }
depmod -a "$KREL"
for m in snd-soc-midas-wm1811 snd-soc-wm8994 isa1200 zram; do
    # shellcheck disable=SC2035
    find "/usr/lib/modules/$KREL" -name "${m}.ko*" | grep -q . || {
        echo "missing module $m in $KREL" >&2
        exit 1
    }
done
if command -v modinfo >/dev/null 2>&1; then
    for m in snd-soc-midas-wm1811 isa1200 zram; do
        f=$(find "/usr/lib/modules/$KREL" -name "${m}.ko*" | head -n1)
        v=$(modinfo -F vermagic "$f" 2>/dev/null || true)
        echo "    $m: $v"
        case "$v" in "$KREL "*) ;; *) echo "bad vermagic for $m" >&2; exit 1;; esac
    done
fi

echo "[2/7] locate launcher store"
STORE=""
for d in /boot/p4note /p4note; do
    if [ -d "$d" ]; then STORE="$d"; break; fi
done
[ -n "$STORE" ] || { echo "launcher store (/boot/p4note or /p4note) not found" >&2; exit 1; }
echo "    store: $STORE"

echo "[3/7] new menu entry $STORE/$ENTRY"
TARGET="$STORE/$ENTRY"
mkdir -p "$TARGET"
cp "$DIR/zImage" "$TARGET/zImage"
cp "$DIR/dtb" "$TARGET/dtb"
cp "$DIR/config-exynos4" "$TARGET/config"
cp "$DIR/initramfs-pmos.img" "$TARGET/initramfs.img"
if [ -f "$TARGET/cmdline" ]; then
    :
elif [ -f "$STORE/pmos-7.3.8/cmdline" ]; then
    cp "$STORE/pmos-7.3.8/cmdline" "$TARGET/cmdline"
elif [ -f "$STORE/pmos-7.1.1/cmdline" ]; then
    cp "$STORE/pmos-7.1.1/cmdline" "$TARGET/cmdline"
else
    printf '%s\n' 'console=tty1 root=LABEL=pmOS_root rw rootfstype=ext4 rootwait loglevel=7' > "$TARGET/cmdline"
fi

echo "[4/7] stage2 initramfs-extra: add $KREL module tree"
EXTRA=""
for p in /boot/initramfs-extra "$STORE/../initramfs-extra"; do
    if [ -f "$p" ]; then EXTRA="$p"; break; fi
done
[ -n "$EXTRA" ] || {
    echo "ERROR: /boot/initramfs-extra not found; cannot update stage2 initramfs" >&2
    echo "New entry was created at $TARGET; remove it if you do not want it shown." >&2
    exit 1
}
echo "    extra: $EXTRA"

TMP=$(mktemp -d /tmp/p4note-extra.XXXXXX)
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
gzip -dc "$EXTRA" | (cd "$TMP" && cpio -idmu 2>/dev/null)
[ -e "$TMP/init_2nd.sh" ] || echo "    WARNING: init_2nd.sh not found in $EXTRA (layout differs, check /boot)" >&2

NEWMOD="$TMP/usr/lib/modules/$KREL"
if [ -e "$NEWMOD" ] || [ -L "$NEWMOD" ]; then
    rm -rf "$NEWMOD"
fi
mkdir -p "$NEWMOD"
cp -a "/usr/lib/modules/$KREL/." "$NEWMOD/"
rm -f "$NEWMOD/build" "$NEWMOD/source"

NEWEXTRA="/boot/.initramfs-extra.$KREL.new"
( cd "$TMP" && find . -mindepth 1 -print | cpio -o -H newc 2>/dev/null ) \
    | gzip -9n > "$NEWEXTRA"
gzip -t "$NEWEXTRA"
if ! gzip -dc "$NEWEXTRA" | cpio -t 2>/dev/null \
    | grep -q "usr/lib/modules/$KREL/kernel/"; then
    echo "repacked initramfs-extra verification failed" >&2
    rm -f "$NEWEXTRA"
    exit 1
fi

echo "[5/7] backup + replace $EXTRA"
cp -a "$EXTRA" "$BACKUP/initramfs-extra"
mv "$NEWEXTRA" "$EXTRA"
sync
echo "    old extra saved as $BACKUP/initramfs-extra"

echo "[6/7] checksums"
(
    cd "$TARGET"
    sha256sum zImage dtb initramfs.img cmdline config > SHA256SUMS
    cat SHA256SUMS
)

echo "[7/7] done (default/last-ok/BOOT untouched)"
cat <<MSG

New launcher menu entry: $TARGET
  zImage:    $(wc -c < "$TARGET/zImage") bytes
  dtb:       $(wc -c < "$TARGET/dtb") bytes
  initramfs: $(wc -c < "$TARGET/initramfs.img") bytes
  modules:   /usr/lib/modules/$KREL
Backup: $BACKUP

Test: reboot into the launcher menu and pick "pmos-exynos4-7.3.8".
Do not change /boot/p4note/default until it has been verified.

Rollback:
  rm -rf "$TARGET" /usr/lib/modules/$KREL
  cp -a "$BACKUP/initramfs-extra" "$EXTRA"
MSG
