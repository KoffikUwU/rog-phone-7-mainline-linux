#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BASE="${BASE:-$(cd "$REPO_DIR/.." && pwd)}"
ARCH="$REPO_DIR"
ROOTFS="${ROOTFS:-$ARCH/rootfs}"
OUT="${OUT:-$ARCH/out}"
TARBALL="${TARBALL:-$ARCH/downloads/ArchLinuxARM-aarch64-latest.tar.gz}"

mkdir -p "$OUT"

if [ ! -f "$OUT/root-uuid.txt" ]; then
  uuidgen > "$OUT/root-uuid.txt"
fi
ROOT_UUID="$(cat "$OUT/root-uuid.txt")"
echo "==> Using fixed Arch rootfs UUID: $ROOT_UUID"

RESUME="${1:-}"
# Run extraction, chroot setup, and ext4 image build inside full 65K UID user namespace (NO sudo needed!)
unshare --user --map-root-user --map-auto --mount --pid --fork --mount-proc bash -euo pipefail -s "$BASE" "$ARCH" "$ROOTFS" "$OUT" "$TARBALL" "$ROOT_UUID" "$RESUME" << 'INNERSCRIPT'
BASE="$1"
ARCH="$2"
ROOTFS="$3"
OUT="$4"
TARBALL="$5"
ROOT_UUID="$6"
RESUME="$7"

if [ "$RESUME" = "--resume" ] && [ -d "$ROOTFS/etc" ]; then
  echo "==> Resuming existing rootfs at $ROOTFS (reusing cached pacman pkgs)"
else
  echo "==> Cleaning previous rootfs (if any)"
  rm -rf "$ROOTFS"
  mkdir -p "$ROOTFS"

  echo "==> Extracting ArchLinuxARM-aarch64-latest.tar.gz -> $ROOTFS"
  bsdtar -xpf "$TARBALL" -C "$ROOTFS" --exclude='./dev/*' --exclude='dev/*'
fi

echo "==> Staging ROG7 assets into $ROOTFS/tmp/rog7-assets"
mkdir -p "$ROOTFS/tmp/rog7-assets/src" "$ROOTFS/tmp/rog7-assets/ucm2" "$ROOTFS/tmp/rog7-assets/configs"
cp -a "$ARCH/src/"* "$ROOTFS/tmp/rog7-assets/src/"
cp -a "$BASE/kernel/prebuilt/linux-postmarketos-qcom-sm8550-7.3.6-r9.apk" "$ROOTFS/tmp/rog7-assets/"
cp -a "$BASE/kernel/prebuilt/sm8550-asus-ai2205.dtb" "$ROOTFS/tmp/rog7-assets/"
cp -a "$BASE/firmware/firmware-asus-ai2205-1.tar.gz" "$ROOTFS/tmp/rog7-assets/"
cp -a "$ARCH/configs/audio/topology/ASUS-AI2205-tplg.bin" "$ROOTFS/tmp/rog7-assets/"
cp -a "$ARCH/configs/audio/ucm2/"* "$ROOTFS/tmp/rog7-assets/ucm2/"
cp -a "$ARCH/configs/audio/wireplumber/"* "$ARCH/configs/udev/"* "$ARCH/configs/systemd/"* "$ARCH/configs/plasma/"* "$ROOTFS/tmp/rog7-assets/configs/"
[ -n "${ROG7_SSH_PUBKEY:-}" ] && [ -f "$ROG7_SSH_PUBKEY" ] && cp -a "$ROG7_SSH_PUBKEY" "$ROOTFS/tmp/rog7-assets/authorized_keys" || true
cp -a "$ARCH/scripts/usb-rndis-gadget.sh" "$ROOTFS/tmp/rog7-assets/"
cp -a "$ARCH/scripts/chroot-setup.sh" "$ROOTFS/tmp/chroot-setup.sh"
chmod +x "$ROOTFS/tmp/chroot-setup.sh"

# Mount minimal virtual filesystems for chroot
mkdir -p "$ROOTFS/proc" "$ROOTFS/sys" "$ROOTFS/dev" "$ROOTFS/dev/pts" "$ROOTFS/run" "$ROOTFS/tmp"
mount -t proc proc "$ROOTFS/proc"
mount --rbind /sys "$ROOTFS/sys"
mount --make-rslave "$ROOTFS/sys"
mount --rbind /dev "$ROOTFS/dev"
mount --make-rslave "$ROOTFS/dev"
mount -t tmpfs tmpfs "$ROOTFS/run"

# Copy host resolv.conf so pacman has DNS inside chroot
rm -f "$ROOTFS/etc/resolv.conf"
cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"

echo "==> Entering aarch64 chroot via qemu-aarch64-static"
env -i HOME=/root TERM=xterm-256color ROOT_UUID="$ROOT_UUID" ROG7_USER="${ROG7_USER:-alarm}" ROG7_PASS="${ROG7_PASS:-147147}" \
  chroot "$ROOTFS" /tmp/chroot-setup.sh

echo "==> Restoring symlink resolv.conf for systemd-resolved / NetworkManager"
rm -f "$ROOTFS/etc/resolv.conf"
ln -sf /run/systemd/resolve/stub-resolv.conf "$ROOTFS/etc/resolv.conf"

echo "==> Copying built initramfs-rog7.img out"
cp -a "$ROOTFS/boot/initramfs-rog7.img" "$OUT/initramfs-rog7.img"

echo "==> Unmounting chroot virtual filesystems"
umount -l "$ROOTFS/run" || true
umount -l "$ROOTFS/dev" || true
umount -l "$ROOTFS/sys" || true
umount -l "$ROOTFS/proc" || true

# Calculate rootfs size + 1.5 GiB headroom (4K block aligned)
USED_MB=$(du -sm "$ROOTFS" | awk '{print $1}')
IMG_MB=$(( ((USED_MB + 1536 + 63) / 64) * 64 ))
echo "==> Building 4K-sector ext4 raw image: used=${USED_MB} MiB -> image=${IMG_MB} MiB (UUID=$ROOT_UUID)"
RAW_IMG="$OUT/rog7-arch-plasma-userdata.raw"
rm -f "$RAW_IMG"
truncate -s "${IMG_MB}M" "$RAW_IMG"
mkfs.ext4 -F -b 4096 -L "ROG7_ARCH" -U "$ROOT_UUID" -O ^metadata_csum_seed -d "$ROOTFS" "$RAW_IMG"
e2fsck -fy "$RAW_IMG" || true

echo "==> Converting raw ext4 to Android sparse image for fastboot flash userdata"
img2simg "$RAW_IMG" "$OUT/rog7-arch-plasma-userdata.img" 4096
rm -f "$RAW_IMG"
ls -lh "$OUT/rog7-arch-plasma-userdata.img" "$OUT/initramfs-rog7.img"
INNERSCRIPT

echo "==> Building autonomous boot_a shim image + vbmeta-disabled.img"
"$ARCH/boot/build-arch-boot.sh" \
  "$BASE/kernel/prebuilt/vmlinuz" \
  "$OUT/initramfs-rog7.img" \
  "$ROOT_UUID"

echo "============================================================"
echo "ALL BUILT CLEANLY IN $OUT:"
ls -lh "$OUT"
echo "============================================================"
