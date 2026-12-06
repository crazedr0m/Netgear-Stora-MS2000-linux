# Netgear Stora MS2000 - Кастомная прошивка

Проект по созданию кастомной прошивки для Netgear Stora MS2000 (Marvell 88F6281A).

## Аппаратная платформа

- **CPU:** Marvell Feroceon (ARM926EJ-S, ARMv5TE) - 1000MHz
- **RAM:** 128MB DDR2
- **Flash NAND:** 256MB Samsung
- **Storage:** 2 х Seagate 2TB (SATA)
- **Ethernet:** 2 x Intel PRO/1000 (1Gbps)
- **Serial:** `/dev/ttyUSB0` @ 115200 baud

## Структура проекта

```
Netgear-Stora-MS2000-linux/
├── docker/
│   └── Dockerfile.build      # Сборка ядра (единый Dockerfile)
├── docker-compose.yml        # Конфигурация Docker Compose
├── scripts/
│   ├── build-kernel.sh       # Сборка ядра
│   ├── build-with-compose.sh # Сборка через Docker Compose
│   ├── start-servers-compose.sh # Запуск TFTP/NFS через Compose
│   └── load-kernel.sh        # Подготовка TFTP
├── config/
│   ├── kernel.config         # Конфигурация ядра
│   └── nfs.conf              # Настройки NFS
├── build/                    # Исходники Linux
├── artifacts/               # Готовые образы
│   ├── nfsroot/             # Корневая система NFS
│   └── nfsboot/             # Boot файлы NFS
├── tftpboot/                # TFTP корень
├── tests/                   # Тесты
└── README.md
```

## Установка и сборка

### 1. Подготовка Docker Compose

```bash
# Сборка всех образов
docker compose build

# Сборка только образа для сборки
docker compose build build-container
```

### 2. Сборка ядра

```bash
# Скопировать исходники Linux (или скачать)
cd build
wget https://kernel.org/pub/kernel/source/v2.6.22/linux-2.6.22.tar.xz
tar -xf linux-2.6.22.tar.xz
mv linux-2.6.22 linux-2.6.22

# Сборка ядра через Docker Compose
cd ..
./scripts/build-with-compose.sh

# Или сборка только контейнера сборки
docker compose up --build --force-recreate build-container
```

### 3. Запуск TFTP/NFS серверов

```bash
# Через скрипт (копирует артефакты)
./scripts/start-servers-compose.sh

# Или вручную через docker compose
docker compose up -d tftp-server nfs-server
```

### 4. Загрузка по TFTP

```bash
./scripts/load-kernel.sh

# Перезагрузка устройства
# Или через последовательный порт:
echo "reboot" | cat - /dev/ttyUSB0
```

## Тестирование

### Загрузка по TFTP

1. Загрузите U-Boot с NAND
2. Конфигурируйте U-Boot для загрузки по TFTP
3. Загрузите zImage из TFTP
4. Монтируйте корневую систему из NFS
5. Загрузите initramfs

### Монтирование NFS

```bash
# Настройте /etc/exports в Docker контейнере
# Или создайте отдельный Docker контейнер для NFS
```

## Конфигурация

### kernel.config

Основные опции для ARMv5TE:
- Console: ttyS0,115200
- Root: /dev/nfs (можно изменить)
- Network: enabled
- Filesystems: squashfs, ext2/3

### nfs.conf

```
/root *(rw,sync,no_root_squash,no_subtree_check)
/boot *(ro,sync,no_root_squash,no_subtree_check)
```

## Проблемы и решения

### Ошибка: root=/dev/nfs не работает

Решение:
1. Убедитесь, что NFS сервер запущен
2. Проверьте настройки /etc/exports
3. Проверьте firewall (пorts 2049, 111, 20048)

### Ошибка: bootfail_script

Файл содержит синтаксическую ошибку. Можно удалить или исправить:
```bash
# Проверка
cat /sbin/bootfail_script

# Удаление или исправление
rm /sbin/bootfail_script
# или
sed -i 's/syntax error//' /sbin/bootfail_script
```

## Полезные команды

### Чтение с последовательного порта

```bash
# Чтение
cat /dev/ttyUSB0

# Отправка команды
echo "ls" | cat - /dev/ttyUSB0

# Python скрипт
python3 -c "
import serial
ser = serial.Serial('/dev/ttyUSB0', 115200)
ser.write(b'команда\n')
print(ser.readline().decode())
"
```

### Мониторинг загрузки

```bash
# Следить за загрузкой ядра
tail -f /dev/ttyUSB0 | grep -E 'Starting kernel|Kernel version'
```

## Ссылки

- [Linux 2.6.22 Kernel](https://kernel.org/pub/kernel/source/v2.6.22/)
- [Marvell Orion SoC Documentation](https://github.com/marvell/linux-orion)
- [ARM cross-compilation](https://www.kernel.org/pub/linux/kernel/linux-2.6/README-ARM)

## Лицензия

MIT License
