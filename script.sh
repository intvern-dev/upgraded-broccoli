#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Запустите скрипт через sudo: sudo bash fix_nvidia.sh"
  exit 1
fi

echo "=== 1. Настройка ссылок RPM Fusion ==="
N="https://"
H="mirrors.rpmfusion.org"
FEDORA_VER=$(rpm -E %fedora)
FREE_URL="${N}${H}/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm"
NONFREE_URL="${N}${H}/nonfree/fedora/rpmfusion-nonfree-release-${FEDORA_VER}.noarch.rpm"

echo "=== 2. Очистка параметров GRUB ==="
sed -i 's|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX="rhgb quiet rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core nvidia-drm.modeset=1"|' /etc/default/grub
grub2-mkconfig -o /boot/grub2/grub.cfg
grubby --update-kernel=ALL --remove-args="nouveau.modeset=1 nvidia_drm.modeset=1 nomodeset 3" --args="rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core nvidia-drm.modeset=1"

echo "=== 3. Подключение репозиториев и установка заголовков ядра ==="
dnf install -y "$FREE_URL" "$NONFREE_URL"
dnf install -y kernel-devel-$(uname -r) kernel-headers gcc make akmods

echo "=== 4. Переустановка драйвера NVIDIA 580xx для GT 1030 ==="
dnf remove -y "*nvidia*" || true
dnf install -y akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda

echo "=== 5. Принудительная сборка модуля ядра (ждите, это займет 1-3 минуты) ==="
akmods --force
dracut --force

echo "=== 6. Проверка сборки ==="
modinfo -F version nvidia

echo "Готово! Если выше отобразилась версия драйвера без ошибок — перезагрузите ПК командой: reboot"
