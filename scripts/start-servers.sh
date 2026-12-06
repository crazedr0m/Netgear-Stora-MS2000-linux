#!/bin/bash
# Скрипт запуска TFTP и NFS серверов
# Используем готовые образы Docker Hub

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

echo "=== Скрипт запуска TFTP/NFS серверов ==="

# Проверка Docker
if ! command -v docker &> /dev/null; then
    echo "Ошибка: Docker не найден"
    exit 1
fi

# Создание рабочих каталогов
mkdir -p \
    "$PROJECT_DIR/artifacts/nfsroot" \
    "$PROJECT_DIR/artifacts/nfsboot" \
    "$PROJECT_DIR/tftpboot"

# Копирование артефактов в NFS
if [ -f "$PROJECT_DIR/artifacts/zImage" ]; then
    cp "$PROJECT_DIR/artifacts/zImage" "$PROJECT_DIR/artifacts/nfsroot/"
    echo "zImage скопирован в nfsroot"
fi

# Копирование U-Boot для NFS
if [ -f "$PROJECT_DIR/artifacts/u-boot.bin" ]; then
    cp "$PROJECT_DIR/artifacts/u-boot.bin" "$PROJECT_DIR/artifacts/nfsroot/"
    echo "u-boot скопирован"
fi

# Запуск TFTP сервера (atftpd)
echo ""
echo "Запуск TFTP сервера..."
docker run -d \
    --name tftp-server \
    --hostname tftp-server \
    --privileged \
    -v "$PROJECT_DIR/tftpboot:/tftpboot:ro" \
    --net host \
    -p 69:69/udp \
    --restart unless-stopped \
    atftpd

# Проверка статуса TFTP
sleep 2
if docker ps | grep -q tftp-server; then
    echo "TFTP сервер запущен (atftpd:latest)"
else
    echo "Ошибка: TFTP сервер не запущен"
    exit 1
fi

# Запуск NFS сервера
echo ""
echo "Запуск NFS сервера..."

# Создаём отдельный контейнер для NFS
docker run -d \
    --name nfs-server \
    --hostname nfs-server \
    --privileged \
    -v "$PROJECT_DIR/artifacts/nfsroot:/nfsroot:ro" \
    -v "$PROJECT_DIR/artifacts/nfsboot:/nfsboot:ro" \
    --net host \
    -p 2049:2049/tcp \
    -p 2049:2049/udp \
    -p 111:111/tcp \
    -p 111:111/udp \
    -p 20048:20048/tcp \
    -p 20048:20048/udp \
    --restart unless-stopped \
    nfs

# Проверка статуса NFS
sleep 2
if docker ps | grep -q nfs-server; then
    echo "NFS сервер запущен"
else
    echo "Ошибка: NFS сервер не запущен"
    exit 1
fi

# Проверка статуса контейнеров
echo ""
echo "=== Статус контейнеров ==="
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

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
echo "TFTP:  порт 69/udp"
echo "NFS:   порт 2049/tcp,udp"
