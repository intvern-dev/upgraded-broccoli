#!/bin/bash
# ==============================================================================
# Ultimate NVIDIA Fix для Fedora + GT 1030 (Pascal) + Wayland/KDE
# ==============================================================================
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Ошибка: Скрипт нужно запускать с правами root (sudo)."
  exit 1
fi

echo "=== [1/9] Проверка Secure Boot ==="
if command -v mokutil &> /dev/null && mokutil --sb-state | grep -q "SecureBoot enabled"; then
    echo "!!! ВНИМАНИЕ: Secure Boot включен. Драйвер не загрузится без подписи."
    echo "Рекомендуется отключить Secure Boot в BIOS."
else
    echo "Secure Boot выключен. Продолжаем."
fi

echo "=== [2/9] Подключение RPM Fusion ==="
if ! dnf repolist | grep -q "rpmfusion-nonfree"; then
    dnf install -y \
        https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
        https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
else
    echo "RPM Fusion уже подключен."
fi

echo "=== [3/9] Удаление старых драйверов NVIDIA и Nouveau ==="
# Удаляем все пакеты nvidia, чтобы начать с чистого листа
dnf remove -y 'akmod-nvidia*' 'xorg-x11-drv-nvidia*' 'nvidia-driver*' 'kmod-nvidia*' || true
# Удаляем пакет Nouveau, если он установлен
dnf remove -y xorg-x11-drv-nouveau || true

echo "=== [4/9] Блокировка Nouveau ==="
# Создаем конфиг для блокировки Nouveau, чтобы он не мешал драйверу NVIDIA
cat << 'EOF' > /etc/modprobe.d/blacklist-nouveau.conf
blacklist nouveau
options nouveau modeset=0
EOF
echo "Файл /etc/modprobe.d/blacklist-nouveau.conf создан."

echo "=== [5/9] Установка драйвера ветки 580xx (для Pascal / GT 1030) ==="
# GT 1030 (GP108) требует ветку 580xx, так как новые драйверы ее не поддерживают.
dnf install -y akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda libva-nvidia-driver

echo "=== [6/9] Настройка параметров ядра для Wayland ==="
# nvidia_drm.modeset=1 критически важен для работы Wayland
cat << 'EOF' > /etc/modprobe.d/nvidia-wayland.conf
options nvidia_drm modeset=1
EOF
# Добавляем параметр в GRUB для надежности
if ! grep -q "nvidia_drm.modeset=1" /etc/default/grub; then
    sed -i 's/GRUB_CMDLINE_LINUX="/GRUB_CMDLINE_LINUX="nvidia_drm.modeset=1 /' /etc/default/grub
    grub2-mkconfig -o /boot/grub2/grub.cfg || true
fi
echo "Параметры ядра настроены."

echo "=== [7/9] Принудительная сборка модуля ядра и обновление initramfs ==="
echo "Ожидание сборки модуля (может занять до 5 минут)..."
for i in {1..30}; do
    if modinfo -F version nvidia &>/dev/null; then
        echo "Модуль NVIDIA успешно собран. Версия: $(modinfo -F version nvidia)"
        break
    fi
    echo -n "."
    sleep 10
    if [ "$i" -eq 30 ]; then
        echo -e "\nПринудительная сборка..."
        akmods --force
    fi
done
dracut --force

echo "=== [8/9] Попытка настройки разрешения через kscreen-doctor ==="
REAL_USER=${SUDO_USER:-$USER}
USER_ID=$(id -u "$REAL_USER")
export XDG_RUNTIME_DIR="/run/user/$USER_ID"

if command -v kscreen-doctor &> /dev/null; then
    echo "Поиск подключенного выхода..."
    OUTPUT=$(sudo -u "$REAL_USER" XDG_RUNTIME_DIR="/run/user/$USER_ID" kscreen-doctor -o 2>/dev/null | grep -E "Output: [0-9]+ .*connected" | head -n1 | awk '{print $2}')
    
    if [ -n "$OUTPUT" ]; then
        echo "Найден выход: $OUTPUT"
        echo "Попытка добавить и применить режим 1920x1080 (60Hz, растянутый)..."
        sudo -u "$REAL_USER" XDG_RUNTIME_DIR="/run/user/$USER_ID" kscreen-doctor output."$OUTPUT".addCustomMode.1920.1080.60000.full 2>/dev/null || true
        echo "Если разрешение не изменилось, попробуй вручную: kscreen-doctor output.$OUTPUT.addCustomMode.1920.1080.60000.full"
    else
        echo "Не удалось определить выход. Пропускаем автонастройку."
    fi
else
    echo "kscreen-doctor не найден. Пропускаем автонастройку."
fi

echo "=== [9/9] Готово! Требуется перезагрузка. ==="
echo "После перезагрузки проверь:"
echo "1. Исчезли ли артефакты (шахматка)."
echo "2. Работает ли nvidia-smi (должен показать GT 1030)."
echo ""
echo "Если разрешение все еще растянуто или артефакты остались, есть два пути:"
echo "1. Откатить драйвер до версии 580.95 (в ней нет бага с ограничением разрешения):"
echo "   sudo dnf downgrade akmod-nvidia-580xx xorg-x11-drv-nvidia-580xx-cuda"
echo "2. Использовать утилиту Linux CRU для принудительного создания кастомного разрешения:"
echo "   Скачай AppImage с https://github.com/PhialsBasement/linux-cru, сделай исполняемым (chmod +x) и запусти."
