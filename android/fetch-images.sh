#!/bin/bash
# Descarga las ISOs oficiales de Android-x86 (1.6 a 5.1) y las empaqueta como AndroidX_YOSSystem.zip
set -uo pipefail
OUT="$(pwd)/out"; mkdir -p "$OUT" work; cd work
VERSIONS="1.6 2.2 2.3 3.2 4.0 4.3 4.4 5.1"
curl -fsSL -m 120 --retry 3 "https://sourceforge.net/projects/android-x86/rss?path=/&limit=1000" -o rss.xml || echo "AVISO: no se pudo leer el listado de SourceForge"
grep -o '/Release [^<>]*\.iso' rss.xml | sort -u > isos.txt || true
echo "== ISOs encontradas =="; cat isos.txt
: > report.txt
for V in $VERSIONS; do
  CANDS=$(grep -E "^/Release ${V}[^/]*/" isos.txt | grep -viE 'x86_64|eeepc|asus|dell' || true)
  [ -z "$CANDS" ] && CANDS=$(grep -E "^/Release ${V}[^/]*/" isos.txt | grep -v x86_64 || true)
  P=$(printf '%s\n' "$CANDS" | sed '/^$/d' | sort -V | tail -1)
  if [ -z "$P" ]; then echo "Android $V: NO ENCONTRADA" | tee -a report.txt; continue; fi
  F=$(basename "$P"); URL="https://sourceforge.net/projects/android-x86/files$(printf '%s' "$P" | sed 's/ /%20/g')/download"
  echo ">> Android $V: $P"
  if ! curl -fL --retry 3 -m 2400 -o "$F" "$URL"; then echo "Android $V: DESCARGA FALLIDA ($P)" | tee -a report.txt; rm -f "$F"; continue; fi
  SZ=$(stat -c %s "$F")
  if [ "$SZ" -lt 50000000 ] || ! file "$F" | grep -qi 'ISO 9660'; then echo "Android $V: ARCHIVO INVALIDO ($F, $SZ bytes)" | tee -a report.txt; rm -f "$F"; continue; fi
  N="Android${V//./_}OSSystem"; rm -rf "$N"; mkdir "$N"; mv "$F" "$N/"
  cat > "$N/LEEME.txt" <<EOT
Android-x86 $V ($F)
Proyecto: https://www.android-x86.org  (licencias GPL/Apache, sin apps de Google)
Uso: ./android-emu.sh $N.zip     (en Termux o Linux, con QEMU instalado)
No hacen falta drivers: QEMU emula tarjeta de video std, red e1000 y mouse/tablet USB.
EOT
  zip -q -1 -r "$OUT/$N.zip" "$N"
  echo "Android $V: OK -> $N.zip ($(stat -c %s "$OUT/$N.zip") bytes) [$F]" | tee -a report.txt
  rm -rf "$N"
done
( cd "$OUT" && sha256sum *.zip > sha256sums.txt 2>/dev/null || true )
cp report.txt "$OUT/informe.txt"
ls -lh "$OUT"
ls "$OUT"/*.zip >/dev/null 2>&1   # falla si no se genero ningun zip
