cat << 'EOF' > install_bottles.sh
#!/bin/bash
set -e

echo "=== Настройка быстрого репозитория Flathub ==="
flatpak remote-delete fedora --force 2>/dev/null || true
flatpak remote-add --if-not-exists flathub https://flathub.org
sudo flatpak remote-modify --url=https://flathub.org flathub

echo "=== Установка Bottles ==="
flatpak install flathub com.usebottles.bottles -y

echo "=== Готово! Запускаю Bottles... ==="
flatpak run com.usebottles.bottles &
EOF
chmod +x install_bottles.sh && ./install_bottles.sh
