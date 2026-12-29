#!/bin/sh
# Build the "full" p4note pmOS 7.3.8 initramfs (initramfs.img for /boot/p4note/pmos-full)
# from the stock launcher entry initramfs + tablet module tree + key firmware.
#
# Usage:
#   build-full-initramfs.sh <base-initramfs.img> <modules/7.3.8-postmarketos-exynos4 dir>
#                           <firmware-dir> <p4note-camera.conf> <out.img>
#
# The firmware-dir layout mirrors /usr/lib/firmware on the tablet and must contain:
#   postmarketos/brcm/*  (BCM4334 wifi/bt firmware + board txt)
#   s5p-mfc.fw, exynos4_fimc_is_fw.bin, exynos4_s5k6a3_setfile.bin
#   brcm/brcmfmac4334-sdio.bin.zst
set -eu
BASE="$1"; MODDIR="$2"; FWDIR="$3"; CAMCONF="$4"; OUT="$5"
KREL=7.3.8-postmarketos-exynos4
TMP=$(mktemp -d /tmp/p4note-full-initramfs.XXXXXX)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/root"
cd "$TMP/root"
gzip -dc "$BASE" | cpio -idmu --quiet
[ -f init ] || { echo "base initramfs has no /init" >&2; exit 1; }
rm -rf "usr/lib/modules/$KREL"
cp -a "$MODDIR" "usr/lib/modules/$KREL"
rm -f "usr/lib/modules/$KREL/kernel/drivers/input/misc/isa1200.ko.zst.orig" \
      "usr/lib/modules/$KREL/kernel/drivers/media/platform/samsung/exynos4-is/exynos-fimc-is.ko.zst.camtest-backup"
mkdir -p usr/lib/firmware/brcm etc/modprobe.d
cp -a "$FWDIR/postmarketos" usr/lib/firmware/
cp -a "$FWDIR/s5p-mfc.fw" "$FWDIR/exynos4_fimc_is_fw.bin" "$FWDIR/exynos4_s5k6a3_setfile.bin" usr/lib/firmware/
cp -a "$FWDIR/brcm/brcmfmac4334-sdio.bin.zst" usr/lib/firmware/brcm/
cp -a "$CAMCONF" etc/modprobe.d/p4note-camera.conf
printf 'isa1200 snd-soc-midas-wm1811\n' > usr/lib/modules/initramfs.load
# Sanity: exactly the 610 real modules, no backups; modules.dep has no missing files.
[ "$(find "usr/lib/modules/$KREL" -name '*.ko.zst' | wc -l)" -eq 610 ] || { echo "module count != 610" >&2; exit 1; }
[ "$(find "usr/lib/modules/$KREL" \( -name '*.orig' -o -name '*.camtest-backup' \) | wc -l)" -eq 0 ] || { echo "backup artifacts in modules" >&2; exit 1; }
python3 - "$PWD/usr/lib/modules/$KREL" <<'PY'
import os,sys
m=sys.argv[1]
miss=[]
for line in open(os.path.join(m,'modules.dep')):
    a,b=line.strip().split(':',1)
    for p in a.split()+b.split():
        if not os.path.exists(os.path.join(m,p)): miss.append(p)
if miss:
    print('missing module deps:', miss[:5], file=sys.stderr); sys.exit(1)
PY
{
  printf '.\0'
  find . -mindepth 1 -printf '%P\0'
} | cpio --null -o -H newc -R 0:0 --quiet 2>/dev/null | gzip -9n > "$OUT"
gzip -t "$OUT"
gzip -dc "$OUT" | cpio -it --quiet 2>/dev/null | grep -q "usr/lib/modules/$KREL/kernel/sound/soc/samsung/snd-soc-midas-wm1811.ko.zst"
gzip -dc "$OUT" | cpio -it --quiet 2>/dev/null | grep -q "usr/lib/firmware/postmarketos/brcm/brcmfmac4334-sdio.bin"
echo "built $OUT: $(wc -c < "$OUT") bytes, sha256 $(sha256sum "$OUT" | cut -d' ' -f1)"
