<div align="center">

# 📱 Mainline Linux on ASUS ROG Phone 7 (`AI2205`)

### Arch Linux ARM (`aarch64`) + KDE Plasma Mobile 6 on Snapdragon 8 Gen 2 (`SM8550`)

[![SoC](https://img.shields.io/badge/SoC-Qualcomm%20SM8550%20(8%20Gen%202)-3253DC?style=for-the-badge&logo=qualcomm&logoColor=white)](https://www.qualcomm.com/)
[![Kernel](https://img.shields.io/badge/Linux%20Kernel-7.3.6%20Mainline-FCC624?style=for-the-badge&logo=linux&logoColor=black)](https://kernel.org/)
[![Distro](https://img.shields.io/badge/OS-Arch%20Linux%20ARM-1793D1?style=for-the-badge&logo=archlinux&logoColor=white)](https://archlinuxarm.org/)
[![DE](https://img.shields.io/badge/UI-KDE%20Plasma%20Mobile%206-1D99F3?style=for-the-badge&logo=kde&logoColor=white)](https://plasma-mobile.org/)
[![Release](https://img.shields.io/github/v/release/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=10B981)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest)
[![License](https://img.shields.io/badge/License-GPL--2.0-green?style=for-the-badge)](LICENSE)
[![Stars](https://img.shields.io/github/stars/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=F59E0B)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/stargazers)
[![Last Commit](https://img.shields.io/github/last-commit/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=8B5CF6)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/commits/main)

**ENG** | **[RU](README.ru.md)**

---

*A complete mainline Linux bring-up for the **ASUS ROG Phone 7 (`AI2205`)** featuring a custom bare-metal ARM64 bootloader shim, native 144 Hz AMOLED DRM driver, Adreno 740 GPU acceleration, stereo speakers, Wi-Fi 7, Bluetooth, 4G LTE modem, sensors, cameras, and working deep sleep.*

</div>

---

> [!CAUTION]
> ### ⚠️ CRITICAL SAFETY RULES — READ BEFORE FLASHING
> Unlocking and flashing Qualcomm SM8550 devices can brick your phone into **Qualcomm EDL (9008)** mode if done carelessly. Follow these **non-negotiable** rules:
> 1. **ALWAYS back up your EFS & calibration partitions first** (`modemst1`, `modemst2`, `fsg`, `fsc`, `persist`, `asuskey*`) and keep them strictly offline — **never lose or overwrite them**.
> 2. **NEVER run `fastboot set_active b`** and **NEVER touch `xbl`, `abl`, `tz`, `hyp`, `aop`, `devcfg`, `vendor_boot`, `init_boot`, or `dtbo`**.
> 3. **ALWAYS test new kernels in RAM first** using `fastboot boot rog7-boot-a-shim.img` before flashing anything permanently.
> 4. When flashing permanently, verify `fastboot getvar current-slot` returns **`a`**, and flash **ONLY `boot_a`** (plus `userdata` on initial installation).

---

## 🔗 Ecosystem Repositories

| Repository | Purpose |
| :--- | :--- |
| **[`KoffikUwU/rog-phone-7-mainline-linux`](https://github.com/KoffikUwU/rog-phone-7-mainline-linux)** *(this repo)* | Arch Linux ARM + KDE Plasma Mobile 6 distribution, bare-metal ARM64 bootloader shim, configs & `boot_a` image |
| **[`KoffikUwU/linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205)** | Dedicated Mainline Linux `7.3.6` kernel source tree, drivers (`AMS678`, `IPA v5.5`, `ASoC`), `sm8550-asus-ai2205.dts` & kernel releases |
| **[`KoffikUwU/rog-phone-7-bootloader-unlock`](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock)** | Offline bootloader unlock guide & reverse-engineered `fastboot oem auth-hash_2` hash calculator |

---

## 📋 Device Specifications

| Specification | Details |
| :--- | :--- |
| **Model / Codename** | ASUS ROG Phone 7 (`AI2205`, board `ER`) |
| **SoC** | Qualcomm Snapdragon 8 Gen 2 (`SM8550` / `kalama`, 1+4+3 Kryo) |
| **GPU** | Qualcomm Adreno 740 (`Freedreno` / `Turnip` Vulkan + OpenGL) |
| **Display** | 6.78" Samsung `AMS678` AMOLED, `1080×2448`, up to 144 Hz (`MSM DRM` + DSC) |
| **Touchscreen** | FocalTech `FT5x06` (`edt-ft5x06` over I2C) |
| **Storage** | 256 GB UFS 4.0 (4K sector size, Arch rootfs on `userdata` `/dev/sda25`) |
| **Connectivity** | Qualcomm `WCN7850` (Wi-Fi 7 via `ath12k` PCIe + Bluetooth via UART) & SM8550 4G/5G Modem (`IPA v5.5`) |
| **Audio** | Dual Cirrus Logic `CS35L45` stereo speaker amps (`SENARY_MI2S_RX` + AudioReach) + `WCD9385` codec |
| **Cameras** | Rear ultrawide `OV13B10`, rear macro `OV8856` (`qcom-camss` + `libcamera`), rear flash LED |

---

## 🧩 Hardware Support Status

| Subsystem | Status | Implementation & Notes |
| :--- | :---: | :--- |
| **Boot / Bootloader** | ✅ Working | Autonomous boot from `boot_a` via bare-metal **ARM64 DTB+initramfs shim** (Android header v4) |
| **Display (AMOLED)** | ✅ Working | Custom `panel-samsung-ams678` MSM DRM driver (`1080×2448` @ **144 / 120 / 90 / 60 Hz**, hardware backlight) |
| **GPU (Adreno 740)** | ✅ Working | Hardware acceleration via `msm` + `Mesa Freedreno` / `Turnip` (smooth Plasma Mobile 6 Wayland) |
| **Touchscreen** | ✅ Working | `edt-ft5x06` multitouch, responsive in Wayland & Plasma Virtual Keyboard |
| **Physical Buttons** | ✅ Working | Power key (`pmk8350-pwrkey`) & Volume Up/Down (`gpio-keys`) with wake support |
| **UFS 4.0 Storage** | ✅ Working | Full read/write speed on `userdata` (`/dev/sda25`), auto-resize ext4 rootfs + `zram` swap |
| **Wi-Fi (WCN7850)** | ✅ Working | `ath12k` over PCIe Gen2 x2 with `pcie_aspm.policy=powersave` & power save enabled |
| **Bluetooth** | ✅ Working | `hci0` via `WCN7850` UART (`BlueZ` + audio headphones/HFP headset support) |
| **4G LTE Cellular** | ✅ Working | `ModemManager` + `IPA v5.5` (`rmnet_ipa0` / `qmapmux0.0`) + `qrtr` / `pd-mapper` / `rmtfs` / `tqftpserv` |
| **Stereo Speakers** | ✅ Working | Dual `CS35L45` via `SENARY_MI2S_RX` + AudioReach topology + ALSA UCM2 + PipeWire |
| **Battery & Charging** | ✅ Working | `qcom-battmgr` (percentage, charging status, voltage/current/temperature reporting) |
| **Sensors & Auto-Rotate** | ✅ Working | `hexagonrpcd` (`rootpd` + `sensorspd`) + `iio-sensor-proxy` (boot race fixed, calibrated mount matrix) |
| **Flashlight** | ✅ Working | Hardware LED (`white:flash`), works from Plasma Quick Settings |
| **Deep Sleep & Power** | ✅ Working | `mem` (`deep`) suspend verified via `rtcwake`; DDR dynamic scaling down to **547 MHz** (`crypto@1dfa000` disabled) |
| **USB RNDIS / SSH** | ✅ Working | Built-in USB Ethernet gadget (`172.16.42.1/24`) for reliable SSH access |
| **Cameras (`OV13B10`/`OV8856`)** | ⚠️ Partial | `qcom-camss` + `libcamera` capture works; ISP/AWB color tuning still needs refinement |
| **Built-in Mic & 3.5 mm Jack** | ❌ Not Working | `WCD9385` stays `UNATTACHED` on SoundWire `swr1`/`swr2` (use Bluetooth HFP or USB-C mic as workaround) |
| **Haptics (Vibration)** | ❌ Not Working | Uses external `awinic,haptic_hv` I2C controller (no upstream mainline driver yet) |

---

## 🔬 Technical Highlights

### 1. Bare-Metal ARM64 Bootloader Shim ([`boot/shim/`](boot/shim/))
ASUS ROG Phone 7's `ABL` expects Android Boot Image **Header v4** (`boot_a`) and ignores standard appended DTBs or ramdisks placed in `boot.img`.  
To achieve clean autonomous booting **without touching `vendor_boot_a` or `init_boot_a`**, this port packages a compact bare-metal ARM64 shim (`start.S` + `dtb_patch.c`) as the `boot_a` kernel payload:
- Embeds the compiled mainline `sm8550-asus-ai2205.dtb`, Linux `7.3.6` `Image`, and Arch `initramfs` (`zstd`) inside a single 72 MiB contiguous layout.
- At early boot (before MMU), copies real memory nodes and bootloader parameters from ABL's FDT into our mainline DTB, patches `linux,initrd-start` / `linux,initrd-end`, and jumps cleanly into the mainline kernel.

### 2. Custom Samsung `AMS678` OLED Driver ([`linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205))
Reverse-engineered MIPI-DSI DCS initialization and DSC 1.1 parameters from stock DT into a native DRM panel driver (`panel-samsung-ams678.c`) supporting **60 / 90 / 120 / 144 Hz** modes and smooth hardware backlight control via `ae94000.dsi.0`. *(165 Hz is intentionally omitted because panel resume from blanking is unreliable at 165 Hz.)*

### 3. Deep Sleep & DDR Dynamic Frequency Scaling
- Disabling the unused `crypto@1dfa000` (`qce`) node in [`sm8550-asus-ai2205.dts`](https://github.com/KoffikUwU/linux-asus-ai2205/blob/main/arch/arm64/boot/dts/qcom/sm8550-asus-ai2205.dts) unblocks `sync_state()` on `qnoc-sm8550` interconnects — allowing DDR to scale dynamically from `2736 MHz` down to **`547 MHz`** at idle.
- `pcie_aspm.policy=powersave` reduces WCN7850 idle power without breaking Wi-Fi resume.
- `hexagonrpcd` systemd drop-ins clear the default `ConditionPathExists=/dev/fastrpc-adsp` race condition so `rog7-wait-fastrpc.sh` runs reliably on every cold boot.
- Verified `deep` suspend (`rtcwake -m mem -s 6`) with clean resume of OLED, Wi-Fi, 4G modem, speakers, and sensors.

### 4. Modem & AudioReach Bring-Up
- Includes IPA v5.5 patches (`0002`, `0005`, `0006`) for SM8550 SMEM size (`0x9000`) and modem RX buffer sizing so 4G LTE data flows reliably via `ModemManager`.
- `ro-modem-pr.service` mounts `modem_a` strictly **read-only** so `tqftpserv` can serve carrier configs without ever modifying stock partitions.
- Dual `CS35L45` amplifiers run via AudioReach (`ASUS-AI2205-tplg.bin`) + ALSA UCM2 + PipeWire (`51-asus-ai2205-hifi.conf`).

---

## 📁 Repository Structure

```text
rog-phone-7-mainline-linux/
├── boot/
│   ├── build-arch-boot.sh            # Compiles DTB + ARM64 shim + header v4 boot_a image
│   └── shim/                         # Bare-metal ARM64 FDT/initrd loader (start.S, dtb_patch.c, linker.ld)
├── configs/
│   ├── audio/                        # ALSA UCM2, WirePlumber profile & open AudioReach topology
│   ├── plasma/                       # KWin mobile defaults, PowerDevil (5m sleep) & KScreenLocker
│   ├── systemd/                      # Deep sleep, DNSSEC=no, hexagonrpcd/sensor race fixes, modem RO mount
│   └── udev/                         # Camera, SSC sensor mount matrix & rmtfs EFS symlinks
├── scripts/
│   ├── build-all.sh                  # Unprivileged Arch Linux ARM + Plasma Mobile rootfs builder
│   ├── chroot-setup.sh               # Configurable in-chroot system setup (ROG7_USER/PASS/TZ/SSH)
│   ├── usb-rndis-gadget.sh           # USB RNDIS SSH gadget (172.16.42.1/24)
│   ├── stream-userdata-usb.sh        # Compressed USB rootfs flasher (bypasses ABL sparse bug)
│   ├── 10-rog7-wifi-reconnect.sh     # Fast Wi-Fi rescan/reconnect hook on deep sleep resume
│   ├── rog7-wait-fastrpc.sh          # FastRPC readiness helper for hexagonrpcd
│   └── rog7-wait-ssc.sh              # QRTR service 400 readiness helper for iio-sensor-proxy
├── README.md                         # English documentation
├── README.ru.md                      # Russian documentation
└── LICENSE                           # GPL-2.0-only
```

> Kernel sources (`7.3.6`), drivers, `sm8550-asus-ai2205.dts`, and kernel releases live in **[`KoffikUwU/linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205)**.

---

## 🚀 Quick Start (Build & Flash Guide)

> [!TIP]
> - **Need to unlock your bootloader first?** See **[KoffikUwU/rog-phone-7-bootloader-unlock](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock)**.
> - **Need the Linux `7.3.6` kernel sources, DTB, or modules?** See **[KoffikUwU/linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205)**.
> - **Want the ready-to-flash `boot_a` image & initramfs?** Download `rog7-boot-a-shim.img`, `vbmeta-disabled.img`, and `initramfs-rog7.img` from **[GitHub Releases (`v1.0.0`)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest)**.

```bash
git clone https://github.com/KoffikUwU/rog-phone-7-mainline-linux.git
cd rog-phone-7-mainline-linux
```

### 1. Proprietary Firmware (Not Included)
Proprietary Qualcomm/ASUS firmware binaries are **not redistributed** in this repository. Extract them **read-only** from your own device's stock `vendor_a` and `modem_a` partitions into `/usr/lib/firmware/qcom/sm8550/asus/ai2205/`:
- **GPU:** `a740_zap.mbn`, `a740_sqe.fw`
- **ADSP & Sensors:** `adsp.mdt`, `adsp_dtb.mdt`, `adsp.b*`, `battmgr.jsn`, plus `/usr/share/qcom/sm8550/asus/ai2205` sensor registries
- **Modem & IPA:** `modem.mdt`, `modem_dtb.mdt`, `modem.b*`, `ipa_fws.mdt`, `ipa_fws.b*`
- **Speakers:** Cirrus Logic `cs35l45*` firmware/tuning blobs
- **Wi-Fi / BT:** `linux-firmware-atheros` + `WCN7850` board data

### 2. Build the Boot Image (`boot_a` Shim)
Requires `dtc`, `clang`, `lld`, `llvm-objcopy`, `mkbootimg`, `avbtool`, and `python3`:
```bash
./boot/build-arch-boot.sh /path/to/vmlinuz /path/to/initramfs-rog7.img "<ROOT_EXT4_UUID>"
```
This outputs `rog7-boot-a-shim.img` and `vbmeta-disabled.img`.

### 3. Test Safely in RAM First
Boot the phone into Fastboot (`Power + Vol-`) and test **without flashing**:
```bash
fastboot boot rog7-boot-a-shim.img
```

### 4. Permanent Autonomous Flash (`boot_a` Only)
Once verified in RAM and your Arch rootfs is installed on `userdata`:
```bash
fastboot getvar current-slot
# MUST print: current-slot: a

# Only needed once if AVB/verity is not already disabled on vbmeta_a:
# fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta-disabled.img

fastboot flash boot_a rog7-boot-a-shim.img
fastboot reboot
```

### 5. Emergency USB SSH Access
When connected to a PC over USB, the phone exposes an RNDIS Ethernet gadget at `172.16.42.1/24`:
```bash
# On host PC (replace <usb-iface> with your USB Ethernet interface):
sudo ip addr replace 172.16.42.2/24 dev <usb-iface>
sudo ip link set <usb-iface> up
ssh alarm@172.16.42.1
```

---

## 🛠️ Known Issues & Roadmap

- **WCD9385 SoundWire (`swr1`/`swr2`):** Power rails (`S6G = 1.856V`, `L15B = 1.8V`, `BOB1 = 3.32V`), `gpio108` reset, and exact `9.600 MHz` SoundWire clocks are verified on hardware, yet `WCD9385` remains `UNATTACHED` on both buses. Bluetooth HFP/HSP headsets and USB-C audio adapters work as a drop-in replacement.
- **Camera ISP Tuning:** `OV13B10` (ultrawide) and `OV8856` (macro) stream frames via `libcamera`, but need proper tuning files for accurate white balance and noise reduction.
- **Haptics:** Needs a mainline driver for `awinic,haptic_hv` (`I2C 0x5a`).
- **Upstream Goal:** Clean up `sm8550-asus-ai2205.dts` and `panel-samsung-ams678.c` for submission to mainline Linux & `pmaports`.

---

## 🙏 Credits & Disclaimer

- Built on the shoulders of the **Linux kernel (`linux-msm` / Qualcomm SM8550)**, **postmarketOS**, **Arch Linux ARM**, **KDE Plasma Mobile**, **Freedreno/Mesa**, and **hexagonrpc** communities.
- **Disclaimer:** This project is provided *"as is"* without warranty of any kind. You are solely responsible for any modifications made to your device.
