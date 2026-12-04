cat << 'EOF' > diag_nvidia.sh
#!/bin/bash

OUT="report.txt"
{
  echo "=== 1. СИСТЕМА И ЯДРО ==="
  uname -a
  cat /proc/cmdline

  echo -e "\n=== 2. ЗАГРУЖЕННЫЕ МОДУЛИ GPU ==="
  lsmod | grep -E "nvidia|nouveau|nova|drm" || echo "Модули GPU не загружены!"

  echo -e "\n=== 3. ПАРАМЕТРЫ NVIDIA_DRM И ПАКЕТЫ ==="
  cat /sys/module/nvidia_drm/parameters/modeset 2>/dev/null || echo "modeset: недоступен"
  cat /sys/module/nvidia_drm/parameters/fbdev 2>/dev/null || echo "fbdev: недоступен"
  rpm -qa | grep -E "nvidia|sddm|kwin|wayland" | sort

  echo -e "\n=== 4. СТАТУС SDDM (ЭКРАН ВХОДА) ==="
  systemctl is-active sddm || true
  journalctl -u sddm -b --no-pager | tail -n 20

  echo -e "\n=== 5. ОШИБКИ ЯДРА (DMESG) ПО GPU ==="
  dmesg | grep -iE "nvidia|nvrm|drm|nouveau|pci|error|fail" | tail -n 30

  echo -e "\n=== 6. КРИТИЧЕСКИЕ ОШИБКИ СИСТЕМЫ ==="
  journalctl -b -p 3 --no-pager | tail -n 20
} > "$OUT" 2>&1

echo "Отчет сохранен в файл: $(pwd)/$OUT"
echo "Пробую загрузить отчет в сеть для получения короткой ссылки..."

N="https://"
P="paste.rs"
URL=$(curl -s --data-binary @"$OUT" "${N}${P}/" || true)

if [[ "$URL" == http* ]]; then
  echo "ГОТОВО! Просто напишите мне эту ссылку:"
  echo "$URL"
else
  echo "Нет сети для загрузки. Вывожу ключевые строки на экран (сделайте фото):"
  grep -E "===|nvidia|NVRM|EE|failed|Error|active|modeset" "$OUT" | head -n 35
fi
EOF
bash diag_nvidia.sh
