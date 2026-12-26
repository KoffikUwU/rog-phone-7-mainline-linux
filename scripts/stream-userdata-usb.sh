#!/usr/bin/env bash
# Stream rog7-arch-plasma-userdata.img directly into /dev/disk/by-partlabel/userdata
# over USB RNDIS (172.16.42.1) while the phone is booted in rog7-boot-rescue.img.
# Bypasses ASUS ROG Phone 7 ABL's broken multi-chunk sparse flasher for userdata.
# Touches ONLY /dev/disk/by-partlabel/userdata (/dev/sda25), never any other partition.
set -euo pipefail

OUT_DIR="$(cd "$(dirname "$0")/out" && pwd)"
SPARSE_IMG="${1:-$OUT_DIR/rog7-arch-plasma-userdata.img}"
EXPECTED_UUID="$(cat "$OUT_DIR/root-uuid.txt")"
PHONE_IP="172.16.42.1"

if [ ! -f "$SPARSE_IMG" ]; then
    echo "ERROR: sparse image not found: $SPARSE_IMG" >&2
    exit 1
fi

# 1. Locate phone's USB RNDIS interface (host_addr 6e:28:ff:e7:e2:d1) and assign 172.16.42.2/24
IFACE=""
for p in /sys/class/net/*; do
    dev="$(basename "$p")"
    [ "$dev" = "lo" ] && continue
    mac="$(cat "$p/address" 2>/dev/null || true)"
    if [ "$mac" = "6e:28:ff:e7:e2:d1" ]; then
        IFACE="$dev"
        break
    fi
done
if [ -z "$IFACE" ]; then
    echo "ERROR: ROG7 USB RNDIS interface (MAC 6e:28:ff:e7:e2:d1) not found." >&2
    echo "Make sure phone is booted in rog7-boot-rescue.img and USB cable is connected." >&2
    ip -br a
    exit 1
fi

echo "==> Configuring USB RNDIS interface $IFACE -> 172.16.42.2/24 (and preventing NetworkManager DHCP reset)"
sudo nmcli dev set "$IFACE" managed no 2>/dev/null || true
sudo ip addr replace 172.16.42.2/24 dev "$IFACE"
sudo ip link set "$IFACE" up
sudo ip route replace 172.16.42.0/24 dev "$IFACE" metric 1

# Wait for TCP shell on phone
echo "==> Checking phone rescue shell at $PHONE_IP:2323..."
python3 - "$PHONE_IP" << 'PYEOF'
import socket, sys, time
ip = sys.argv[1]
for i in range(10):
    try:
        s = socket.create_connection((ip, 2323), timeout=2)
        s.settimeout(3)
        s.sendall(b"echo REAL=$(readlink -f /dev/disk/by-partlabel/userdata); blkid /dev/disk/by-partlabel/userdata; exit\n")
        out = b""
        while True:
            try:
                c = s.recv(4096)
                if not c: break
                out += c
            except socket.timeout:
                break
        s.close()
        txt = out.decode("utf-8", "replace")
        print(txt.strip())
        if "REAL=/dev/sda25" not in txt or 'PARTLABEL="userdata"' not in txt:
            raise SystemExit("SAFETY ABORT: /dev/disk/by-partlabel/userdata did not verify as /dev/sda25 userdata!")
        break
    except OSError as e:
        if i == 9:
            raise SystemExit(f"Cannot reach phone at {ip}:2323: {e}")
        time.sleep(0.5)
PYEOF

echo "==> Starting receiver on phone (port 2324 -> /dev/disk/by-partlabel/userdata)..."
python3 - "$PHONE_IP" << 'PYEOF' &
import socket, sys
s = socket.create_connection((sys.argv[1], 2323), timeout=5)
s.settimeout(None)
s.sendall(b"killall nc zstd dd 2>/dev/null || true; (nc -l -p 2324 | zstd -dc | dd of=/dev/disk/by-partlabel/userdata bs=4M && sync && echo '=== PHONE_WRITE_OK ===') 2>&1; exit\n")
while True:
    c = s.recv(4096)
    if not c:
        break
    sys.stdout.buffer.write(c)
    sys.stdout.buffer.flush()
s.close()
PYEOF
RECV_PID=$!

sleep 1

echo "==> Streaming sparse image (zstd-compressed) over USB to $PHONE_IP:2324..."
python3 - "$SPARSE_IMG" << 'PYEOF' | zstd -1 -T0 -c | socat -u - TCP:"$PHONE_IP":2324
import struct, sys, time

path = sys.argv[1]
out = sys.stdout.buffer
with open(path, "rb") as f:
    hdr = f.read(28)
    magic, maj, min_, fhdr_sz, chdr_sz, blk_sz, tot_blks, tot_chunks, csum = struct.unpack("<IHHHHIIII", hdr)
    assert magic == 0xED26FF3A, f"Not a sparse image: {magic:#x}"
    if fhdr_sz > 28:
        f.seek(fhdr_sz - 28, 1)

    total_bytes = tot_blks * blk_sz
    sent = 0
    t0 = time.time()
    last_print = 0.0
    zero_buf = b"\x00" * (1024 * 1024)

    for _ in range(tot_chunks):
        ch = f.read(12)
        ctype, res, csz, total_sz = struct.unpack("<HHII", ch)
        if chdr_sz > 12:
            f.seek(chdr_sz - 12, 1)
        data_bytes = csz * blk_sz
        if ctype == 0xCAC1:  # RAW
            rem = data_bytes
            while rem > 0:
                buf = f.read(min(rem, 1024 * 1024))
                if not buf:
                    raise EOFError("Unexpected EOF in RAW chunk")
                out.write(buf)
                rem -= len(buf)
                sent += len(buf)
        elif ctype == 0xCAC2:  # FILL
            fill = f.read(4)
            pat = fill * (1024 * 1024 // 4)
            rem = data_bytes
            while rem > 0:
                n = min(rem, len(pat))
                out.write(pat[:n])
                rem -= n
                sent += n
        elif ctype == 0xCAC3:  # DONT_CARE -> emit zeros
            rem = data_bytes
            while rem > 0:
                n = min(rem, len(zero_buf))
                out.write(zero_buf[:n])
                rem -= n
                sent += n
        elif ctype == 0xCAC4:  # CRC32
            f.read(4)
        else:
            raise ValueError(f"Unknown sparse chunk type: {ctype:#x}")

        now = time.time()
        if now - last_print >= 1.0 or sent == total_bytes:
            pct = sent * 100.0 / total_bytes
            mb = sent / (1024 * 1024)
            tot_mb = total_bytes / (1024 * 1024)
            spd = mb / max(now - t0, 0.01)
            sys.stderr.write(f"\r  Progress: {pct:5.1f}% ({mb:6.0f} / {tot_mb:.0f} MiB, {spd:5.1f} MiB/s raw)   ")
            sys.stderr.flush()
            last_print = now

    out.flush()
    sys.stderr.write("\n")
    assert sent == total_bytes, f"Short write: {sent} != {total_bytes}"
PYEOF

echo "==> Waiting for phone dd + sync to complete..."
wait "$RECV_PID"

echo "==> Verifying ext4 UUID and filesystem integrity on /dev/disk/by-partlabel/userdata..."
python3 - "$PHONE_IP" "$EXPECTED_UUID" << 'PYEOF'
import socket, sys
ip, expected = sys.argv[1:3]
s = socket.create_connection((ip, 2323), timeout=5)
s.settimeout(None)
s.sendall(b"blkid /dev/disk/by-partlabel/userdata && e2fsck -fn /dev/disk/by-partlabel/userdata; echo VERIFY_RC=$?; exit\n")
out = b""
while True:
    c = s.recv(4096)
    if not c: break
    out += c
    sys.stdout.buffer.write(c)
    sys.stdout.buffer.flush()
s.close()
txt = out.decode("utf-8", "replace")
if expected not in txt:
    raise SystemExit(f"ERROR: Expected UUID {expected} not found in blkid output!")
if "VERIFY_RC=0" not in txt:
    raise SystemExit("ERROR: e2fsck verification failed!")
print("\nSUCCESS! /dev/sda25 (userdata) verified 100% clean with UUID=" + expected)
PYEOF

echo ""
echo "================================================================="
echo "Готово! Теперь перезагрузи телефон в Fastboot и проверь запуск:"
echo "  fastboot boot $OUT_DIR/rog7-boot-a-shim.img"
echo "А после проверки Plasma Mobile прошей boot_a и vbmeta_a:"
echo "  fastboot flash vbmeta_a $OUT_DIR/vbmeta-disabled.img"
echo "  fastboot flash boot_a $OUT_DIR/rog7-boot-a-shim.img"
echo "  fastboot reboot"
echo "================================================================="
