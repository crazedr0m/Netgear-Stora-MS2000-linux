#!/bin/bash
# Скрипт сборки через Docker Compose для Linux 4.12.x

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

KERNEL_DIR="linux-4.12.18"

echo "=== Сборка через Docker Compose ==="
echo "Проект: $PROJECT_DIR"
echo "Ядро: $KERNEL_DIR"
echo ""

# Проверка Docker Compose
if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo "Ошибка: Docker Compose не найден"
    exit 1
fi

# Создание каталогов
mkdir -p \
    "$PROJECT_DIR/build/$KERNEL_DIR" \
    "$PROJECT_DIR/artifacts" \
    "$PROJECT_DIR/tftpboot" \
    "$PROJECT_DIR/artifacts/nfsroot" \
    "$PROJECT_DIR/artifacts/nfsboot"

# Сборка образа для сборки ядра
echo "=== Сборка Docker образа для сборки ==="
cd "$PROJECT_DIR"
docker compose build build-container

# Копирование конфигурации
echo ""
echo "=== Копирование конфигурации ядра ==="
cp "$PROJECT_DIR/config/kernel.config" "$PROJECT_DIR/build/$KERNEL_DIR/.config"

# Копирование DTS файла
echo ""
echo "=== Установка Device Tree (kirkwood-stora.dts) ==="
cp "$PROJECT_DIR/dts/kirkwood-stora.dts" "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/"

# Добавление в Makefile, если нет
grep -q 'kirkwood-stora.dtb' "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/Makefile" || \
    sed -i '/kirkwood-sheevaplug-esata.dtb/a \\tkirkwood-stora.dtb \\' \
    "$PROJECT_DIR/build/$KERNEL_DIR/arch/arm/boot/dts/Makefile"

# Запуск контейнера сборки
echo ""
echo "=== Запуск контейнера сборки ==="
docker compose run --rm build-container bash -c "
  set -e
  cd /build/$KERNEL_DIR

  echo '=== Настройка конфигурации ==='
  make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- olddefconfig

  echo ''
  echo '=== Сборка ядра ==='
  make ARCH=arm CROSS_COMPILE=arm-linux-gnueabi- HOSTCFLAGS='-fcommon' -j\$(nproc)

  echo ''
  echo '=== Копирование артефактов ==='
  cp arch/arm/boot/zImage /artifacts/zImage
  cp arch/arm/boot/dts/kirkwood-stora.dtb /artifacts/ 2>/dev/null || true
  if [ -f /artifacts/kirkwood-stora.dtb ]; then
    cat /artifacts/zImage /artifacts/kirkwood-stora.dtb > /artifacts/zImage_dtb
    echo '   → zImage_dtb (zImage + DTB appended)'
  fi
"

# Проверка результатов
echo ""
echo "=== Проверка артефактов ==="
if [ -f "$PROJECT_DIR/artifacts/zImage" ]; then
    echo "✅ zImage собран: $(ls -lh "$PROJECT_DIR/artifacts/zImage" | awk '{print $5}')"
else
    echo "❌ zImage не найден"
    exit 1
fi

if [ -f "$PROJECT_DIR/artifacts/zImage_dtb" ]; then
    echo "✅ zImage_dtb (с вшитым DTB): $(ls -lh "$PROJECT_DIR/artifacts/zImage_dtb" | awk '{print $5}')"
    cp "$PROJECT_DIR/artifacts/zImage_dtb" "$PROJECT_DIR/tftpboot/"
    echo "   → tftpboot/zImage_dtb"
elif [ -f "$PROJECT_DIR/artifacts/kirkwood-stora.dtb" ]; then
    echo "✅ DTB собран: $(ls -lh "$PROJECT_DIR/artifacts/kirkwood-stora.dtb" | awk '{print $5}')"
else
    echo "⚠ DTB не создан"
fi

echo ""
echo "=== Готово ==="
echo "Для запуска TFTP/NFS серверов: docker compose up -d tftp-server nfs-server"