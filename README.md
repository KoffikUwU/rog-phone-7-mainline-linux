**ENG** | [RU](README.ru.md)

# ASUS ROG Phone 7 (AI2205) — Mainline Linux

Arch Linux ARM (`aarch64`) + KDE Plasma Mobile 6 running on mainline Linux `7.3.6` on the ASUS ROG Phone 7 (`AI2205`, Snapdragon 8 Gen 2 / SM8550). Boots autonomously from `boot_a` with the rootfs on `userdata` (`/dev/sda25`).

Related repositories:
- [linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205) — Linux `7.3.6` kernel source tree, drivers, `sm8550-asus-ai2205.dts`, defconfig, and prebuilt kernel releases
- [rog-phone-7-bootloader-unlock](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock) — offline bootloader unlock guide and hash calculator (`fastboot oem auth-hash_2`)

Prebuilt `boot_a` image (`rog7-boot-a-shim.img`), `vbmeta-disabled.img`, and `initramfs-rog7.img` are in [Releases](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest).

## Before touching fastboot

Don't skip this if you don't want to disassemble the phone for EDL 9008 testpoints:

1. Back up EFS and calibration partitions first (`modemst1`, `modemst2`, `fsg`, `fsc`, `persist`, `asuskey*`) and keep the backup offline.
2. Never run `fastboot set_active b` and never touch `xbl`, `abl`, `tz`, `hyp`, `aop`, `devcfg`, `vendor_boot`, `init_boot`, or `dtbo`.
3. Always test new boot images in RAM with `fastboot boot` first.
4. Before flashing permanently, verify `fastboot getvar current-slot` returns `a`, and only flash `boot_a` (plus `userdata` on initial install).

## Hardware status

Tested on ROG Phone 7 (`AI2205`, WW, ER board revision).

| Component | Status | Notes |
|---|---|---|
| Boot | Working | Autonomous boot from `boot_a` via custom ARM64 DTB+initramfs shim (Android header v4) |
| Display | Working | Samsung `AMS678` AMOLED (`1080x2448`), 60/90/120/144 Hz, hardware brightness (`ae94000.dsi.0`). 165 Hz dropped because panel resume from blanking is flaky at 165 Hz |
| GPU | Working | Adreno 740, Mesa Freedreno / Turnip, Plasma Mobile 6 Wayland runs smoothly |
| Touchscreen | Working | FocalTech `edt-ft5x06` over I2C |
| Buttons | Working | Power (`pmk8350-pwrkey`) and Volume Up/Down (`gpio-keys`), wakes from sleep |
| UFS 4.0 storage | Working | Rootfs on `userdata` (`/dev/sda25`, 4K sector ext4), auto-resized on first boot + zram |
| Wi-Fi | Working | WCN7850 (`ath12k` over PCIe Gen2 x2), `pcie_aspm.policy=powersave`, reconnects after sleep |
| Bluetooth | Working | WCN7850 over UART (`hci0`), BlueZ + audio headsets |
| 4G LTE / SMS | Working | `ModemManager` + IPA v5.5 (`rmnet_ipa0` / `qmapmux0.0`) + `qrtr`, `pd-mapper`, `rmtfs`, `tqftpserv`; SMS works on 3G/4G via `chatty` |
| Cellular calls | Partial | Incoming/outgoing call signaling works on 2G/3G via `gnome-calls` (LTE CSFB depends on carrier, no VoLTE); no cellular voice audio yet because mainline Linux lacks SM8550 AudioReach voice call routing |
| Speakers | Working | Dual Cirrus Logic `CS35L45` over `SENARY_MI2S_RX` + AudioReach + ALSA UCM2 + PipeWire |
| Battery / charging | Working | `qcom-battmgr` (percentage, charging state, voltage/current/temp) + offline charger mode when powered off and plugged into wall power (`androidboot.mode=charger` -> `rog7-charger.target`) |
| Sensors / rotation | Working | `hexagonrpcd` (`rootpd` + `sensorspd`) + `iio-sensor-proxy`, mount matrix calibrated |
| Flashlight | Working | Rear LED (`white:flash`), works from Plasma quick settings |
| Deep sleep / power | Working | `mem` (`deep`) suspend tested via `rtcwake`; DDR scales down to 547 MHz at idle (including cable-less cold boot) |
| USB RNDIS / SSH | Working | `172.16.42.1/24` on the bottom USB-C port, works on cold boot without cable and hot-plug (`qcom,select-utmi-as-pipe-clk`) |
| Cameras | Partial | Rear ultrawide (`ov13b10`) and macro (`ov8856`) capture via `qcom-camss` + `libcamera`, ISP/AWB tuning still rough |
| Built-in mic / 3.5 mm | Not working | `WCD9385` stays `UNATTACHED` on both SoundWire buses (`swr1`/`swr2`) even with verified rails (`S6G=1.856V`, `L15B=1.8V`, `BOB1=3.32V`), `gpio108` reset, and exact 9.600 MHz clocks. Bluetooth headset / USB-C mic works as a workaround |
| Vibration | Not working | Uses external `awinic,haptic_hv` on I2C `0x5a`, no mainline driver yet |

