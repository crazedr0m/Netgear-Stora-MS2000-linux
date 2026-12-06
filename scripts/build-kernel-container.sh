#!/bin/bash
# Скрипт сборки внутри Docker контейнера
# Для сборки ядра ARM

set -e

# Проверка наличия исходников Linux
if [ ! -d "/build/linux-$KERNEL_VERSION" ]; then
    echo "Исходники Linux не найдены в /build/linux-$KERNEL_VERSION"
    echo "Скопируйте исходники в этот каталог или используйте:"
    echo "  git clone https://kernel.org/pub/kernel/linux/v2.6.22/linux-2.6.22.tar.xz /build/linux-2.6.22"
    exit 1
fi

# Копирование конфигурации
echo "Копирование конфигурации ядра..."
mkdir -p /build/linux-$KERNEL_VERSION/.config
cp /config/kernel.config /build/linux-$KERNEL_VERSION/.config 2>/dev/null || true

# Экспорт переменных окружения для перекompилляции x86 -> ARM
export ARCH=arm
export CROSS_COMPILE=arm-linux-gnueabi-
export KERNEL_VERSION=$KERNEL_VERSION

# Настройка переменных для x86 хоста
export CROSS_COMPILE_x86="arm-linux-gnueabi-"
export HOSTNAME=x86_64-linux-gnu

# Компиляция ядра
echo "=== Начало компиляции ядра ==="
cd /build/linux-$KERNEL_VERSION

# Проверка конфигурации
if [ ! -f ".config" ]; then
    echo "Конфигурация ядра не найдена"
    echo "Создаем базовую конфигурацию ARM..."
    make defconfig ARCH=arm CROSS_COMPILE=arm-linux-gnueabi-
fi

echo "Компиляция ядра..."
make -j$(nproc) ARCH=arm CROSS_COMPILE=arm-linux-gnueabi-

# Проверка результатов
if [ -f "arch/arm/boot/zImage" ]; then
    echo "=== Ядро скомпилировано ==="
    cp arch/arm/boot/zImage /artifacts/zImage
    
    # Сжатие конфигурации
    make savedefconfig ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- > /artifacts/config
    gzip -f /artifacts/config
    mv /artifacts/config.gz /artifacts/config.gz
    
    # Копирование модулей (если нужны)
    if [ -d "modules" ]; then
        cp -r modules /artifacts/modules
    fi
    
    echo "Артефакты:"
    echo "  - /artifacts/zImage"
    echo "  - /artifacts/config.gz"
else
    echo "Ошибка: Ядро не скомпилировано"
    exit 1
fi

echo "=== Сборка завершена ==="
