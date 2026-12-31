#!/bin/bash
set -euo pipefail

export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export LANG=C.UTF-8

ROOT_UUID="${ROOT_UUID:?ROOT_UUID must be set}"

echo "==> [chroot] Configuring pacman for build environment"
sed -i 's/^#IgnorePkg.*/IgnorePkg = linux-aarch64 linux-aarch64-headers/' /etc/pacman.conf
grep -q '^IgnorePkg' /etc/pacman.conf || sed -i '/^\[options\]/a IgnorePkg = linux-aarch64 linux-aarch64-headers' /etc/pacman.conf
grep -q '^DisableSandbox' /etc/pacman.conf || sed -i '/^\[options\]/a DisableSandbox' /etc/pacman.conf
sed -i 's/^CheckSpace/#CheckSpace/' /etc/pacman.conf
sed -i 's/^DownloadUser/#DownloadUser/' /etc/pacman.conf

echo "==> [chroot] Initializing Arch Linux ARM keyring (if needed)"
if [ ! -f /etc/pacman.d/gnupg/trustdb.gpg ]; then
  pacman-key --init
  pacman-key --populate archlinuxarm
fi

echo "==> [chroot] Removing stock linux-aarch64 kernel and bloated x86 firmware meta-package"
pacman -Rns --noconfirm linux-aarch64 2>/dev/null || true
pacman -Rdd --noconfirm linux-firmware 2>/dev/null || true
pacman -Rns --noconfirm \
  linux-firmware-amdgpu linux-firmware-intel linux-firmware-nvidia \
  linux-firmware-radeon linux-firmware-broadcom linux-firmware-mediatek \
  linux-firmware-realtek linux-firmware-marvell linux-firmware-mellanox \
  linux-firmware-liquidio linux-firmware-nfp linux-firmware-qlogic \
  linux-firmware-ti linux-firmware-amd linux-firmware-other 2>/dev/null || true
rm -rf /boot/Image* /boot/initramfs* /boot/dtbs /boot/boot.scr /boot/boot.txt

echo "==> [chroot] Full system upgrade"
for attempt in 1 2 3; do
  pacman -Syu --noconfirm --disable-download-timeout && break
  echo "WARN: pacman -Syu attempt $attempt failed, retrying in 3s..."
  sleep 3
done

echo "==> [chroot] Installing Plasma Mobile + hardware stack (NO Phosh/GNOME!)"
PKGS=(
  # Plasma Mobile desktop & apps
  plasma-mobile
  plasma-keyboard
  plasma-settings
  plasma-nm
  plasma-pa
  bluedevil
  kwin
  kscreen
  breeze
  sddm
  xdg-desktop-portal-kde
  qt6-wayland
  angelfish
  konsole
  dolphin
  kalk
  kclock
  koko
  kweather
  krecorder
  discover
  gnome-calls
  chatty
  noto-fonts
  ttf-dejavu

  # GPU (Adreno 740 Freedreno)
  mesa
  vulkan-freedreno

  # Audio (PipeWire + WirePlumber + ALSA UCM2)
  pipewire
  pipewire-pulse
  pipewire-alsa
  wireplumber
  alsa-ucm-conf
  alsa-utils

  # Networking, Wi-Fi, Bluetooth, Modem
  networkmanager
  modemmanager
  libqmi
  libmbim
  bluez
  bluez-utils
  wpa_supplicant
  iw
  wireless-regdb
  openssh

  # Mobile hardware & system utilities
  upower
  power-profiles-daemon
  iio-sensor-proxy
  callaudiod
  feedbackd
  zram-generator
  sudo
  mkinitcpio
  e2fsprogs
  dosfstools
  parted
  nano
  htop
  fastfetch
  xz
  zstd
  systemd-libs

  # Split firmware (Qualcomm / Atheros / Cirrus only)
  linux-firmware-atheros
  linux-firmware-qcom
  linux-firmware-cirrus
)

BUILD_PKGS=(
  gcc
  make
  meson
  ninja
  pkgconf
  binutils
)

for attempt in 1 2 3; do
  pacman -S --noconfirm --needed --disable-download-timeout "${PKGS[@]}" "${BUILD_PKGS[@]}" && break
  echo "WARN: pacman -S attempt $attempt failed, retrying in 3s..."
  sleep 3
done

echo "==> [chroot] Building & installing linux-msm daemons (qrtr, pd-mapper, rmtfs, tqftpserv)"
# 1. qrtr (libqrtr + qrtr-ns + qrtr-lookup)
cd /tmp/rog7-assets/src/qrtr
rm -rf build
meson setup build --prefix=/usr --buildtype=release
ninja -C build
ninja -C build install
ldconfig

# 2. pd-mapper
cd /tmp/rog7-assets/src/pd-mapper
make clean || true
make prefix=/usr
make prefix=/usr install

# 3. rmtfs
cd /tmp/rog7-assets/src/rmtfs
make clean || true
make prefix=/usr
make prefix=/usr install

