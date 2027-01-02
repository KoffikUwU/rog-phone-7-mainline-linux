[ENG](README.md) | **RU**

# ASUS ROG Phone 7 (AI2205) — Mainline Linux

Порт Arch Linux ARM (`aarch64`) + KDE Plasma Mobile 6 на mainline-ядре Linux `7.3.6` для ASUS ROG Phone 7 (`AI2205`, Snapdragon 8 Gen 2 / SM8550). Грузится автономно без ПК с `boot_a`, корень системы лежит в `userdata` (`/dev/sda25`).

Связанные репозитории:
- [linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205) — исходники ядра Linux `7.3.6`, драйверы, `sm8550-asus-ai2205.dts`, defconfig и релизы ядра
- [rog-phone-7-bootloader-unlock](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock) — офлайн-разблокировка загрузчика без ключа ASUS (`fastboot oem auth-hash_2`)

Готовый образ `rog7-boot-a-shim.img`, `vbmeta-disabled.img` и `initramfs-rog7.img` лежат в [Releases](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest).

## Правила безопасности перед прошивкой

Чтобы не улететь в EDL 9008 и не разбирать телефон под тестпоинты:

1. Сначала сними бэкап EFS и калибровок (`modemst1`, `modemst2`, `fsg`, `fsc`, `persist`, `asuskey*`) и храни его отдельно.
2. Никогда не выполняй `fastboot set_active b` и не трогай `xbl`, `abl`, `tz`, `hyp`, `aop`, `devcfg`, `vendor_boot`, `init_boot`, `dtbo`.
3. Любой новый `boot.img` сначала проверяй в RAM через `fastboot boot`.
4. Перед прошивкой на постоянку убедись, что `fastboot getvar current-slot` выдаёт `a`, и шей только `boot_a` (и `userdata` при первичной установке).

## Что работает

Проверено на ROG Phone 7 (`AI2205`, WW, плата ER).

| Компонент | Статус | Заметки |
|---|---|---|
| Загрузка | Работает | Автономный старт с `boot_a` через bare-metal ARM64-шим (header v4) |
| Дисплей | Работает | Samsung `AMS678` AMOLED (`1080x2448`), 60/90/120/144 Гц, яркость (`ae94000.dsi.0`). 165 Гц убраны, т.к. после гашения экрана панель на них часто не просыпается |
| GPU | Работает | Adreno 740, Mesa Freedreno / Turnip, Plasma Mobile 6 Wayland работает плавно |
| Тачскрин | Работает | FocalTech `edt-ft5x06` по I2C |
| Кнопки | Работает | Питание (`pmk8350-pwrkey`) и громкость (`gpio-keys`), будят из сна |
| Память UFS 4.0 | Работает | Корень на `userdata` (`/dev/sda25`, ext4 4K), авторасширение при первом старте + zram |
| Wi-Fi | Работает | WCN7850 (`ath12k` на PCIe Gen2 x2), `pcie_aspm.policy=powersave`, переподключается после сна |
| Bluetooth | Работает | WCN7850 по UART (`hci0`), BlueZ + наушники/гарнитуры |
| 4G LTE / SMS | Работает | `ModemManager` + IPA v5.5 (`rmnet_ipa0` / `qmapmux0.0`) + `qrtr`, `pd-mapper`, `rmtfs`, `tqftpserv`; SMS работают в 3G/4G через `chatty` |
| Сотовые звонки | Частично | Входящие/исходящие вызовы проходят в 2G/3G через `gnome-calls` (в 4G зависит от CSFB у оператора, VoLTE нет); голоса в сотовом канале пока нет — в mainline Linux ещё не реализован AudioReach Voice для SM8550 |
| Динамики | Работает | Два `CS35L45` по `SENARY_MI2S_RX` + AudioReach + ALSA UCM2 + PipeWire |
| Батарея и зарядка | Работает | `qcom-battmgr` (процент, статус зарядки, ток/напряжение/температура) + офлайн-зарядка при выключенном телефоне от розетки (`androidboot.mode=charger` → `rog7-charger.target`) |
| Датчики и поворот | Работает | `hexagonrpcd` (`rootpd` + `sensorspd`) + `iio-sensor-proxy`, оси откалиброваны |
| Фонарик | Работает | Задний светодиод (`white:flash`), работает из шторки Plasma |
| Глубокий сон | Работает | `mem` (`deep`) проверен через `rtcwake`; DDR сбрасывает частоту до 547 МГц в простое (в т.ч. при старте без кабеля) |
| USB RNDIS / SSH | Работает | `172.16.42.1/24` на нижнем USB-C, работает при холодном старте без кабеля и на горячую (`qcom,select-utmi-as-pipe-clk`) |
| Камеры | Частично | Ширик (`ov13b10`) и макро (`ov8856`) снимают через `qcom-camss` + `libcamera`, но нужен тюнинг ISP/баланса белого |
| Встроенный мик / 3.5 мм | Не работает | `WCD9385` не отзывается на SoundWire (`swr1`/`swr2`) несмотря на проверенные питания (`S6G=1.856В`, `L15B=1.8В`, `BOB1=3.32В`), ресет `gpio108` и 9.600 МГц на обеих шинах. Как обход — Bluetooth-гарнитура или USB-C микрофон |
| Вибромотор | Не работает | Внешний `awinic,haptic_hv` на I2C `0x5a`, драйвера в mainline пока нет |

