#!/bin/bash
# Скрипт сборки ядра внутри Docker контейнера
# Linux 4.12.x для Netgear Stora MS2000 (Marvell 88F6281)

set -e

KERNEL_DIR="${KERNEL_DIR:-linux-4.12.18}"
BUILD_DIR="/build/$KERNEL_DIR"

cd "$BUILD_DIR"

# 1. Конфигурация
echo "=== Настройка конфигурации ==="
if [ -f /config/kernel.config ]; then
    cp /config/kernel.config .config
    make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- olddefconfig
else
    make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- mvebu_v5_defconfig
fi

# 2. Device Tree
echo ""
echo "=== Device Tree ==="
if [ -f /dts/kirkwood-stora.dts ]; then
    cp /dts/kirkwood-stora.dts arch/arm/boot/dts/
    grep -q 'kirkwood-stora.dtb' arch/arm/boot/dts/Makefile || \
        sed -i '/kirkwood-sheevaplug-esata.dtb/a \\tkirkwood-stora.dtb \\' \
        arch/arm/boot/dts/Makefile
fi

# 3. Сборка ядра
echo ""
echo "=== Сборка ядра ==="
make -j$(nproc) ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- HOSTCFLAGS='-fcommon'

# 4. Артефакты
echo ""
echo "=== Подготовка артефактов ==="
cp arch/arm/boot/zImage /artifacts/zImage

if [ -f arch/arm/boot/dts/kirkwood-stora.dtb ]; then
    cp arch/arm/boot/dts/kirkwood-stora.dtb /artifacts/
    echo "✅ DTB: $(du -h /artifacts/kirkwood-stora.dtb | cut -f1)"

    # Вшиваем DTB в zImage (CONFIG_ARM_APPENDED_DTB=y)
    cat /artifacts/zImage /artifacts/kirkwood-stora.dtb > /artifacts/zImage_dtb
    echo "✅ zImage_dtb: $(du -h /artifacts/zImage_dtb | cut -f1) (zImage + DTB)"
fi

echo ""
echo "=== Сборка завершена ==="
ls -lh /artifacts/