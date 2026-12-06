#!/bin/bash
# Скрипт сборки через Docker Compose

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
DOCKER_COMPOSE="$PROJECT_DIR/docker-compose.yml"

echo "=== Сборка через Docker Compose ==="
echo "Проект: $PROJECT_DIR"
echo ""

# Проверка Docker Compose
if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
    echo "Ошибка: Docker Compose не найден"
    echo "Установите:"
    echo "  apt install docker-compose"
    echo "  или используйте: docker compose"
    exit 1
fi

# Создание каталогов
mkdir -p \
    "$PROJECT_DIR/build/linux-2.6.22" \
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
cp "$PROJECT_DIR/config/kernel.config" "$PROJECT_DIR/build/linux-2.6.22/.config"

# Запуск контейнера сборки
echo ""
echo "=== Запуск контейнера сборки ==="
docker compose up --build --force-recreate build-container

# Проверка результатов
echo ""
echo "=== Проверка артефактов ==="
if [ -f "$PROJECT_DIR/artifacts/zImage" ]; then
    echo "✓ zImage создан"
else
    echo "✗ zImage не найден"
    exit 1
fi

if [ -f "$PROJECT_DIR/artifacts/config.gz" ]; then
    echo "✓ config.gz создан"
else
    echo "⚠ config.gz не создан (можно игнорировать)"
fi

echo ""
echo "=== Тестирование серверов ==="
echo "Запуск TFTP/NFS серверов..."
docker compose up -d tftp-server nfs-server

sleep 5

echo ""
echo "=== Статус контейнеров ==="
docker compose ps

echo ""
echo "=== Проверка доступности портов ==="
docker compose port tftp-server 69
docker compose port nfs-server 2049

echo ""
echo "=== Готово ==="
echo "Для остановки серверов:"
echo "  docker compose down"
echo ""
echo "Для остановки только сборки:"
echo "  docker compose stop build-container"
