#!/bin/bash
# ==============================================================================
# Финальный скрипт автоматического восстановления NVIDIA для Fedora + GT 1030
# ==============================================================================
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Ошибка: Скрипт нужно запускать с правами root (sudo)."
  exit 1
fi

echo "=== [1/5] Полная очистка старых драйверов и проблемных конфигов ==="
dnf remove -y 'akmod-nvidia*' 'xorg-x11-drv-nvidia*' 'nvidia-driver*' 'kmod-nvidia*' xorg-x11-drv-nouveau || true
rm -f /etc/modprobe.d/blacklist-nouveau.conf
# Очищаем все потенциально опасные кастомные аргументы из GRUB
grubby --update-kernel=ALL --remove-args="nvidia-drm.modeset=1 nvidia-drm.fbdev=1 rd.driver.blacklist=nouveau modprobe.blacklist=nouveau" || true

echo "=== [2/5] Подключение репозиториев RPM Fusion ==="
dnf install -y \
    https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
    https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm || true

echo "=== [3/5] Установка инструментов сборки и драйвера 580xx ==="
dnf install -y kernel-devel-$(uname -r) kernel-headers gcc make
dnf install -y akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda

echo "=== [4/5] Принудительная компиляция и обновление initramfs ==="
echo "Подождите, идет сборка модуля ядра (может занять пару минут)..."
akmods --force
dracut --force --regenerate-all

echo "=== [5/5] Готово! ==="
echo "Теперь выполните перезагрузку: sudo reboot"
