#!/usr/bin/env python3
import glob
import os
import select
import struct
import subprocess
import time

BL_DIR = "/sys/class/backlight/ae94000.dsi.0"
BAT_DIR = "/sys/class/power_supply/qcom-battmgr-bat"
USB_DIR = "/sys/class/power_supply/qcom-battmgr-usb"
EVENT_FMT = "llHHI"
EVENT_SIZE = struct.calcsize(EVENT_FMT)
EV_KEY = 1
KEY_POWER = 116


def write_sys(path, val):
    try:
        with open(path, "w") as f:
            f.write(str(val))
    except OSError:
        pass


def read_sys(path, default=""):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return default


def set_screen(on, br=350):
    if on:
        write_sys("/sys/class/graphics/fb0/blank", "0")
        write_sys(f"{BL_DIR}/bl_power", "0")
        write_sys(f"{BL_DIR}/brightness", str(br))
    else:
        write_sys(f"{BL_DIR}/brightness", "0")
        write_sys(f"{BL_DIR}/bl_power", "4")
        write_sys("/sys/class/graphics/fb0/blank", "1")


def set_powersave():
    for g in glob.glob("/sys/devices/system/cpu/cpu*/cpufreq/scaling_governor"):
        write_sys(g, "powersave")


def find_pwrkey_dev():
    try:
        txt = open("/proc/bus/input/devices").read()
        for blk in txt.split("\n\n"):
            if "pmic_pwrkey" in blk:
                for line in blk.splitlines():
                    if line.startswith("H: Handlers="):
                        for tok in line.split():
                            if tok.startswith("event"):
                                return f"/dev/input/{tok}"
    except OSError:
        pass
    return "/dev/input/event0"


def show_tty_status(msg=None):
    cap = read_sys(f"{BAT_DIR}/capacity", "?")
    st = read_sys(f"{BAT_DIR}/status", "Charging")
    v = read_sys(f"{BAT_DIR}/voltage_now", "0")
    try:
        vf = f"{int(v)/1_000_000:.2f}V"
    except ValueError:
        vf = "?"
    text = f"\033[2J\033[H\n\n\n   ROG Phone 7 — Offline Charging\n\n   Battery: {cap}% ({vf}) [{st}]\n\n"
    if msg:
        text += f"   {msg}\n"
    else:
        text += "   Hold Power (1.5s) to boot Linux\n"
    write_sys("/dev/tty1", text)


def usb_present():
    if read_sys(f"{USB_DIR}/online", "0") == "1":
        return True
    try:
        if int(read_sys(f"{USB_DIR}/voltage_now", "0")) >= 3_500_000:
            return True
    except ValueError:
        pass
    return False


def main():
    set_powersave()
    set_screen(False)

    for _ in range(15):
        if os.path.exists(f"{BAT_DIR}/capacity"):
            break
        time.sleep(1)

    dev_path = find_pwrkey_dev()
    fd = None
    try:
        fd = os.open(dev_path, os.O_RDONLY | os.O_NONBLOCK)
    except OSError:
        fd = None

    pwr_down_at = None
    screen_off_at = 0.0
    unplugged_since = None

    while True:
        now = time.monotonic()

        if screen_off_at and now >= screen_off_at:
            set_screen(False)
            screen_off_at = 0.0

        if pwr_down_at is not None and (now - pwr_down_at) >= 1.2:
            set_screen(True, 500)
            show_tty_status("Booting Arch Linux...")
            subprocess.run(["/usr/bin/systemctl", "--no-block", "reboot"], check=False)
            time.sleep(10)
            return

        if os.path.exists(USB_DIR):
            if usb_present():
                unplugged_since = None
            else:
                if unplugged_since is None:
                    unplugged_since = now
                elif (now - unplugged_since) >= 10.0:
                    set_screen(False)
                    subprocess.run(["/usr/bin/systemctl", "--no-block", "poweroff"], check=False)
                    time.sleep(10)
                    return

        rlist = [fd] if fd is not None else []
        ready, _, _ = select.select(rlist, [], [], 0.25)
        if fd is not None and fd in ready:
            try:
                data = os.read(fd, EVENT_SIZE * 8)
            except OSError:
                data = b""
            for off in range(0, len(data) - EVENT_SIZE + 1, EVENT_SIZE):
                _, _, etype, code, val = struct.unpack(EVENT_FMT, data[off:off + EVENT_SIZE])
                if etype == EV_KEY and code == KEY_POWER:
                    if val == 1:
                        pwr_down_at = time.monotonic()
                    elif val == 0:
                        if pwr_down_at is not None and (time.monotonic() - pwr_down_at) < 1.2:
                            show_tty_status()
                            set_screen(True, 350)
                            screen_off_at = time.monotonic() + 4.0
                        pwr_down_at = None


if __name__ == "__main__":
    main()
