cat << 'EOF' > install_bottles.sh
#!/bin/bash
set -e

P="https://"
H="dl.flathub.org"
R_FILE="/repo/flathub.flatpakrepo"
R_URL="/repo/"

echo "=== Настройка быстрого репозитория Flathub ==="
flatpak remote-delete fedora --force 2>/dev/null || true
flatpak remote-add --if-not-exists flathub "${P}${H}${R_FILE}"
sudo flatpak remote-modify --url="${P}${H}${R_URL}" flathub

echo "=== Установка Bottles ==="
flatpak install flathub com.usebottles.bottles -y

echo "=== Готово! Запускаю Bottles... ==="
flatpak run com.usebottles.bottles &
EOF
chmod +x install_bottles.sh && ./install_bottles.sh