## Notes & workarounds

- **ARM64 bootloader shim (`boot/shim/`):** ASUS ABL expects header v4 in `boot_a` and ignores appended DTBs or ramdisks. To avoid modifying `vendor_boot_a`/`init_boot_a`, the shim is packed as the kernel payload together with `sm8550-asus-ai2205.dtb`, Linux `Image`, and the zstd `initramfs` in a 72 MiB layout. At early boot it copies the real memory map from ABL's FDT into the mainline DTB, sets `linux,initrd-start`/`end`, detects `androidboot.mode=charger` in ABL's `bootargs` or `#BOOTCONFIG` trailer (booting `rog7-charger.target` for screen-off offline charging), and jumps to the kernel.
- **DDR frequency scaling & cable-less USB:** two issues previously blocked `sync_state()` on `qnoc-sm8550` interconnects and pinned DDR at 2736 MHz: unused `crypto@1dfa000` (`qce`) without a loaded driver, and `usb@a600000` hitting `dwc3-qcom` soft-reset `-ETIMEDOUT` on cable-less cold boot without `qcom,select-utmi-as-pipe-clk`. Disabling `crypto@1dfa000` and setting `qcom,select-utmi-as-pipe-clk` in the DTS lets `sync_state()` complete, DDR drop to 547 MHz, and USB RNDIS hot-plug work cleanly.
- **Sensors boot race:** upstream `hexagonrpcd-adsp-*.service` units ship with `ConditionPathExists=/dev/fastrpc-adsp`, which fails if systemd checks before ADSP exposes the device node. The drop-ins in `configs/systemd/` clear `ConditionPathExists=` and wait via `rog7-wait-fastrpc.sh`.
- **A/B slot retry counter (`qbootctl`):** Qualcomm ABL decrements `boot_a`'s `tries` counter on every reboot until `successful=1` is set in GPT; without it the slot stops booting after a few reboots. `qbootctl-mark-successful.service` runs `qbootctl -m` once on boot so normal reboots keep working indefinitely.
- **ModemManager suspend, MTU & calls/SMS:** `10-rog7-mm-suspend.conf` passes `--test-no-suspend-resume` with `Restart=always` to avoid an upstream `mm_iface_modem_count_bearers` assertion crash (`SIGABRT`) on suspend with `qmapmux`, and setting cellular `gsm.mtu=1496` + `ipv6.method=disabled` stops NetworkManager's 30s MTU warning loop. `rog7-calls-daemon.service` and `rog7-chatty-daemon.service` keep `gnome-calls` and `chatty` running in the background for incoming calls and SMS. If carrier LTE CSFB does not drop back for incoming calls, lock to 3G with `mmcli -m 0 --set-allowed-modes="2g|3g" --set-preferred-mode="3g"` (switch back to LTE with `"2g|3g|4g"`).
- **Battery life & screen-off power:** `powerdevilrc` disables automatic suspend (`AutoSuspendAction=0` to avoid `qcom-ipcc` / `mpss` / `lpass` 5–45s wake loops) and dims/turns off the screen quickly on battery (`35s`/`60s`), `10-rog7-powerdevil-no-ddcutil.conf` disables slow I2C DDC probing so PowerDevil registers immediately (fixing the missing brightness slider race), `rog7-screen-power.service` caps CPU frequencies while the display is off and restores full clocks immediately on Power press, `10-rog7-perf.conf` tunes `schedutil` rate-limiting (`10ms`/`5ms`), and `99-rog7-performance.conf` extends dirty writeback (`15s`, `laptop_mode=5`) to keep UFS 4.0 in low-power sleep longer. Running the display at `90 Hz` (with the `AMS678` ~865 MHz DSI bitclk fix) cuts screen-on DDR bandwidth by ~38% with clean blank/resume.
- **Memory, UFS 4.0 & GPU responsiveness:** `99-rog7-performance.conf` (`page-cluster=0`, `watermark_boost_factor=0`, `swappiness=100` for `lz4` zram), `10-rog7-perf.conf` (THP `madvise`, MGLRU `min_ttl_ms=1000`, Adreno 740 `polling_interval=10ms`, UFS `polling_interval=20ms`), `60-rog7-ufs-perf.rules` (`none` scheduler, `read_ahead_kb=128`, `rq_affinity=2`), `MESA_SHADER_CACHE_MAX_SIZE=2G`, and `systemd-oomd` keep UI/games responsive on 8 GB RAM.
- **Modem read-only mount:** `ro-modem-pr.service` mounts `modem_a` strictly read-only so `tqftpserv` can read carrier configs without touching stock partitions.

