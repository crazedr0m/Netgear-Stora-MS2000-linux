#!/bin/bash
# Скрипт сборки ядра Linux для Netgear Stora MS2000
# ARMv5TE - 2.6.22.18

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
ARTIFACTS_DIR="$PROJECT_DIR/artifacts"

# Настройки
KERNEL_VERSION="2.6.22.18"
TARGET_ARCH="arm"
CROSS_COMPILE="arm-linux-gnueabi-"

echo "=== Скрипт сборки ядра Linux ==="
echo "Проект: $PROJECT_DIR"
echo "Версия ядра: $KERNEL_VERSION"
echo "Архитектура: $TARGET_ARCH"
echo ""

# Проверка Docker
if ! command -v docker &> /dev/null; then
    echo "Ошибка: Docker не найден"
    exit 1
fi

# Создание каталогов
mkdir -p "$BUILD_DIR" "$ARTIFACTS_DIR"
mkdir -p "$PROJECT_DIR/tftpboot"
mkdir -p "$PROJECT_DIR/artifacts/nfsroot"
mkdir -p "$PROJECT_DIR/artifacts/nfsboot"

# Сборка Docker образа для сборки
echo "=== Создание Docker образа для сборки ==="
docker build -f "$PROJECT_DIR/docker/Dockerfile.build" -t kernel-build:latest "$PROJECT_DIR/docker/"

# Запуск контейнера сборки
echo ""
echo "=== Запуск контейнера сборки ==="
echo ""

# Проверка наличия исходников Linux
if [ ! -d "$BUILD_DIR/linux-$KERNEL_VERSION" ]; then
    echo "Исходники Linux не найдены в $BUILD_DIR/linux-$KERNEL_VERSION"
    echo ""
    echo "Доступные варианты:"
    echo "1. Скачать исходники:"
    echo "   cd $BUILD_DIR"
    echo "   wget https://kernel.org/pub/kernel/source/v2.6.22/linux-2.6.22.tar.xz"
    echo "   tar -xf linux-2.6.22.tar.xz"
    echo "   mv linux-2.6.22 linux-$KERNEL_VERSION"
    echo ""
    echo "2. Клонировать из git:"
    echo "   cd $BUILD_DIR"
    echo "   git clone <ваш-репозиторий>"
    echo ""
    echo "3. Указать путь к локальным исходникам:"
    echo "   export KERNEL_SRC=/путь/к/исходникам"
    exit 1
fi

# Копирование конфигурации
echo "Копирование конфигурации ядра..."
mkdir -p "$BUILD_DIR/linux-$KERNEL_VERSION/.config"
CONFIG_FILE="$PROJECT_DIR/config/kernel.config"
if [ -f "$CONFIG_FILE" ]; then
    cp "$CONFIG_FILE" "$BUILD_DIR/linux-$KERNEL_VERSION/.config"
    echo "Конфигурация скопирована из $CONFIG_FILE"
else
    echo "Конфигурация не найдена, используем defconfig..."
    make defconfig ARCH=arm CROSS_COMPILE=$CROSS_COMPILE
fi

# Экспорт переменных окружения для пересборки x86 -> ARM
export ARCH=arm
export CROSS_COMPILE=$CROSS_COMPILE
export KERNEL_VERSION=$KERNEL_VERSION

# Компиляция ядра
echo ""
echo "=== Начало компиляции ядра ==="
cd "$BUILD_DIR/linux-$KERNEL_VERSION"

make -j$(nproc) ARCH=arm CROSS_COMPILE=$CROSS_COMPILE

# Проверка результатов
echo ""
echo "=== Проверка результатов компиляции ==="
if [ -f "arch/arm/boot/zImage" ]; then
    echo "✓ Ядро скомпилировано"
    cp arch/arm/boot/zImage "$ARTIFACTS_DIR/zImage"
    echo "  zImage: $ARTIFACTS_DIR/zImage"
else
    echo "✗ Ошибка: Ядро не скомпилировано"
    echo "Проверьте логи компиляции..."
    exit 1
fi

# Сжатие конфигурации
echo ""
echo "Сжатие конфигурации ядра..."
make savedefconfig ARCH=arm CROSS_COMPILE=$CROSS_COMPILE > "$ARTIFACTS_DIR/config"
gzip -f "$ARTIFACTS_DIR/config"
mv "$ARTIFACTS_DIR/config.gz" "$ARTIFACTS_DIR/config.gz"
echo "  config.gz: $ARTIFACTS_DIR/config.gz"

# Копирование модулей (если нужны)
if [ -d "modules" ]; then
    echo ""
    echo "Копирование модулей..."
    cp -r modules "$ARTIFACTS_DIR/modules"
    echo "  modules: $ARTIFACTS_DIR/modules"
fi

# Создание U-Boot (если есть исходники)
echo ""
echo "=== Проверка U-Boot ==="
if [ -d "$BUILD_DIR/u-boot" ]; then
    echo "Указано исходное U-Boot"
    cd "$BUILD_DIR/u-boot"
    make CROSS_COMPILE=$CROSS_COMPILE mv88f6281_a0_le_v2_defconfig
    make CROSS_COMPILE=$CROSS_COMPILE -j$(nproc)
    if [ -f "u-boot.bin" ]; then
        cp u-boot.bin "$ARTIFACTS_DIR/u-boot.bin"
        echo "  u-boot.bin: $ARTIFACTS_DIR/u-boot.bin"
    fi
else
    echo "U-Boot исходники не найдены"
    echo "Загрузите готовый u-boot.bin в $ARTIFACTS_DIR/"
fi

# Создание initramfs (опционально)
echo ""
echo "=== Создание initramfs (опционально) ==="
if command -v dracut &> /dev/null; then
    dracut -f -H -N "$ARTIFACTS_DIR/initrd.img"
    echo "  initrd.img: $ARTIFACTS_DIR/initrd.img"
fi

# Подготовка TFTP
echo ""
echo "=== Подготовка TFTP ==="
cp "$ARTIFACTS_DIR/zImage" "$PROJECT_DIR/tftpboot/"
echo "zImage скопирован в TFTP корень"

# Создание uEnv.txt для U-Boot
cat > "$PROJECT_DIR/tftpboot/uEnv.txt" << 'EOF'
BOOT=zImage
MACHINE=stora-ms2000
EOF

echo "uEnv.txt создан"

# Список артефактов
echo ""
echo "=== Готовые артефакты ==="
echo "zImage:        $ARTIFACTS_DIR/zImage"
echo "config.gz:     $ARTIFACTS_DIR/config.gz"
echo "u-boot.bin:    $ARTIFACTS_DIR/u-boot.bin (если есть)"
echo "initrd.img:    $ARTIFACTS_DIR/initrd.img (если есть)"
echo ""
echo "TFTP корень:   $PROJECT_DIR/tftpboot"

echo ""
echo "=== Сборка завершена успешно ==="