# 4. tqftpserv
cd /tmp/rog7-assets/src/tqftpserv
rm -rf build
meson setup build --prefix=/usr --buildtype=release
ninja -C build
ninja -C build install

echo "==> [chroot] Removing temporary compiler toolchain"
pacman -Rns --noconfirm "${BUILD_PKGS[@]}" || true

echo "==> [chroot] Installing ROG7 kernel 7.3.6-r9 modules & boot files"
tar -xzf /tmp/rog7-assets/linux-postmarketos-qcom-sm8550-7.3.6-r9.apk -C / \
  --exclude='.SIGN*' --exclude='.PKGINFO' --exclude='boot/dtbs/*' usr/lib/modules boot/vmlinuz boot/config 2>/dev/null || \
  tar -xzf /tmp/rog7-assets/linux-postmarketos-qcom-sm8550-7.3.6-r9.apk -C / usr/lib/modules boot/vmlinuz boot/config
cp /tmp/rog7-assets/sm8550-asus-ai2205.dtb /boot/sm8550-asus-ai2205.dtb
depmod -a 7.3.6

echo "==> [chroot] Installing ROG7 proprietary firmware, AudioReach SD1 topology, UCM2, and configs"
mkdir -p /usr/lib/firmware /usr/lib/firmware/qcom/sm8550
tar -xzf /tmp/rog7-assets/firmware-asus-ai2205-1.tar.gz -C /usr/lib/firmware/
install -Dm644 /tmp/rog7-assets/ASUS-AI2205-tplg.bin /usr/lib/firmware/qcom/sm8550/ASUS-AI2205-tplg.bin

install -Dm644 /tmp/rog7-assets/ucm2/ASUS-AI2205.conf /usr/share/alsa/ucm2/Qualcomm/sm8550/ASUS-AI2205/ASUS-AI2205.conf
install -Dm644 /tmp/rog7-assets/ucm2/HiFi.conf /usr/share/alsa/ucm2/Qualcomm/sm8550/ASUS-AI2205/HiFi.conf
mkdir -p /usr/share/alsa/ucm2/conf.d/sm8550
ln -sf ../../Qualcomm/sm8550/ASUS-AI2205/ASUS-AI2205.conf /usr/share/alsa/ucm2/conf.d/sm8550/ASUS-AI2205.conf

install -Dm644 /tmp/rog7-assets/configs/51-asus-ai2205-hifi.conf /etc/wireplumber/wireplumber.conf.d/51-asus-ai2205-hifi.conf
install -Dm644 /tmp/rog7-assets/configs/90-asus-ai2205-rmtfs.rules /usr/lib/udev/rules.d/90-asus-ai2205-rmtfs.rules
install -Dm644 /tmp/rog7-assets/configs/rmtfs-override.conf /etc/systemd/system/rmtfs.service.d/10-asus-ai2205.conf
install -Dm644 /tmp/rog7-assets/configs/ro-modem-pr.service /etc/systemd/system/ro-modem-pr.service
install -Dm644 /tmp/rog7-assets/configs/kwinrc /etc/xdg/kwinrc

# USB RNDIS emergency SSH gadget service
install -Dm755 /tmp/rog7-assets/usb-rndis-gadget.sh /usr/local/sbin/rog7-usb-rndis.sh
cat << 'EOF' > /etc/systemd/system/rog7-usb-rndis.service
[Unit]
Description=ASUS ROG Phone 7 USB RNDIS SSH Gadget (172.16.42.1)
After=network-pre.target systemd-udev-settle.service
Before=sshd.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/rog7-usb-rndis.sh

[Install]
WantedBy=multi-user.target
EOF

# First-boot growfs service to expand ext4 rootfs to full userdata partition size
cat << 'EOF' > /etc/systemd/system/rog7-growfs.service
[Unit]
Description=Expand root ext4 filesystem to full userdata partition
DefaultDependencies=no
After=systemd-remount-fs.service
Before=local-fs.target
ConditionPathExists=!/var/lib/rog7-growfs.done

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'DEV=$(findmnt -no SOURCE /) && resize2fs "$DEV" && touch /var/lib/rog7-growfs.done'

[Install]
WantedBy=local-fs.target
EOF

echo "==> [chroot] Configuring locale, timezone, hostname, users"
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
sed -i 's/^#ru_RU.UTF-8/ru_RU.UTF-8/' /etc/locale.gen
locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf
ln -sf "/usr/share/zoneinfo/${ROG7_TZ:-UTC}" /etc/localtime
echo "rog7-arch" > /etc/hostname

cat << 'EOF' > /etc/hosts
127.0.0.1   localhost
::1         localhost
127.0.1.1   rog7-arch.localdomain rog7-arch
EOF

# Configure default user (override via ROG7_USER / ROG7_PASS env vars)
ROG7_USER="${ROG7_USER:-alarm}"
ROG7_PASS="${ROG7_PASS:-147147}"
if [ "$ROG7_USER" != "alarm" ]; then
  userdel -r alarm 2>/dev/null || true
