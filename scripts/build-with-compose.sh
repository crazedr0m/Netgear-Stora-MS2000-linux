#!/bin/bash
# Скрипт сборки ядра через Docker Compose

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

KERNEL_DIR="linux-4.12.18"

echo "=== Сборка ядра Netgear Stora MS2000 ==="
echo "Ядро: $KERNEL_DIR"
echo ""

# Проверка Docker
if ! docker compose version &> /dev/null; then
    echo "Ошибка: Docker Compose не найден"
    exit 1
fi

# Подготовка
mkdir -p \
    "$PROJECT_DIR/build/$KERNEL_DIR" \
    "$PROJECT_DIR/artifacts" \
    "$PROJECT_DIR/tftpboot"

# Копирование конфигурации и DTS
cp "$PROJECT_DIR/config/kernel.config" "$PROJECT_DIR/build/$KERNEL_DIR/.config"
cp "$PROJECT_DIR/dts/kirkwood-stora.dts" "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/"
grep -q 'kirkwood-stora.dtb' "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/Makefile" || \
    sed -i '/kirkwood-sheevaplug-esata.dtb/a \\tkirkwood-stora.dtb \\' \
    "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/Makefile"

# Сборка
echo "=== Сборка Docker образа ==="
docker compose build build-container

echo ""
echo "=== Запуск сборки ==="
docker compose run --rm build-container

# Копирование результатов в TFTP
echo ""
echo "=== Копирование в TFTP ==="
if [ -f "$PROJECT_DIR/artifacts/zImage_dtb" ]; then
    cp "$PROJECT_DIR/artifacts/zImage_dtb" "$PROJECT_DIR/tftpboot/"
    echo "✅ zImage_dtb: $(du -h "$PROJECT_DIR/artifacts/zImage_dtb" | cut -f1)"
elif [ -f "$PROJECT_DIR/artifacts/zImage" ]; then
    cp "$PROJECT_DIR/artifacts/zImage" "$PROJECT_DIR/tftpboot/"
    echo "✅ zImage: $(du -h "$PROJECT_DIR/artifacts/zImage" | cut -f1)"
fi

echo ""
echo "=== Готово ==="
echo "Для запуска TFTP/NFS: docker compose up -d tftp-server nfs-server"