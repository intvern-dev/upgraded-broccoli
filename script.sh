#!/bin/bash
# ==============================================================================
# Скрипт исправления артефактов NVIDIA на Wayland (Fedora + KDE)
# ==============================================================================
set -e

if [ "$EUID" -ne 0 ]; then
  echo "Ошибка: Скрипт нужно запускать с правами root (sudo)."
  exit 1
fi

echo "=== [1/4] Отключение GSP-прошивки (частая причина артефактов) ==="
# GSP (GPU System Processor) firmware может вызывать сбои на старых картах
# в новых драйверах. Создаем конфиг для его отключения.
cat << 'EOF' > /etc/modprobe.d/nvidia-gsp-fix.conf
options nvidia NVreg_EnableGpuFirmware=0
EOF
echo "Файл /etc/modprobe.d/nvidia-gsp-fix.conf создан."

echo "=== [2/4] Обновление initramfs ==="
# Чтобы параметры применились при загрузке, обновляем загрузочный образ
dracut --force

echo "=== [3/4] Настройка разрешения через kscreen-doctor ==="
# Проверяем, доступен ли kscreen-doctor (работает в сессии пользователя)
if command -v kscreen-doctor &> /dev/null; then
    echo "Попытка найти и применить разрешение 1920x1080 (если доступно)..."
    # Получаем список выходов и ищем подключенный монитор
    OUTPUT=$(kscreen-doctor -o | grep -E "Output: [0-9]+ .*connected" | head -n1 | awk '{print $2}')
    
    if [ -n "$OUTPUT" ]; then
        echo "Найден выход: $OUTPUT"
        # Пытаемся применить режим 1920x1080 (индекс 0 обычно основной)
        kscreen-doctor output.$OUTPUT.mode.0 || echo "Не удалось применить режим автоматически, попробуй вручную."
    else
        echo "Подключенный выход не найден. Настрой разрешение вручную в System Settings."
    fi
else
    echo "kscreen-doctor не найден (возможно, ты не в сессии KDE). Пропускаем этот шаг."
fi

echo "=== [4/4] Готово! Требуется перезагрузка ==="
echo "После перезагрузки проверь, исчезли ли артефакты."
echo "Если разрешение всё ещё растянуто, попробуй выполнить вручную:"
echo "  kscreen-doctor output.ИМЯ_ВЫХОДА.addCustomMode.1920.1080.60.full"
echo "Где 'full' означает растягивание на весь экран."