fi
if ! id "$ROG7_USER" >/dev/null 2>&1; then
  useradd -m -G wheel,audio,video,input,network,storage,rfkill -s /bin/bash "$ROG7_USER"
fi
echo "${ROG7_USER}:${ROG7_PASS}" | chpasswd
echo "root:${ROG7_PASS}" | chpasswd
echo "%wheel ALL=(ALL:ALL) ALL" > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

# Optional SSH public key (provide via ROG7_SSH_PUBKEY=/path/to/id_ed25519.pub)
if [ -f /tmp/rog7-assets/authorized_keys ]; then
  mkdir -p /root/.ssh "/home/${ROG7_USER}/.ssh"
  cp /tmp/rog7-assets/authorized_keys /root/.ssh/authorized_keys
  cp /tmp/rog7-assets/authorized_keys "/home/${ROG7_USER}/.ssh/authorized_keys"
  chmod 700 /root/.ssh "/home/${ROG7_USER}/.ssh"
  chmod 600 /root/.ssh/authorized_keys "/home/${ROG7_USER}/.ssh/authorized_keys"
  chown -R "${ROG7_USER}:${ROG7_USER}" "/home/${ROG7_USER}/.ssh"
  mkdir -p /etc/ssh/sshd_config.d
  cat << 'EOF' > /etc/ssh/sshd_config.d/10-rog7-security.conf
PermitRootLogin prohibit-password
PasswordAuthentication no
KbdInteractiveAuthentication no
EOF
fi
sed -i 's/^#PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config

echo "==> [chroot] Configuring SDDM for Plasma Mobile Wayland"
ls -la /usr/share/wayland-sessions/ || true
mkdir -p /etc/sddm.conf.d
SESSION_NAME="plasma-mobile"
if [ -f /usr/share/wayland-sessions/plasma-mobile.desktop ]; then
  SESSION_NAME="plasma-mobile"
else
  SESSION_NAME="$(basename "$(ls /usr/share/wayland-sessions/*.desktop 2>/dev/null | head -n 1)" .desktop || echo plasma-mobile)"
fi
echo "Selected Wayland session: $SESSION_NAME"

cat << EOF > /etc/sddm.conf.d/10-plasma-mobile.conf
[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell

[Wayland]
CompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1 --inputmethod plasma-keyboard

[Autologin]
User=${ROG7_USER}
Session=${SESSION_NAME}
Relogin=false
EOF

echo "==> [chroot] Configuring fstab, zram, NM usb0 unmanaged"
cat << EOF > /etc/fstab
UUID=${ROOT_UUID}  /  ext4  defaults,noatime  0  1
EOF

cat << 'EOF' > /etc/systemd/zram-generator.conf
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = lz4
EOF

grep -q '^MESA_SHADER_CACHE_MAX_SIZE=' /etc/environment 2>/dev/null || echo 'MESA_SHADER_CACHE_MAX_SIZE=2G' >> /etc/environment

mkdir -p /etc/NetworkManager/conf.d
cat << 'EOF' > /etc/NetworkManager/conf.d/10-usb0-unmanaged.conf
[keyfile]
unmanaged-devices=interface-name:usb0
EOF

echo "==> [chroot] Checking installed Qualcomm systemd units and enabling services"
ls -la /usr/lib/systemd/system/qrtr* /usr/lib/systemd/system/pd-mapper* /usr/lib/systemd/system/rmtfs* /usr/lib/systemd/system/tqftpserv* 2>/dev/null || true

for svc in \
  sddm.service \
  NetworkManager.service \
  systemd-resolved.service \
  ModemManager.service \
  bluetooth.service \
  sshd.service \
  power-profiles-daemon.service \
  iio-sensor-proxy.service \
  qrtr-ns.service \
  pd-mapper.service \
  rmtfs.service \
  tqftpserv.service \
  ro-modem-pr.service \
  rog7-usb-rndis.service \
  rog7-growfs.service; do
  systemctl enable "$svc" 2>&1 || echo "WARN: could not enable $svc"
done

echo "==> [chroot] Building clean Arch mkinitcpio initramfs (NO debug-shell!)"
cat << 'EOF' > /etc/mkinitcpio.conf
MODULES=(panel_samsung_ams678 edt_ft5x06)
BINARIES=()
FILES=()
HOOKS=(base udev modconf block filesystems fsck)
COMPRESSION="zstd"
COMPRESSION_OPTIONS=(-9)
EOF

mkinitcpio -k 7.3.6 -g /boot/initramfs-rog7.img
ls -lh /boot/initramfs-rog7.img

echo "==> [chroot] Restoring clean pacman.conf & clearing package cache"
sed -i '/^DisableSandbox/d' /etc/pacman.conf
sed -i 's/^#CheckSpace/CheckSpace/' /etc/pacman.conf
sed -i 's/^#DownloadUser/DownloadUser/' /etc/pacman.conf
rm -rf /var/cache/pacman/pkg/*
rm -rf /tmp/rog7-assets /tmp/chroot-setup.sh
echo "==> [chroot] ALL DONE!"
