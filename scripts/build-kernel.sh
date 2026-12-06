#!/bin/bash
# Скрипт сборки ядра Linux для Netgear Stora MS2000
# Linux 4.12.x, ARMv5TE, Marvell 88F6281

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="$PROJECT_DIR/build"
ARTIFACTS_DIR="$PROJECT_DIR/artifacts"

# Настройки
KERNEL_DIR="linux-4.12.18"
TARGET_ARCH="arm"
CROSS_COMPILE="arm-linux-gnueabi-"

echo "=== Скрипт сборки ядра Linux ==="
echo "Проект: $PROJECT_DIR"
echo "Версия ядра: $KERNEL_DIR"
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

# Проверка наличия исходников Linux
if [ ! -d "$BUILD_DIR/$KERNEL_DIR" ]; then
    echo "Исходники Linux не найдены в $BUILD_DIR/$KERNEL_DIR"
    echo ""
    echo "Скачайте исходники:"
    echo "  cd $BUILD_DIR"
    echo "  wget https://kernel.org/pub/linux/kernel/v4.x/linux-4.12.14.tar.xz"
    echo "  tar -xf linux-4.12.14.tar.xz"
    echo "  mv linux-4.12.14 $KERNEL_DIR"
    exit 1
fi

# Копирование конфигурации
echo "Копирование конфигурации ядра..."
cp "$PROJECT_DIR/config/kernel.config" "$BUILD_DIR/$KERNEL_DIR/.config"

# Копирование DTS
echo "Копирование Device Tree..."
cp "$PROJECT_DIR/dts/kirkwood-stora.dts" "$BUILD_DIR/$KERNEL_DIR/arch/arm/boot/dts/"
grep -q 'kirkwood-stora.dtb' "$BUILD_DIR/$KERNEL_DIR/arch/arm/boot/dts/Makefile" || \
    sed -i '/kirkwood-sheevaplug-esata.dtb/a \\tkirkwood-stora.dtb \\' \
    "$BUILD_DIR/$KERNEL_DIR/arch/arm/boot/dts/Makefile"

# Запуск Docker контейнера для сборки
echo ""
echo "=== Запуск сборки в Docker ==="
docker run --rm \
  -v "$BUILD_DIR/$KERNEL_DIR:/build/$KERNEL_DIR:rw" \
  -v "$ARTIFACTS_DIR:/artifacts:rw" \
  -e ARCH=arm \
  -e CROSS_COMPILE=arm-linux-gnueabi- \
  kernel-build:latest \
  bash -c "
    set -e
    cd /build/$KERNEL_DIR
    make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- olddefconfig
    make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- HOSTCFLAGS='-fcommon' -j\$(nproc)
    cp arch/arm/boot/zImage /artifacts/zImage
    cp arch/arm/boot/dts/kirkwood-stora.dtb /artifacts/ 2>/dev/null || true
    if [ -f /artifacts/kirkwood-stora.dtb ]; then
      cat /artifacts/zImage /artifacts/kirkwood-stora.dtb > /artifacts/zImage_dtb
    fi
  "

# Проверка результатов
echo ""
echo "=== Проверка результатов сборки ==="
if [ -f "$ARTIFACTS_DIR/zImage" ]; then
    echo "✅ Ядро скомпилировано"
    ls -lh "$ARTIFACTS_DIR/zImage"
    cp "$ARTIFACTS_DIR/zImage" "$PROJECT_DIR/tftpboot/"
else
    echo "❌ Ошибка: Ядро не скомпилировано"
    exit 1
fi

if [ -f "$ARTIFACTS_DIR/kirkwood-stora.dtb" ]; then
    echo "✅ DTB собран"
    ls -lh "$ARTIFACTS_DIR/kirkwood-stora.dtb"
    cp "$ARTIFACTS_DIR/kirkwood-stora.dtb" "$PROJECT_DIR/tftpboot/"
fi

# Список артефактов
echo ""
echo "=== Готовые артефакты ==="
echo "zImage:              $ARTIFACTS_DIR/zImage"
echo "kirkwood-stora.dtb:  $ARTIFACTS_DIR/kirkwood-stora.dtb"
echo ""
echo "TFTP корень:         $PROJECT_DIR/tftpboot"
echo ""
echo "=== Сборка завершена успешно ==="