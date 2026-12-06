#!/bin/bash
# Скрипт сборки внутри Docker контейнера
# Для сборки ядра ARM (Linux 4.12.x)

set -e

KERNEL_VERSION="${KERNEL_VERSION:-linux-4.12.18}"

# Проверка наличия исходников Linux
if [ ! -d "/build/$KERNEL_VERSION" ]; then
    echo "Исходники Linux не найдены в /build/$KERNEL_VERSION"
    echo "Скопируйте исходники в build/$KERNEL_VERSION"
    exit 1
fi

# Копирование конфигурации
echo "Копирование конфигурации ядра..."
cp /config/kernel.config "/build/$KERNEL_VERSION/.config" 2>/dev/null || true

# Копирование DTS
echo "Копирование Device Tree..."
cp /dts/kirkwood-stora.dts "/build/$KERNEL_VERSION/arch/arm/boot/dts/" 2>/dev/null || true
grep -q 'kirkwood-stora.dtb' "/build/$KERNEL_VERSION/arch/arm/boot/dts/Makefile" || \
    sed -i '/kirkwood-sheevaplug-esata.dtb/a \\tkirkwood-stora.dtb \\' \
    "/build/$KERNEL_VERSION/arch/arm/boot/dts/Makefile" 2>/dev/null || true

# Экспорт переменных
export ARCH=arm
export CROSS_COMPILE=arm-linux-gnueabi-
export KERNEL_VERSION=$KERNEL_VERSION

# Компиляция ядра
echo "=== Начало компиляции ядра ==="
cd "/build/$KERNEL_VERSION"

# Проверка конфигурации
if [ ! -f ".config" ]; then
    echo "Конфигурация не найдена, создаем базовую..."
    make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- mvebu_v5_defconfig
fi

echo "Настройка конфигурации..."
make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- olddefconfig

echo "Компиляция ядра (с HOSTCFLAGS=-fcommon для совместимости)..."
make -j$(nproc) ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- HOSTCFLAGS='-fcommon'

# Проверка результатов
echo "=== Проверка результатов ==="
if [ -f "arch/arm/boot/zImage" ]; then
    echo "✅ Ядро скомпилировано"
    cp arch/arm/boot/zImage /artifacts/zImage

    # DTB
    if [ -f "arch/arm/boot/dts/kirkwood-stora.dtb" ]; then
        cp arch/arm/boot/dts/kirkwood-stora.dtb /artifacts/
        echo "✅ DTB собран"
        # Вшиваем DTB в zImage (CONFIG_ARM_APPENDED_DTB=y)
        cat /artifacts/zImage /artifacts/kirkwood-stora.dtb > /artifacts/zImage_dtb
        echo "   → zImage_dtb (zImage + DTB appended)"
    fi

    echo ""
    echo "Артефакты:"
    ls -lh /artifacts/
else
    echo "❌ Ошибка: Ядро не скомпилировано"
    exit 1
fi

echo "=== Сборка завершена ==="