## Layout

```
boot/
  build-arch-boot.sh        packs shim + DTB + kernel + initramfs into header v4 boot_a
  shim/                     bare-metal ARM64 FDT/initrd loader (start.S, dtb_patch.c, linker.ld)
configs/
  audio/                    ALSA UCM2 (CS35L45), WirePlumber HiFi rule, AudioReach topology
  networkmanager/           Wi-Fi scan MAC randomization config
  plasma/                   kwinrc, powerdevilrc (screen-off idle, no suspend loop), kscreenlockerrc, networkmanagement.notifyrc
  ssh/                      key-only sshd hardening drop-in (10-rog7-security.conf)
  sysctl/                   zram / VM responsiveness tuning (99-rog7-performance.conf)
  systemd/                  deep sleep, journald 100M cap, resolved DNS/LLMNR, qbootctl-mark-successful, ModemManager drop-in, Calls/Chatty user daemons, offline charger target, screen-off power service, PowerDevil no-ddcutil drop-in, MGLRU/GPU/ASPM tmpfiles, hexagonrpcd/sensor drop-ins, ro-modem-pr
  udev/                     UFS 4.0 I/O tuning, camera permissions, SSC sensor mount matrix, rmtfs EFS symlinks
scripts/
  build-all.sh              rootless (userns) Arch ARM + Plasma Mobile rootfs builder
  chroot-setup.sh           in-chroot setup (configurable via ROG7_USER / ROG7_PASS / ROG7_TZ)
  usb-rndis-gadget.sh       configfs USB RNDIS gadget (172.16.42.1/24)
  stream-userdata-usb.sh    compressed USB rootfs flasher (works around ABL sparse bug)
  10-rog7-wifi-reconnect.sh systemd-sleep hook to trigger Wi-Fi rescan on resume
  rog7-charger-mode.py      offline charging handler (screen off, short Power shows %, hold Power reboots, unplug powers off)
  rog7-screen-power.py      caps CPU max freq while screen is off, restores immediately on Power key
  rog7-wait-fastrpc.sh      waits for /dev/fastrpc-adsp
  rog7-wait-ssc.sh          waits for QRTR service 400
```

Kernel sources (`7.3.6`), drivers, and `sm8550-asus-ai2205.dts` are in [linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205).

## Firmware

Proprietary blobs are not included in this repo. Pull them read-only from your own `vendor_a` and `modem_a` partitions into `/usr/lib/firmware/qcom/sm8550/asus/ai2205/`:

- GPU: `a740_zap.mbn`, `a740_sqe.fw`
- ADSP / sensors: `adsp.mdt`, `adsp_dtb.mdt`, `adsp.b*`, `battmgr.jsn`, plus sensor registry under `/usr/share/qcom/sm8550/asus/ai2205`
- Modem / IPA: `modem.mdt`, `modem_dtb.mdt`, `modem.b*`, `ipa_fws.mdt`, `ipa_fws.b*`
- Speakers: Cirrus Logic `cs35l45*` firmware/tuning files
- Wi-Fi / BT: `linux-firmware-atheros` + WCN7850 board data

## Building & flashing

Requirements on host: `dtc`, `clang`, `lld`, `llvm-objcopy`, `mkbootimg`, `avbtool`, `python3`.

```bash
git clone https://github.com/KoffikUwU/rog-phone-7-mainline-linux.git
git clone https://github.com/KoffikUwU/linux-asus-ai2205.git
cd rog-phone-7-mainline-linux

# Pack boot_a image (pass path to vmlinuz, initramfs, and your userdata ext4 UUID)
./boot/build-arch-boot.sh /path/to/vmlinuz /path/to/initramfs-rog7.img "<ROOT_UUID>"
```

Test in RAM first (Fastboot: `Power + Vol-`):

```bash
fastboot boot rog7-boot-a-shim.img
```

Flash permanently once verified in RAM (assuming rootfs is already on `userdata` and `vbmeta_a` has AVB disabled):

```bash
fastboot getvar current-slot
# must print: current-slot: a

# only once if vbmeta_a still has verity/verification enabled:
# fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta-disabled.img

fastboot flash boot_a rog7-boot-a-shim.img
fastboot reboot
```

USB SSH (bottom USB-C port, hot-plug supported):

```bash
sudo ip addr replace 172.16.42.2/24 dev <usb-iface>
sudo ip link set <usb-iface> up
ssh alarm@172.16.42.1
```

## License

GPL-2.0-only. See [LICENSE](LICENSE). Provided as-is; flashing is at your own risk.