## Технические детали и грабли

- **ARM64-шим (`boot/shim/`):** загрузчик ASUS (`ABL`) требует header v4 в `boot_a` и игнорирует стандартно приклеенный DTB/ramdisk. Чтобы не трогать `vendor_boot_a` и `init_boot_a`, шим упакован как ядро вместе с `sm8550-asus-ai2205.dtb`, Linux `Image` и zstd `initramfs` в единый образ 72 МиБ. При старте он копирует карту памяти из FDT загрузчика в наш DTB, прописывает `linux,initrd-start`/`end`, распознаёт `androidboot.mode=charger` из `bootargs` или `#BOOTCONFIG` (запуская тихую офлайн-зарядку `rog7-charger.target` с погашенным экраном) и передаёт управление ядру.
- **Частоты DDR и USB без кабеля:** раньше две вещи держали `sync_state()` на интерконнектах `qnoc-sm8550` и лочили память на 2736 МГц — неиспользуемый `crypto@1dfa000` (`qce`) без драйвера и таймаут софт-ресета `usb@a600000` (`-ETIMEDOUT`) при старте без кабеля из-за отсутствия `qcom,select-utmi-as-pipe-clk`. После отключения `crypto@1dfa000` и добавления `qcom,select-utmi-as-pipe-clk` в DTS `sync_state()` завершается, DDR спокойно сбрасывается до 547 МГц, а USB RNDIS подхватывается на горячую.
- **Гонка старта датчиков:** в штатных юнитах `hexagonrpcd-adsp-*.service` стоит `ConditionPathExists=/dev/fastrpc-adsp` — если systemd проверял его чуть раньше появления узла ADSP, сервис просто пропускался. Drop-in в `configs/systemd/` сбрасывает это условие и ждёт узел через `rog7-wait-fastrpc.sh`.
- **Счётчик попыток A/B слота (`qbootctl`):** загрузчик Qualcomm ABL уменьшает `tries` у `boot_a` на каждом ребуте, пока в GPT не стоит `successful=1` — без этого после пары перезагрузок слот перестаёт грузиться. Сервис `qbootctl-mark-successful.service` запускает `qbootctl -m` при старте, после чего обычные ребуты работают без ПК.
- **ModemManager, MTU, звонки и SMS:** `10-rog7-mm-suspend.conf` запускает `ModemManager --test-no-suspend-resume` с `Restart=always` (убирает краш `SIGABRT` в `mm_iface_modem_count_bearers` при уходе в сон с `qmapmux`), а `gsm.mtu=1496` + `ipv6.method=disabled` на сотовом профиле убирают спам MTU каждые 30 секунд. Юзер-сервисы `rog7-calls-daemon.service` и `rog7-chatty-daemon.service` держат `gnome-calls` и `chatty` в фоне для приёма звонков и SMS. Если у оператора в 4G не срабатывает CSFB на входящих звонках, модем можно перевести в 3G командой `mmcli -m 0 --set-allowed-modes="2g|3g" --set-preferred-mode="3g"` (вернуть 4G — `"2g|3g|4g"`).
- **Автономность и простой с выключенным экраном:** в `powerdevilrc` автосон отключён (`AutoSuspendAction=0`, чтобы `qcom-ipcc` / `mpss` / `lpass` не будили телефон каждые 5–45 сек) и сокращены таймауты гашения экрана от батареи (`35`/`60` сек); `10-rog7-powerdevil-no-ddcutil.conf` отключает лишний опрос I2C DDC при старте (убирает гонку с пропаданием ползунка яркости); `rog7-screen-power.service` ограничивает максимальные частоты CPU при выключенном экране и мгновенно возвращает их при нажатии Power; `10-rog7-perf.conf` настраивает `schedutil` rate-limit (`10`/`5` мс); `99-rog7-performance.conf` увеличивает интервал сброса кеша (`15` сек, `laptop_mode=5`), чтобы UFS 4.0 дольше спал. Переключение экрана на `90 Гц` (с фиксом DSI bitclk `~865 МГц` в `AMS678`) снижает полосу DDR при работе экрана на ~38% и чисто просыпается без артефактов.
- **Память, UFS 4.0 и отзывчивость GPU:** `99-rog7-performance.conf` (`page-cluster=0`, `watermark_boost_factor=0`, `swappiness=100` под `lz4` zram), `10-rog7-perf.conf` (THP `madvise`, MGLRU `min_ttl_ms=1000`, опрос Adreno 740 раз в 10 мс и UFS раз в 20 мс), `60-rog7-ufs-perf.rules` (планировщик `none`, `read_ahead_kb=128`, `rq_affinity=2`), `MESA_SHADER_CACHE_MAX_SIZE=2G` и `systemd-oomd` убирают фризы на 8 ГБ ОЗУ.
- **Монтирование модема:** `ro-modem-pr.service` монтирует `modem_a` строго read-only для `tqftpserv`, чтобы не писать в стоковые разделы.

