# Netgear Stora MS2000 - Кастомная прошивка

Проект по созданию кастомной прошивки для Netgear Stora MS2000/2110 (Marvell 88F6281A Kirkwood).

## Аппаратная платформа

- **CPU:** Marvell Feroceon (ARM926EJ-S, ARMv5TE) — 1000MHz
- **RAM:** 128MB DDR2
- **Flash NAND:** 256MB Samsung
- **Storage:** 2 × SATA (Seagate 2TB)
- **Ethernet:** 2 × Intel PRO/1000 (1Gbps) — Marvell 88E1318
- **Serial:** `/dev/ttyUSB0` @ 115200 baud
- **RTC:** PCF8563
- **Sensors:** LM75 (температура), TC654 (вентилятор)

## Структура проекта

```
Netgear-Stora-MS2000-linux/
├── docker/
│   └── Dockerfile.build          # Сборка ядра (единый Dockerfile)
├── docker-compose.yml            # Конфигурация Docker Compose
├── scripts/
│   ├── build-kernel.sh           # Сборка ядра
│   ├── build-with-compose.sh     # Сборка через Docker Compose
│   ├── build-kernel-container.sh # Скрипт внутри контейнера
│   ├── start-servers-compose.sh  # Запуск TFTP/NFS через Compose
│   ├── load-kernel.sh            # Подготовка TFTP
│   └── start-servers.sh          # Запуск серверов
├── dts/
│   └── kirkwood-stora.dts       # Device Tree Source (из OpenWrt)
├── config/
│   ├── kernel.config             # Конфигурация ядра
│   └── nfs.exports               # Настройки NFS
├── build/                        # Исходники Linux (.gitignore)
├── artifacts/                    # Готовые образы
│   ├── nfsroot/                  # Корневая система NFS
│   └── nfsboot/                  # Boot файлы NFS
├── tftpboot/                     # TFTP корень
├── tests/                        # Тесты
├── doc/
│   └── kernel-recommendation.md  # Рекомендации по версии ядра
└── README.md
```

## Быстрый старт

### 1. Сборка Docker образа

```bash
docker compose build build-container
```

### 2. Сборка ядра

```bash
# Сборка через Docker Compose
./scripts/build-with-compose.sh

# Или напрямую через Docker
docker compose up --build --force-recreate build-container
```

### 3. Запуск TFTP/NFS серверов

```bash
./scripts/start-servers-compose.sh
```

### 4. Загрузка по TFTP

```bash
./scripts/load-kernel.sh
```

## Версия ядра

**Текущая:** Linux 4.12.14 (минимальная версия с поддержкой Marvell 88F6281)

Рекомендуется перейти на более новую LTS версию (см. `doc/kernel-recommendation.md`).

**Поддержка Device Tree:** kernel 4.12+ использует Device Tree (вместо статичного hardware.c).

## Device Tree (OpenWrt)

DTS файл `kirkwood-stora.dts` взят из OpenWrt (ветка master):

```
target/linux/kirkwood/files/arch/arm/boot/dts/marvell/kirkwood-stora.dts
```

**Описание:**
- **CPU:** Marvell 88F6281 (ARMv5TE)
- **RAM:** 128 MB
- **SATA:** 2 порта
- **NAND разделы:** u-boot (0x0e0000), u-boot-env (0x020000), ubi (0xff00000)
- **LED:** power (blue), disk1/disk2 (green+red)
- **Кнопки:** Power (GPIO mpp36), Reset (GPIO mpp38)
- **Power-off:** GPIO mpp40
- **I2C:** LM75, TC654, PCF8563

## Сборка ядра вручную

```bash
# Запуск контейнера с volume на исходники
docker run -it --rm \
  -v $(pwd)/build:/build:rw \
  -v $(pwd)/config:/config:ro \
  -v $(pwd)/artifacts:/artifacts:rw \
  -v $(pwd)/dts:/dts:ro \
  kernel-build:latest bash

# Внутри контейнера:
cd /build/linux-4.12.18

# Скопировать DTS в дерево исходников (если не сделан)
cp /dts/kirkwood-stora.dts arch/arm/boot/dts/

# Настроить конфигурацию
make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- mvebu_v5_defconfig

# Запустить menuconfig для тонкой настройки
make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- menuconfig

# Собрать ядро
make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- -j$(nproc)

# Собрать только DTB (Device Tree)
make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- kirkwood-stora.dtb

# Результат: arch/arm/boot/zImage и arch/arm/boot/dts/kirkwood-stora.dtb
```

## U-Boot загрузка

На устройстве U-Boot ожидает DTB по пути `/boot/dts/kirkwood-netgear_stora_ms2000.dtb`.
DTS из OpenWrt компилируется в `kirkwood-stora.dtb`. Необходимо либо настроить U-Boot,
либо переименовать/скопировать файл.

## Проблемы и решения

### Ошибка: bootfail_script

Файл содержит синтаксическую ошибку. Можно удалить или исправить:
```bash
rm /sbin/bootfail_script
```

### NFS root не работает

Проверьте:
1. NFS сервер запущен (порты 2049, 111, 20048)
2. Настройки /etc/exports
3. Firewall

### Device Tree не загружается

U-Boot версии 2017+ требует DTB файл. Убедитесь, что:
- `kirkwood-stora.dtb` (или переименованный) доступен по TFTP
- U-Boot настроен на загрузку DTB

## Полезные команды

```bash
# Мониторинг последовательного порта
cat /dev/ttyUSB0

# Отправка команды
echo "ls" | cat - /dev/ttyUSB0

# Мониторинг загрузки ядра
tail -f /dev/ttyUSB0 | grep -E 'Starting kernel|Kernel version'
```

## Ссылки

- [OpenWrt — Netgear Stora MS2000/2110](https://openwrt.org/toh/globalscale/88f6281)
- [OpenWrt исходники (kirkwood target)](https://git.openwrt.org/openwrt/openwrt/tree/?path=target/linux/kirkwood)
- [Linux 4.12 Kernel](https://kernel.org/pub/linux/kernel/v4.x/)
- [Marvell Kirkwood в mainline](https://github.com/openwrt/openwrt/issues/26637)

## Лицензия

MIT License