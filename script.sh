sudo dnf upgrade -y kernel kernel-core kernel-modules kernel-modules-extra kernel-devel kernel-headers
NEW_KERNEL=$(rpm -q --last kernel-core | head -n 1 | awk '{print $1}' | sed 's/kernel-core-//')
echo "Новое ядро: $NEW_KERNEL"
sudo akmods --kernels "$NEW_KERNEL" --force
sudo dracut --kver "$NEW_KERNEL" --force
sudo grubby --set-default="/boot/vmlinuz-${NEW_KERNEL}"
sudo grub2-mkconfig -o /boot/grub2/grub.cfg
sudo grubby --default-kernel
sudo reboot
