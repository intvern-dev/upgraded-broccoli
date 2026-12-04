cat << 'EOF' > fix_wayland_nvidia.sh
#!/bin/bash
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Запустите скрипт с правами root: sudo bash fix_wayland_nvidia.sh"
  exit 1
fi

echo "=== 1. Проверка и подготовка ядра ==="
CURRENT_KERNEL=$(uname -r)
echo "Текущее ядро: $CURRENT_KERNEL"

if ! rpm -q "kernel-devel-${CURRENT_KERNEL}" >/dev/null 2>&1; then
  echo "Пакет kernel-devel для $CURRENT_KERNEL не установлен. Пробую установить..."
  if ! dnf install -y "kernel-devel-${CURRENT_KERNEL}" "kernel-headers"; then
    echo "ВНИМАНИЕ: В репозитории нет заголовков для старого ядра $CURRENT_KERNEL!"
    echo "Обновляю ядро до самого свежего. После выполнения перезагрузите ПК и запустите скрипт снова."
    dnf update -y "kernel*"
    exit 0
  fi
fi

echo "=== 2. Очистка старых пакетов NVIDIA через dnf ==="
dnf remove -y "*nvidia*" || true
dnf autoremove -y || true
rm -rf /var/cache/akmods/nvidia* /etc/X11/xorg.conf.d/*nvidia* /etc/X11/xorg.conf

echo "=== 3. Запись полного cmdline для Wayland и GT 1030 ==="
FULL_ARGS="ro rootflags=subvol=root rhgb quiet rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core nvidia-drm.modeset=1 nvidia-drm.fbdev=1"
FULL_CMDLINE="root=UUID=e542e4c0-777b-4f1f-b1aa-bac37665e80e ${FULL_ARGS}"

echo "$FULL_CMDLINE" > /etc/kernel/cmdline
sed -i 's|^GRUB_CMDLINE_LINUX=.*|GRUB_CMDLINE_LINUX="rhgb quiet rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core nvidia-drm.modeset=1 nvidia-drm.fbdev=1"|' /etc/default/grub

grubby --update-kernel=ALL --remove-args="nouveau.modeset=1 nvidia_drm.modeset=1 nvidia-drm.modeset=1 nvidia-drm.fbdev=1 rd.driver.blacklist=nouveau rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau modprobe.blacklist=nouveau,nova_core nomodeset 3"
grubby --update-kernel=ALL --args="rd.driver.blacklist=nouveau,nova_core modprobe.blacklist=nouveau,nova_core nvidia-drm.modeset=1 nvidia-drm.fbdev=1"
grub2-mkconfig -o /boot/grub2/grub.cfg

echo "=== 4. Подключение RPM Fusion и установка драйвера 580xx + Wayland ==="
N="https://"
H="mirrors.rpmfusion.org"
V=$(rpm -E %fedora)
dnf install -y "${N}${H}/free/fedora/rpmfusion-free-release-${V}.noarch.rpm" "${N}${H}/nonfree/fedora/rpmfusion-nonfree-release-${V}.noarch.rpm"
dnf config-manager setopt rpmfusion-free.enabled=1 rpmfusion-nonfree.enabled=1 || true

dnf install -y gcc make akmods akmod-nvidia-580xx egl-wayland xorg-x11-drv-nvidia-580xx-libs

echo "=== 5. Сборка модуля ядра и обновление initramfs ==="
akmods --rebuild --force
dracut --force

echo "=== 6. Итоговая проверка ==="
if modinfo -F version nvidia >/dev/null 2>&1; then
  echo "ГОТОВО! Модуль NVIDIA $(modinfo -F version nvidia) успешно собран для Wayland."
  echo "Перезагрузите компьютер командой: reboot"
else
  echo "ОШИБКА СБОРКИ! Лог ошибки:"
  tail -n 20 /var/cache/akmods/nvidia-580xx/*.failed.log 2>/dev/null || true
fi
EOF
sudo bash fix_wayland_nvidia.sh
