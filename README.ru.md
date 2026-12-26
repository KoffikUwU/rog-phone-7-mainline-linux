<div align="center">

# 📱 Mainline Linux на ASUS ROG Phone 7 (`AI2205`)

### Arch Linux ARM (`aarch64`) + KDE Plasma Mobile 6 на Snapdragon 8 Gen 2 (`SM8550`)

[![SoC](https://img.shields.io/badge/SoC-Qualcomm%20SM8550%20(8%20Gen%202)-3253DC?style=for-the-badge&logo=qualcomm&logoColor=white)](https://www.qualcomm.com/)
[![Kernel](https://img.shields.io/badge/Linux%20Kernel-7.3.6%20Mainline-FCC624?style=for-the-badge&logo=linux&logoColor=black)](https://kernel.org/)
[![Distro](https://img.shields.io/badge/OS-Arch%20Linux%20ARM-1793D1?style=for-the-badge&logo=archlinux&logoColor=white)](https://archlinuxarm.org/)
[![DE](https://img.shields.io/badge/UI-KDE%20Plasma%20Mobile%206-1D99F3?style=for-the-badge&logo=kde&logoColor=white)](https://plasma-mobile.org/)
[![Release](https://img.shields.io/github/v/release/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=10B981)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest)
[![License](https://img.shields.io/badge/License-GPL--2.0-green?style=for-the-badge)](LICENSE)
[![Stars](https://img.shields.io/github/stars/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=F59E0B)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/stargazers)
[![Last Commit](https://img.shields.io/github/last-commit/KoffikUwU/rog-phone-7-mainline-linux?style=for-the-badge&color=8B5CF6)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/commits/main)

**[ENG](README.md)** | **RU**

---

*Полноценный порт mainline Linux на **ASUS ROG Phone 7 (`AI2205`)**: собственный bare-metal ARM64-шим для загрузчика, нативный DRM-драйвер 144 Гц AMOLED, аппаратное ускорение Adreno 740, стереодинамики, Wi-Fi 7, Bluetooth, 4G LTE модем, датчики, камеры и рабочий глубокий сон.*

</div>

---

> [!CAUTION]
> ### ⚠️ ЖЕЛЕЗОБЕТОННЫЕ ПРАВИЛА БЕЗОПАСНОСТИ — ПРОЧТИ ПЕРЕД ПРОШИВКОЙ
> Неаккуратная прошивка Qualcomm SM8550 легко отправляет смартфон в **Qualcomm EDL (9008)**. Соблюдай эти правила **беспрекословно**:
> 1. **СНАЧАЛА сделай полный read-only бэкап разделов EFS и калибровок** (`modemst1`, `modemst2`, `fsg`, `fsc`, `persist`, `asuskey*`) и храни его строго локально — **никогда не перезаписывай и не теряй их**.
> 2. **НИКОГДА не выполняй `fastboot set_active b`** и **НИКОГДА не трогай `xbl`, `abl`, `tz`, `hyp`, `aop`, `devcfg`, `vendor_boot`, `init_boot` и `dtbo`**.
> 3. **ВСЕГДА сначала проверяй новые образы в оперативной памяти** командой `fastboot boot rog7-boot-a-shim.img`.
> 4. Перед постоянной прошивкой убедись, что `fastboot getvar current-slot` возвращает **`a`**, и шей **ТОЛЬКО `boot_a`** (и `userdata` при первичной установке системы).

---

## 🔗 Связанные репозитории проекта

| Репозиторий | Назначение |
| :--- | :--- |
| **[`KoffikUwU/rog-phone-7-mainline-linux`](https://github.com/KoffikUwU/rog-phone-7-mainline-linux)** *(текущий)* | Дистрибутив Arch Linux ARM + KDE Plasma Mobile 6, bare-metal ARM64-шим загрузчика, конфиги и образ `boot_a` |
| **[`KoffikUwU/linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205)** | Отдельный репозиторий исходников mainline-ядра Linux `7.3.6`, драйверы (`AMS678`, `IPA v5.5`, `ASoC`), `sm8550-asus-ai2205.dts` и релизы ядра |
| **[`KoffikUwU/rog-phone-7-bootloader-unlock`](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock)** | Офлайн-гайд по разблокировке загрузчика и скрипт расчёта хеша `fastboot oem auth-hash_2` |

---

## 📋 Характеристики устройства

| Компонент | Описание |
| :--- | :--- |
| **Модель / Кодовое имя** | ASUS ROG Phone 7 (`AI2205`, ревизия `ER`) |
| **Процессор (SoC)** | Qualcomm Snapdragon 8 Gen 2 (`SM8550` / `kalama`, 1+4+3 Kryo) |
| **Видеоядро (GPU)** | Qualcomm Adreno 740 (`Freedreno` / `Turnip` Vulkan + OpenGL) |
| **Дисплей** | 6.78" Samsung `AMS678` AMOLED, `1080×2448`, до 144 Гц (`MSM DRM` + DSC) |
| **Тачскрин** | FocalTech `FT5x06` (`edt-ft5x06` по I2C) |
| **Память** | 256 ГБ UFS 4.0 (сектор 4K, корень Arch Linux на `userdata` `/dev/sda25`) |
| **Связь** | Qualcomm `WCN7850` (Wi-Fi 7 через `ath12k` PCIe + Bluetooth UART) и модем 4G/5G (`IPA v5.5`) |
| **Аудио** | Два усилителя Cirrus Logic `CS35L45` (`SENARY_MI2S_RX` + AudioReach) + кодек `WCD9385` |
| **Камеры** | Ширик `OV13B10`, макро `OV8856` (`qcom-camss` + `libcamera`), вспышка/фонарик |

---

## 🧩 Статус поддержки железа

| Подсистема | Статус | Реализация и заметки |
| :--- | :---: | :--- |
| **Автономная загрузка** | ✅ Работает | Старт с `boot_a` без ПК через bare-metal **ARM64 DTB+initramfs shim** (header v4) |
| **Дисплей (AMOLED)** | ✅ Работает | Нативный драйвер `panel-samsung-ams678` (`1080×2448` @ **144 / 120 / 90 / 60 Гц**, регулировка яркости) |
| **GPU (Adreno 740)** | ✅ Работает | Полное аппаратное ускорение (`msm` + `Mesa Freedreno` / `Turnip`, плавный Plasma Mobile 6) |
| **Тачскрин** | ✅ Работает | Мультитач `edt-ft5x06`, плавная работа в Wayland и экранной клавиатуре |
| **Кнопки корпуса** | ✅ Работает | Питание (`pmk8350-pwrkey`) и громкость (`gpio-keys`), пробуждение из сна |
| **Накопитель UFS 4.0** | ✅ Работает | Полноскоростной доступ к `userdata` (`/dev/sda25`), авторасширение ext4 + `zram` swap |
| **Wi-Fi (WCN7850)** | ✅ Работает | `ath12k` на PCIe Gen2 x2 с `pcie_aspm.policy=powersave` и энергосбережением |
| **Bluetooth** | ✅ Работает | `hci0` через UART (`BlueZ`, подключение наушников и гарнитур) |
| **Мобильная сеть 4G LTE** | ✅ Работает | `ModemManager` + `IPA v5.5` (`rmnet_ipa0` / `qmapmux0.0`) + `qrtr` / `pd-mapper` / `rmtfs` / `tqftpserv` |
| **Стереодинамики** | ✅ Работает | Два `CS35L45` по `SENARY_MI2S_RX` + топология AudioReach + ALSA UCM2 + PipeWire |
| **Батарея и зарядка** | ✅ Работает | `qcom-battmgr` (процент заряда, статус зарядки, ток/напряжение/температура) |
| **Датчики и автоповорот** | ✅ Работает | `hexagonrpcd` (`rootpd` + `sensorspd`) + `iio-sensor-proxy` (починена гонка при старте, откалиброваны оси) |
| **Фонарик** | ✅ Работает | Аппаратный светодиод (`white:flash`), включается прямо из шторки Plasma |
| **Глубокий сон и автономность** | ✅ Работает | `mem` (`deep`) suspend проверен через `rtcwake`; DDR динамически сбрасывает частоту до **547 МГц** |
| **USB RNDIS / SSH** | ✅ Работает | Встроенный USB-гаджет `172.16.42.1/24` для надёжного доступа по SSH |
| **Камеры (`OV13B10`/`OV8856`)** | ⚠️ Частично | Захват через `qcom-camss` + `libcamera` работает, требуется тюнинг ISP/баланса белого |
| **Встроенный микрофон и 3.5 мм** | ❌ Не работает | `WCD9385` не откликается на SoundWire `swr1`/`swr2` (обход: Bluetooth-гарнитура или USB-C микрофон) |
| **Вибромотор (Haptics)** | ❌ Не работает | Внешний контроллер `awinic,haptic_hv` на I2C `0x5a` (пока без mainline-драйвера) |

---

## 🔬 Технические особенности порта

### 1. Bare-Metal ARM64-шим для загрузчика ([`boot/shim/`](boot/shim/))
Загрузчик ASUS (`ABL`) требует формат Android Boot Image **Header v4** и игнорирует стандартно приклеенный DTB или ramdisk внутри `boot_a`.  
Чтобы грузиться автономно **без прошивки `vendor_boot_a` и `init_boot_a`**, в `boot_a` упакован собственный компактный ARM64-шим (`start.S` + `dtb_patch.c`):
- Объединяет mainline-DTB `sm8550-asus-ai2205.dtb`, ядро Linux `7.3.6` (`Image`) и Arch `initramfs` (`zstd`) в единый образ 72 МиБ.
- На раннем старте (до включения MMU) переносит реальную карту RAM из FDT загрузчика в наш mainline-DTB, прописывает `linux,initrd-start` / `linux,initrd-end` и передаёт управление mainline-ядру.

### 2. Нативный драйвер OLED-панели Samsung `AMS678` ([`linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205))
Снятые со стокового DT команды инициализации MIPI-DSI и параметры DSC 1.1 перенесены в полноценный DRM-драйвер (`panel-samsung-ams678.c`) с поддержкой **60 / 90 / 120 / 144 Гц** и плавной аппаратной регулировкой яркости. *(Режим 165 Гц убран намеренно из-за нестабильного выхода панели из гашения экрана на 165 Гц.)*

### 3. Глубокий сон и энергосбережение
- Отключение неиспользуемого узла `crypto@1dfa000` (`qce`) в [`sm8550-asus-ai2205.dts`](https://github.com/KoffikUwU/linux-asus-ai2205/blob/main/arch/arm64/boot/dts/qcom/sm8550-asus-ai2205.dts) разблокировало `sync_state()` на шине `qnoc-sm8550` — DDR перестала залипать на `2736 МГц` и динамически снижается до **`547 МГц`** в простое.
- `pcie_aspm.policy=powersave` снижает потребление PCIe/Wi-Fi `WCN7850` без потери стабильности после сна.
- В drop-in конфигах `hexagonrpcd` убрана гонка `ConditionPathExists=/dev/fastrpc-adsp`, благодаря чему автоповорот стабильно стартует при каждой загрузке.
- Настроены смартфонные профили сна в KDE Plasma (`powerdevilrc`, `kscreenlockerrc`) и `MemorySleepMode=deep`; живой цикл `rtcwake -m mem -s 6` подтверждает чистое пробуждение всех подсистем.

### 4. Модем 4G LTE и AudioReach
- Включены патчи IPA v5.5 (`0002`, `0005`, `0006`) под SM8550 (размер SMEM `0x9000` и буферы модема).
- Сервис `ro-modem-pr.service` монтирует `modem_a` строго **в режиме только чтения (read-only)** для `tqftpserv`, не затрагивая стоковые разделы.
- Стереодинамики `CS35L45` работают через AudioReach (`ASUS-AI2205-tplg.bin`) + ALSA UCM2 + PipeWire.

---

## 📁 Структура репозитория

```text
rog-phone-7-mainline-linux/
├── boot/
│   ├── build-arch-boot.sh            # Сборка DTB + ARM64 shim + boot_a (header v4)
│   └── shim/                         # Bare-metal ARM64 загрузчик (start.S, dtb_patch.c, linker.ld)
├── configs/
│   ├── audio/                        # ALSA UCM2, профиль WirePlumber и открытая топология AudioReach
│   ├── plasma/                       # Конфиги KWin, PowerDevil (сон 5 мин) и KScreenLocker
│   ├── systemd/                      # Deep sleep, DNSSEC=no, фикс гонки hexagonrpcd/датчиков, RO-монтирование modem_a
│   └── udev/                         # Права на камеры, матрица осей датчиков и симлинки EFS для rmtfs
├── scripts/
│   ├── build-all.sh                  # Сборка rootfs Arch Linux ARM + Plasma Mobile без root (userns)
│   ├── chroot-setup.sh               # Настройка системы внутри chroot (ROG7_USER/PASS/TZ/SSH)
│   ├── usb-rndis-gadget.sh           # USB RNDIS SSH-гаджет (172.16.42.1/24)
│   ├── stream-userdata-usb.sh        # Быстрая заливка образа по USB (обход бага sparse в ABL ASUS)
│   ├── 10-rog7-wifi-reconnect.sh     # Быстрое переподключение Wi-Fi сразу после выхода из сна
│   ├── rog7-wait-fastrpc.sh          # Ожидание /dev/fastrpc-adsp перед запуском hexagonrpcd
│   └── rog7-wait-ssc.sh              # Ожидание QRTR-сервиса 400 перед запуском iio-sensor-proxy
├── README.md                         # Документация на английском
├── README.ru.md                      # Документация на русском
└── LICENSE                           # GPL-2.0-only
```

> Исходники ядра (`7.3.6`), драйверы, `sm8550-asus-ai2205.dts` и релизы ядра находятся в отдельном репозитории **[`KoffikUwU/linux-asus-ai2205`](https://github.com/KoffikUwU/linux-asus-ai2205)**.

---

## 🚀 Быстрый старт (сборка и прошивка)

> [!TIP]
> - **Нужно сначала разблокировать загрузчик?** Смотри **[KoffikUwU/rog-phone-7-bootloader-unlock](https://github.com/KoffikUwU/rog-phone-7-bootloader-unlock)**.
> - **Нужны исходники ядра Linux `7.3.6`, DTB или модули?** Смотри **[KoffikUwU/linux-asus-ai2205](https://github.com/KoffikUwU/linux-asus-ai2205)**.
> - **Нужен готовый `boot_a` образ и initramfs?** Скачай `rog7-boot-a-shim.img`, `vbmeta-disabled.img` и `initramfs-rog7.img` на странице **[Releases (`v1.0.0`)](https://github.com/KoffikUwU/rog-phone-7-mainline-linux/releases/latest)**.

```bash
git clone https://github.com/KoffikUwU/rog-phone-7-mainline-linux.git
cd rog-phone-7-mainline-linux
```

### 1. Проприетарные фирмвари (не включены в репозиторий)
Бинарные прошивки Qualcomm/ASUS **не распространяются** в репозитории. Извлеки их строго **read-only** со своих разделов `vendor_a` и `modem_a` в `/usr/lib/firmware/qcom/sm8550/asus/ai2205/`:
- **GPU:** `a740_zap.mbn`, `a740_sqe.fw`
- **ADSP и датчики:** `adsp.mdt`, `adsp_dtb.mdt`, `adsp.b*`, `battmgr.jsn` + реестр датчиков в `/usr/share/qcom/sm8550/asus/ai2205`
- **Модем и IPA:** `modem.mdt`, `modem_dtb.mdt`, `modem.b*`, `ipa_fws.mdt`, `ipa_fws.b*`
- **Динамики:** блобы Cirrus Logic `cs35l45*`
- **Wi-Fi / BT:** пакет `linux-firmware-atheros` + board-файлы `WCN7850`

### 2. Сборка загрузочного образа (`boot_a` с шимом)
Понадобятся `dtc`, `clang`, `lld`, `llvm-objcopy`, `mkbootimg`, `avbtool` и `python3`:
```bash
./boot/build-arch-boot.sh /path/to/vmlinuz /path/to/initramfs-rog7.img "<UUID_РАЗДЕЛА_ROOT>"
```
На выходе получатся `rog7-boot-a-shim.img` и `vbmeta-disabled.img`.

### 3. Безопасный тест в RAM
Переведи телефон в Fastboot (`Power + Vol-`) и проверь образ **без прошивки**:
```bash
fastboot boot rog7-boot-a-shim.img
```

### 4. Постоянная прошивка (только `boot_a`)
Когда образ проверен в RAM, а Arch Linux уже развёрнут на `userdata`:
```bash
fastboot getvar current-slot
# Должно вывести строго: current-slot: a

# Только один раз, если проверки AVB/verity на vbmeta_a ещё не отключены:
# fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta-disabled.img

fastboot flash boot_a rog7-boot-a-shim.img
fastboot reboot
```

### 5. Доступ по USB SSH
При подключении к ПК телефон поднимает сетевой RNDIS-интерфейс на `172.16.42.1/24`:
```bash
# На ПК (подставь имя USB-интерфейса вместо <usb-iface>):
sudo ip addr replace 172.16.42.2/24 dev <usb-iface>
sudo ip link set <usb-iface> up
ssh alarm@172.16.42.1
```

---

## 🛠️ Известные нюансы и планы

- **Кодек `WCD9385` (встроенный микрофон и 3.5 мм):** питания (`S6G = 1.856 В`, `L15B = 1.8 В`, `BOB1 = 3.32 В`), сброс `gpio108` и точный такт `9.600 МГц` на обеих шинах SoundWire подтверждены инструментально, но чип остаётся `UNATTACHED`. В качестве полноценной замены работают Bluetooth-гарнитуры (HFP/HSP) и USB-C микрофоны/адаптеры.
- **Тюнинг камер (`libcamera`):** сенсоры `OV13B10` и `OV8856` выдают изображение, но нуждаются в точной калибровке ISP и баланса белого.
- **Вибромотор:** требуется mainline-драйвер для `awinic,haptic_hv` (`I2C 0x5a`).
- **Апстрим:** причесать `sm8550-asus-ai2205.dts` и `panel-samsung-ams678.c` для отправки в апстрим Linux и `pmaports`.

---

## 🙏 Благодарности и дисклеймер

- Проект опирается на работу сообществ **Linux (`linux-msm` / Qualcomm SM8550)**, **postmarketOS**, **Arch Linux ARM**, **KDE Plasma Mobile**, **Freedreno/Mesa** и **hexagonrpc**.
- **Дисклеймер:** материалы предоставляются «как есть», без каких-либо гарантий. Всю ответственность за модификацию своего устройства пользователь несёт самостоятельно.
