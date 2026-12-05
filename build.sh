#!/bin/bash
# Construye Bananasoft Doors 98 (ISO hibrida BIOS/UEFI). Ejecutar como root en Ubuntu 22.04/24.04.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
W=${WORKDIR:-/mnt/bd98-work}
R=$W/rootfs; ISO=$W/iso; OUT=$HERE/out
mkdir -p "$W" "$OUT"

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y debootstrap squashfs-tools xorriso mtools \
  grub-pc-bin grub-efi-amd64-bin grub-common jq unzip curl xz-utils

# 1) Sistema base
rm -rf "$R"; mkdir -p "$R"
debootstrap --variant=minbase --arch=amd64 noble "$R" http://archive.ubuntu.com/ubuntu

umnt() { for m in dev/pts dev sys proc; do umount -lf "$R/$m" 2>/dev/null || true; done; }
trap umnt EXIT
mount -t proc proc "$R/proc"; mount -t sysfs sys "$R/sys"
mount --bind /dev "$R/dev"; mount --bind /dev/pts "$R/dev/pts"

cat > "$R/etc/apt/sources.list" <<EOT
deb http://archive.ubuntu.com/ubuntu noble main universe multiverse restricted
deb http://archive.ubuntu.com/ubuntu noble-updates main universe multiverse restricted
deb http://archive.ubuntu.com/ubuntu noble-security main universe multiverse restricted
EOT
rm -f "$R"/etc/apt/sources.list.d/* 2>/dev/null || true
echo "bananasoft-doors98" > "$R/etc/hostname"
echo "nameserver 1.1.1.1" > "$R/etc/resolv.conf"
printf '#!/bin/sh\nexit 101\n' > "$R/usr/sbin/policy-rc.d"; chmod +x "$R/usr/sbin/policy-rc.d"

# 2) Paquetes
chroot "$R" dpkg --add-architecture i386
chroot "$R" apt-get update
export DEBIAN_FRONTEND=noninteractive
chroot "$R" apt-get install -y --no-install-recommends \
  linux-image-generic linux-firmware initramfs-tools live-boot live-boot-initramfs-tools \
  systemd-sysv udev dbus kmod sudo less nano ca-certificates locales \
  xserver-xorg-core xserver-xorg-input-all xserver-xorg-video-all xinit x11-xserver-utils x11-utils \
  icewm icewm-common pcmanfm xterm mousepad feh \
  network-manager network-manager-gnome policykit-1 \
  fonts-dejavu-core fonts-liberation fontconfig \
  libnss3 libgbm1 libasound2t64 libatk-bridge2.0-0t64 libatk1.0-0t64 libcups2t64 libxkbcommon0 \
  libxcomposite1 libxdamage1 libxfixes3 libxrandr2 libpango-1.0-0 libcairo2 libgtk-3-0t64 libvulkan1 xdg-utils \
  wine wine64 wine32:i386 \
  xdotool gsettings-desktop-schemas adwaita-icon-theme \
  mesa-utils alsa-utils pulseaudio \
  mpg123 dmz-cursor-theme xserver-xorg-legacy gvfs gvfs-daemons tzdata xauth libgl1-mesa-dri \
  language-pack-es shared-mime-info desktop-file-utils librsvg2-common dbus-x11 libgtk-3-bin

# 3) Idioma, zona horaria, usuario
chroot "$R" locale-gen es_CO.UTF-8 es_ES.UTF-8 en_US.UTF-8 >/dev/null
ln -sf /usr/share/zoneinfo/America/Bogota "$R/etc/localtime"
echo "America/Bogota" > "$R/etc/timezone"
chroot "$R" useradd -m -u 1000 -s /bin/bash -G sudo,audio,video,plugdev,input,render,adm bananero
chroot "$R" passwd -d bananero

# 4) Personalizacion (tema, iconos, fuente, menu, sonido, escritorio...)
tar -xJf "$HERE/overlay/bd98-overlay.tar.xz" -C "$R" --numeric-owner
chmod 440 "$R/etc/sudoers.d/bananero"
chmod -R a+rX "$R/usr/share/bananasoft" "$R/usr/share/icons/BD98"
chroot "$R" chown -R 1000:1000 /home/bananero
chroot "$R" fc-cache -f
chroot "$R" update-mime-database /usr/share/mime >/dev/null 2>&1 || true
chroot "$R" update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
chroot "$R" gtk-update-icon-cache -f /usr/share/icons/BD98 >/dev/null 2>&1 || true
chroot "$R" systemctl enable NetworkManager >/dev/null 2>&1 || true
chroot "$R" systemctl disable systemd-networkd-wait-online.service >/dev/null 2>&1 || true

# 5) Chrome real (Chrome for Testing, ultima version estable)
URL=$(curl -fsSL https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json \
  | jq -r '.channels.Stable.downloads.chrome[] | select(.platform=="linux64") | .url')
curl -fsSL "$URL" -o "$W/chrome.zip"
rm -rf "$W/chrome-x"; unzip -q "$W/chrome.zip" -d "$W/chrome-x"
mkdir -p "$R/opt/chrome"; cp -a "$W"/chrome-x/chrome-linux64/. "$R/opt/chrome/"

# 6) Prefijo de Wine precreado
chroot "$R" su - bananero -c 'WINEDLLOVERRIDES="mscoree,mshtml=" WINEDEBUG=-all timeout 240 wineboot -i' || true
chroot "$R" su - bananero -c 'wineserver -k' || true

# 7) Initramfs y limpieza
chroot "$R" update-initramfs -u -k all
chroot "$R" apt-get clean
rm -f "$R/usr/sbin/policy-rc.d"
rm -rf "$R"/var/lib/apt/lists/* "$R"/usr/share/doc/* "$R"/usr/share/man/* "$R"/tmp/* "$R/home/bananero/.cache" 2>/dev/null || true
umnt; trap - EXIT

# 8) ISO
rm -rf "$ISO"; mkdir -p "$ISO/live" "$ISO/boot/grub/fonts"
cp -L "$R"/boot/vmlinuz "$ISO/live/vmlinuz" 2>/dev/null || cp -L "$(ls "$R"/boot/vmlinuz-* | tail -1)" "$ISO/live/vmlinuz"
cp -L "$R"/boot/initrd.img "$ISO/live/initrd.img" 2>/dev/null || cp -L "$(ls "$R"/boot/initrd.img-* | tail -1)" "$ISO/live/initrd.img"
cp "$HERE/grub/grub.cfg" "$HERE/grub/bg.png" "$ISO/boot/grub/"
cp "$HERE/grub/unicode.pf2" "$ISO/boot/grub/fonts/"
mksq() { rm -f "$ISO/live/filesystem.squashfs"
  mksquashfs "$R" "$ISO/live/filesystem.squashfs" -comp zstd -Xcompression-level "$1" -b 256K -noappend \
    -e boot/initrd.img.old boot/vmlinuz.old; }
mksq 10
grub-mkrescue -o "$OUT/BananasoftDoors98.iso" "$ISO" -volid BD98
SIZE=$(stat -c %s "$OUT/BananasoftDoors98.iso")
if [ "$SIZE" -gt $((2000*1024*1024)) ]; then   # limite de GitHub: 2 GiB por archivo
  echo "ISO grande ($SIZE); recomprimiendo con nivel 19"; mksq 19
  grub-mkrescue -o "$OUT/BananasoftDoors98.iso" "$ISO" -volid BD98
fi
ls -lh "$OUT"
