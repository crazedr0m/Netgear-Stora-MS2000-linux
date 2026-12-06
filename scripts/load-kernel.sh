#!/bin/bash
# Скрипт загрузки ядра по TFTP на целевое устройство

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
ARTIFACTS_DIR="$PROJECT_DIR/artifacts"
TFTP_ROOT="$PROJECT_DIR/tftpboot"

echo "=== Скрипт загрузки ядра по TFTP ==="

# Проверка артефактов
if [ ! -f "$ARTIFACTS_DIR/zImage" ]; then
    echo "Ошибка: zImage не найден в $ARTIFACTS_DIR"
    echo "Соберите ядро сначала: ./scripts/build-kernel.sh"
    exit 1
fi

# Копирование ядра в TFTP корень
cp "$ARTIFACTS_DIR/zImage" "$TFTP_ROOT/"
echo "zImage скопирован в TFTP корень"

# Копирование U-Boot (если есть)
if [ -f "$ARTIFACTS_DIR/u-boot.bin" ]; then
    cp "$ARTIFACTS_DIR/u-boot.bin" "$TFTP_ROOT/"
    echo "U-Boot скопирован"
else
    echo "Предупреждение: U-Boot не найден"
fi

# Создание конфигурации для U-Boot
cat > "$TFTP_ROOT/uEnv.txt" << 'EOF'
BOOT=zImage
MACHINE=stora-ms2000
EOF

echo ""
echo "=== TFTP корень готов ==="
echo "Путь: $TFTP_ROOT"
echo ""
echo "Файлы:"
ls -la "$TFTP_ROOT/"

echo ""
echo "Для загрузки по TFTP используйте:"
echo "  atftpd -s $TFTP_ROOT"
echo ""
echo "Или через Docker:"
echo "  docker exec netgear-tftp-nfs atftpd -s /tftpboot"
