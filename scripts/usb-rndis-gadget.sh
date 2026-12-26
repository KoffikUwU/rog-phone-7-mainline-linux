#!/bin/sh
# Bring up a lightweight USB RNDIS gadget (172.16.42.1/24) on UDC a600000.usb
# for reliable USB SSH access alongside Plasma Mobile.
set -eu

G=/sys/kernel/config/usb_gadget/g1
UDC=$(ls /sys/class/udc 2>/dev/null | head -n 1 || true)
[ -n "$UDC" ] || exit 0

modprobe libcomposite 2>/dev/null || true
mountpoint -q /sys/kernel/config || mount -t configfs none /sys/kernel/config

if [ ! -d "$G" ]; then
    mkdir -p "$G"
    echo 0x18d1 > "$G/idVendor"
    echo 0xd001 > "$G/idProduct"
    echo 0x0200 > "$G/bcdUSB"
    mkdir -p "$G/strings/0x409"
    echo "ASUS" > "$G/strings/0x409/manufacturer"
    echo "ROG Phone 7 (Arch ARM)" > "$G/strings/0x409/product"
    echo "AI2205-ARCH" > "$G/strings/0x409/serialnumber"

    mkdir -p "$G/configs/c.1/strings/0x409"
    echo "RNDIS" > "$G/configs/c.1/strings/0x409/configuration"
    echo 250 > "$G/configs/c.1/MaxPower"

    mkdir -p "$G/functions/rndis.usb0"
    echo "6e:28:ff:e7:e2:d0" > "$G/functions/rndis.usb0/dev_addr"
    echo "6e:28:ff:e7:e2:d1" > "$G/functions/rndis.usb0/host_addr"
    ln -sf "$G/functions/rndis.usb0" "$G/configs/c.1/"

    echo "$UDC" > "$G/UDC"
fi

for _ in 1 2 3 4 5 6 7 8 9 10; do
    ip link show usb0 >/dev/null 2>&1 && break
    sleep 0.2
done

if ip link show usb0 >/dev/null 2>&1; then
    ip addr replace 172.16.42.1/24 dev usb0
    ip link set usb0 up
fi
