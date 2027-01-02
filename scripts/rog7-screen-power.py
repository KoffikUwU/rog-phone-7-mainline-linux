#!/usr/bin/env python3
import os
import select
import time

BL_DIR = "/sys/class/backlight/ae94000.dsi.0"
CLUSTERS = {
    "cpu0": ("2016000", "1113600"),
    "cpu3": ("2803200", "1286400"),
    "cpu4": ("2803200", "1286400"),
    "cpu7": ("2956800", "1248000"),
}


def read_int(path, default=1):
    try:
        return int(open(path).read().strip())
    except (OSError, ValueError):
        return default


def write_str(path, val):
    try:
        with open(path, "w") as f:
            f.write(val)
    except OSError:
        pass


def set_caps(low_power):
    idx = 1 if low_power else 0
    for cpu, freqs in CLUSTERS.items():
        write_str(f"/sys/devices/system/cpu/{cpu}/cpufreq/scaling_max_freq", freqs[idx])


def find_pwrkey():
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


def screen_is_off():
    br = read_int(f"{BL_DIR}/actual_brightness", 1)
    pwr = read_int(f"{BL_DIR}/bl_power", 0)
    return br == 0 or pwr != 0


def main():
    fd = None
    try:
        fd = os.open(find_pwrkey(), os.O_RDONLY | os.O_NONBLOCK)
    except OSError:
        pass

    current_low = None
    while True:
        off = screen_is_off()
        if off != current_low:
            set_caps(off)
            current_low = off

        rlist = [fd] if fd is not None else []
        ready, _, _ = select.select(rlist, [], [], 2.0)
        if fd is not None and fd in ready:
            try:
                os.read(fd, 512)
            except OSError:
                pass
            if current_low:
                set_caps(False)
                current_low = False
            time.sleep(0.3)


if __name__ == "__main__":
    main()
