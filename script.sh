#!/bin/bash
# ==============================================================================
# Автоматический исправитель драйверов NVIDIA для Fedora Linux (GT 1030 / Pascal)
# ==============================================================================
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Ошибка: Скрипт нужно запускать с правами root (sudo)."
  exit 1
fi

echo "=== [1/6] Проверка Secure Boot ==="
if command -v mokutil &> /dev/null && mokutil --sb-state | grep -q "SecureBoot enabled"; then
    echo "⚠️ ВНИМАНИЕ: Secure Boot включен. Без подписи ключей модуль NVIDIA может не запуститься."
    echo "Рекомендуется отключить Secure Boot в BIOS, если возникнут проблемы."
fi

echo "=== [2/6] Подключение репозиториев RPM Fusion ==="
dnf install -y \
    https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
    https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm || true

echo "=== [3/6] Полная очистка старых драйверов и пакетов ==="
dnf remove -y 'akmod-nvidia*' 'xorg-x11-drv-nvidia*' 'nvidia-driver*' 'kmod-nvidia*' xorg-x11-drv-nouveau || true

echo "=== [4/6] Жесткая блокировка Nouveau и конфликтующих модулей ==="
cat << 'EOF' > /etc/modprobe.d/blacklist-nouveau.conf
blacklist nouveau
options nouveau modeset=0
EOF

# Добавляем параметры в GRUB для предотвращения зависаний и проблем с разрешением (simpledrm / fbdev)
grubby --update-kernel=ALL --args="rd.driver.blacklist=nouveau modprobe.blacklist=nouveau nvidia-drm.modeset=1 nvidia-drm.fbdev=1"

echo "=== [5/6] Установка зависимостей сборки и драйвера 580xx ==="
dnf install -y kernel-devel-$(uname -r) kernel-headers gcc make
dnf install -y akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda libva-nvidia-driver

echo "=== [6/6] Принудительная компиляция модуля и обновление initramfs ==="
echo "Ожидание сборки модуля ядра (это может занять пару минут)..."
akmods --force
dracut --force --regenerate-all

echo "=== Готово! ==="
echo "Перезагрузите систему командой: sudo reboot"
