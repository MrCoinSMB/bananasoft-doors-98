#!/bin/sh
# Lanzador de Android-x86 (1.6 a 5.1) con QEMU, para Termux o Linux.
# Uso:  ./android-emu.sh --descargar 5.1      baja AndroidX_YOSSystem.zip del repositorio
#       ./android-emu.sh Android5_1OSSystem.zip [RAM_MB] [NUCLEOS]
REPO="MrCoinSMB/bananasoft-doors-98"
RAM="${2:-1536}"; CPUS="${3:-2}"
command -v qemu-system-x86_64 >/dev/null || { echo "Falta QEMU: pkg install qemu-system-x86-64-headless (Termux)"; exit 1; }
if [ "$1" = "--descargar" ]; then
  V=$(echo "$2" | tr . _); N="Android${V}OSSystem.zip"
  URL=$(curl -fsSL "https://api.github.com/repos/$REPO/releases" | grep -o "https://[^\"]*/$N" | head -1)
  [ -z "$URL" ] && { echo "No encontre $N en los releases (ejemplos: 1.6 2.2 2.3 3.2 4.0 4.3 4.4 5.1)"; exit 1; }
  curl -L -C - --progress-bar -o "$N" "$URL" && echo "Listo: ./android-emu.sh $N"; exit $?
fi
ZIP="$1"; [ -f "$ZIP" ] || { echo "Uso: $0 AndroidX_YOSSystem.zip [RAM_MB] [NUCLEOS]  |  $0 --descargar 5.1"; exit 1; }
D="${ZIP%.zip}"; [ -d "$D" ] || unzip -q "$ZIP"
ISO=$(ls "$D"/*.iso | head -1)
if [ -w /dev/kvm ]; then ACCEL="-accel kvm -cpu host"; else ACCEL="-accel tcg,thread=multi -cpu Penryn"; fi
echo "Arrancando $ISO  (RAM ${RAM}MB, ${CPUS} nucleos). Conecta tu visor VNC a 127.0.0.1:5900"
exec qemu-system-x86_64 -machine pc $ACCEL -smp "$CPUS" -m "$RAM" -cdrom "$ISO" -boot d \
  -vga std -device usb-ehci -device usb-tablet -netdev user,id=n0 -device e1000,netdev=n0 \
  -display vnc=127.0.0.1:0