## Структура

```
boot/
  build-arch-boot.sh        сборка shim + DTB + ядро + initramfs в boot_a (header v4)
  shim/                     bare-metal ARM64 загрузчик (start.S, dtb_patch.c, linker.ld)
configs/
  audio/                    ALSA UCM2 (CS35L45), правило WirePlumber HiFi, топология AudioReach
  networkmanager/           настройка Wi-Fi (без рандомизации MAC при скане)
  plasma/                   kwinrc, powerdevilrc (гашение экрана без цикла автосна), kscreenlockerrc, networkmanagement.notifyrc
  ssh/                      запрет пароля в sshd (10-rog7-security.conf)
  sysctl/                   тюнинг VM / zram (99-rog7-performance.conf)
  systemd/                  deep sleep, лимит journald 100M, DNS/LLMNR, qbootctl-mark-successful, drop-in ModemManager, фоновые юниты Calls/Chatty, офлайн-зарядка, screen-off power сервис, PowerDevil no-ddcutil, MGLRU/GPU/ASPM tmpfiles, drop-in для hexagonrpcd/датчиков, ro-modem-pr
  udev/                     тюнинг UFS 4.0 I/O, права на камеры, матрица осей датчиков, симлинки EFS для rmtfs
scripts/
  build-all.sh              сборка rootfs Arch ARM + Plasma Mobile без root (userns)
  chroot-setup.sh           настройка внутри chroot (переменные ROG7_USER / ROG7_PASS / ROG7_TZ)
  usb-rndis-gadget.sh       configfs USB RNDIS гаджет (172.16.42.1/24)
  stream-userdata-usb.sh    заливка rootfs по USB (обход сломанного sparse в ABL ASUS)
  10-rog7-wifi-reconnect.sh хук systemd-sleep для быстрого реконнекта Wi-Fi после сна
  rog7-charger-mode.py      офлайн-зарядка (гасит экран, короткий Power — статус %, удержание — запуск ОС, снятие кабеля — выключение)
  rog7-screen-power.py      ограничение частот CPU при выключенном экране и мгновенный возврат по кнопке Power
  rog7-wait-fastrpc.sh      ожидание /dev/fastrpc-adsp
  rog7-wait-ssc.sh          ожидание QRTR-сервиса 400
```

Исходники ядра (`7.3.6`), драйверы и `sm8550-asus-ai2205.dts` вынесены в [linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205).

## Фирмвари

Проприетарных блобов в репозитории нет. Вытащи их read-only со своих разделов `vendor_a` и `modem_a` в `/usr/lib/firmware/qcom/sm8550/asus/ai2205/`:

- GPU: `a740_zap.mbn`, `a740_sqe.fw`
- ADSP и датчики: `adsp.mdt`, `adsp_dtb.mdt`, `adsp.b*`, `battmgr.jsn` + реестры датчиков в `/usr/share/qcom/sm8550/asus/ai2205`
- Модем и IPA: `modem.mdt`, `modem_dtb.mdt`, `modem.b*`, `ipa_fws.mdt`, `ipa_fws.b*`
- Динамики: блобы Cirrus Logic `cs35l45*`
- Wi-Fi / BT: пакет `linux-firmware-atheros` + board-файлы WCN7850

## Сборка и прошивка

На ПК нужны `dtc`, `clang`, `lld`, `llvm-objcopy`, `mkbootimg`, `avbtool`, `python3`.

```bash
git clone https://github.com/KoffikUwU/rog-phone-7-mainline-linux.git
git clone https://github.com/KoffikUwU/linux-asus-ai2205.git
cd rog-phone-7-mainline-linux

# Сборка boot_a (укажи пути к vmlinuz, initramfs и UUID своего ext4-раздела userdata)
./boot/build-arch-boot.sh /path/to/vmlinuz /path/to/initramfs-rog7.img "<ROOT_UUID>"
```

Сначала тест в RAM (Fastboot: `Power + Vol-`):

```bash
fastboot boot rog7-boot-a-shim.img
```

Постоянная прошивка после проверки в RAM (если rootfs уже на `userdata`, а на `vbmeta_a` отключён AVB):

```bash
fastboot getvar current-slot
# должно вывести строго: current-slot: a

# один раз, если на vbmeta_a ещё не сняты verity/verification:
# fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta-disabled.img

fastboot flash boot_a rog7-boot-a-shim.img
fastboot reboot
```

Доступ по USB SSH (нижний порт USB-C, работает на горячую):

```bash
sudo ip addr replace 172.16.42.2/24 dev <usb-iface>
sudo ip link set <usb-iface> up
ssh alarm@172.16.42.1
```

## Лицензия

GPL-2.0-only, см. [LICENSE](LICENSE). Всё на свой страх и риск.
