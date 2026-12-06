#!/bin/bash
# Скрипт запуска TFTP/NFS серверов через Docker Compose

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== Скрипт запуска TFTP/NFS серверов через Docker Compose ==="

# Проверка Docker Compose
if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo "Ошибка: Docker Compose не найден"
    exit 1
fi

# Создание рабочих каталогов
mkdir -p \
    "$PROJECT_DIR/artifacts/nfsroot" \
    "$PROJECT_DIR/artifacts/nfsboot" \
    "$PROJECT_DIR/tftpboot"

# Копирование артефактов в NFS (если есть)
if [ -f "$PROJECT_DIR/artifacts/zImage" ]; then
    cp "$PROJECT_DIR/artifacts/zImage" "$PROJECT_DIR/artifacts/nfsroot/"
    echo "zImage скопирован в nfsroot"
fi

# Копирование U-Boot (если есть)
if [ -f "$PROJECT_DIR/artifacts/u-boot.bin" ]; then
    cp "$PROJECT_DIR/artifacts/u-boot.bin" "$PROJECT_DIR/artifacts/nfsroot/"
    echo "u-boot скопирован"
fi

# Запуск серверов через Docker Compose
echo ""
echo "=== Запуск TFTP/NFS серверов ==="
cd "$PROJECT_DIR"
docker compose up -d tftp-server nfs-server

# Проверка статуса
echo ""
echo "=== Статус контейнеров ==="
docker compose ps

echo ""
echo "=== Проверка доступности ==="
docker compose port tftp-server 69
docker compose port nfs-server 2049

echo ""
echo "=== Каталог TFTP ==="
ls -la "$PROJECT_DIR/tftpboot/"

echo ""
echo "=== Каталог NFS root ==="
ls -la "$PROJECT_DIR/artifacts/nfsroot/"

echo ""
echo "=== Каталог NFS boot ==="
ls -la "$PROJECT_DIR/artifacts/nfsboot/"

echo ""
echo "=== Серверы запущены ==="
echo "Для остановки:"
echo "  docker compose down"
