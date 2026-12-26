#!/usr/bin/env bash
set -euo pipefail

# Build autonomous boot_a image (header v4 with ARM64 shim + mainline DTB + kernel 7.3.6-r9 + Arch initramfs)
# NEVER flashes anything; outputs rog7-boot-a-shim.img and vbmeta-disabled.img.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ARCH_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
SHIM_DIR="$SCRIPT_DIR/shim"
VMLINUZ="${1:-$ARCH_DIR/../linux-asus-ai2205/arch/arm64/boot/Image.gz}"
INITRAMFS="${2:-$ARCH_DIR/out/initramfs-rog7.img}"
ROOT_UUID="${3:-$([ -f "$ARCH_DIR/out/root-uuid.txt" ] && cat "$ARCH_DIR/out/root-uuid.txt" || true)}"
: "${ROOT_UUID:?Usage: $0 <vmlinuz|Image.gz> <initramfs> <root_ext4_uuid>}"
OUT_DIR="$ARCH_DIR/out"
OUT_BOOT="$OUT_DIR/rog7-boot-a-shim.img"
OUT_VBMETA="$OUT_DIR/vbmeta-disabled.img"

mkdir -p "$OUT_DIR"

echo "==> Patching chosen/bootargs with root=UUID=$ROOT_UUID"
DTS_SRC="${DTS_SRC:-$SCRIPT_DIR/../../linux-asus-ai2205/arch/arm64/boot/dts/qcom/sm8550-asus-ai2205.dts}"
DTS_BUILD="$OUT_DIR/sm8550-asus-ai2205-arch.dts"
DTB_BUILD="$OUT_DIR/sm8550-asus-ai2205-arch.dtb"

python3 - "$DTS_SRC" "$DTS_BUILD" "$ROOT_UUID" << 'PYEOF'
import re, sys
src_p, dst_p, uuid = sys.argv[1:4]
txt = open(src_p).read()
bootargs = f'clk_ignore_unused pd_ignore_unused deferred_probe_timeout=120 pcie_aspm.policy=powersave console=tty0 quiet video=DSI-1:1080x2448@144 root=UUID={uuid} rootfstype=ext4 rw rootwait'
new_txt, n = re.subn(r'bootargs = "[^"]*";', f'bootargs = "{bootargs}";', txt, count=1)
assert n == 1, "Failed to locate chosen/bootargs in DTS"
open(dst_p, "w").write(new_txt)
PYEOF

echo "==> Compiling DTB -> $DTB_BUILD"
dtc -q -I dts -O dtb -o "$DTB_BUILD" "$DTS_BUILD"

echo "==> Building ARM64 DTB+initramfs shim"
clang --target=aarch64-none-elf -ffreestanding -fno-builtin -fno-stack-protector \
  -fPIE -mstrict-align -mgeneral-regs-only -O2 -Wall -Wextra -Wno-unused-function -Wno-unused-parameter \
  -c "$SHIM_DIR/start.S" -o "$SHIM_DIR/start.o"
clang --target=aarch64-none-elf -ffreestanding -fno-builtin -fno-stack-protector \
  -fPIE -mstrict-align -mgeneral-regs-only -O2 -Wall -Wextra -Wno-unused-function -Wno-unused-parameter \
  -c "$SHIM_DIR/dtb_patch.c" -o "$SHIM_DIR/dtb_patch.o"
ld.lld -T "$SHIM_DIR/linker.ld" -nostdlib -static -o "$SHIM_DIR/shim.elf" \
  "$SHIM_DIR/start.o" "$SHIM_DIR/dtb_patch.o"
llvm-objcopy -O binary "$SHIM_DIR/shim.elf" "$SHIM_DIR/shim.bin"

echo "==> Decompressing kernel $VMLINUZ"
gzip -dc "$VMLINUZ" > "$OUT_DIR/Image"

echo "==> Assembling shim + DTB + Image + initramfs (72 MiB image_size)"
python3 - "$SHIM_DIR/shim.bin" "$DTB_BUILD" "$OUT_DIR/Image" "$INITRAMFS" "$OUT_DIR/rog7-shim-Image" << 'PYEOF'
import struct, sys
shim_p, dtb_p, img_p, initrd_p, out_p = sys.argv[1:6]
shim   = open(shim_p, 'rb').read()
dtb    = open(dtb_p, 'rb').read()
img    = open(img_p, 'rb').read()
initrd = open(initrd_p, 'rb').read()

assert len(shim) <= 0x10000, f"shim too big: {len(shim)}"
assert len(dtb)  <= 0x7ff00, f"dtb too big: {len(dtb)}"
assert 0x200000 + len(img) <= 0x2f00000, f"kernel Image too big: {hex(len(img))}"

initrd_off = 0x3000000
total_limit = 0x4800000  # 72 MiB
assert initrd_off + len(initrd) <= total_limit, f"initramfs exceeds 24 MiB budget: {len(initrd)} bytes"

buf = bytearray(initrd_off + len(initrd))
buf[0:len(shim)] = shim
buf[0x20000:0x20000+len(dtb)] = dtb
struct.pack_into('>I', buf, 0x9ff00, 0x5244494e)  # "RDIN"
struct.pack_into('<QQ', buf, 0x9ff08, initrd_off, len(initrd))
buf[0x200000:0x200000+len(img)] = img
buf[initrd_off:initrd_off+len(initrd)] = initrd

with open(out_p, 'wb') as f:
    f.write(buf)
print(f"Assembled {out_p}: {len(buf)} bytes ({len(buf)/1048576:.2f} MiB), initrd={len(initrd)/1048576:.2f} MiB")
PYEOF

gzip -1 -c "$OUT_DIR/rog7-shim-Image" > "$OUT_DIR/rog7-shim-Image.gz"
rm -f "$OUT_DIR/Image" "$OUT_DIR/rog7-shim-Image"

echo "==> Packing Android header v4 boot.img -> $OUT_BOOT"
mkbootimg \
  --kernel "$OUT_DIR/rog7-shim-Image.gz" \
  --pagesize 4096 \
  --header_version 4 \
  --cmdline "" \
  -o "$OUT_BOOT"
rm -f "$OUT_DIR/rog7-shim-Image.gz"

echo "==> Generating AVB-disabled vbmeta -> $OUT_VBMETA"
avbtool make_vbmeta_image --flags 2 --padding_size 4096 --output "$OUT_VBMETA"

ls -lh "$OUT_BOOT" "$OUT_VBMETA"
