#!/bin/bash
# Descarga las ISOs oficiales de Android-x86 (1.6 a 5.1) y las empaqueta como AndroidX_YOSSystem.zip
set -uo pipefail
OUT="$(pwd)/out"; mkdir -p "$OUT" work; cd work
VERSIONS="1.6 2.2 2.3 3.2 4.0 4.3 4.4 5.1"
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"
SF="https://sourceforge.net/projects/android-x86/files"
get() { curl -fsSL -m 120 --retry 3 -A "$UA" "$1" 2>/dev/null; }
# lista de carpetas "Release X"
{ get "$SF/" ; get "https://sourceforge.net/projects/android-x86/rss?path=/"; } > root.txt || true
sed 's/%20/ /g' root.txt | grep -oE 'Release [0-9][A-Za-z0-9._-]*' | sort -u > dirs.txt || true
echo "== carpetas =="; cat dirs.txt; echo "(root.txt: $(wc -c < root.txt) bytes)"
: > report.txt
list_isos() {  # $1 = nombre de carpeta, p.ej. "Release 5.1"
  ENC=$(printf '%s' "$1" | sed 's/ /%20/g')
  { get "$SF/$ENC/"; get "https://sourceforge.net/projects/android-x86/rss?path=/$ENC"; } | sed 's/%20/ /g' \
    | grep -oE '[A-Za-z0-9._()+-]+\.iso' | sort -u | sed "s#^#/$1/#"
}
for V in $VERSIONS; do
  DIRS=$(grep -E "^Release ${V}([^0-9.]|$|[-_])" dirs.txt || true); [ -z "$DIRS" ] && DIRS="Release $V"
  : > isos.txt
  printf '%s\n' "$DIRS" | while read -r D; do [ -n "$D" ] && list_isos "$D" >> isos.txt; done
  echo "-- Android $V: $(wc -l < isos.txt) ISOs"; cat isos.txt
  CANDS=$(grep -viE 'x86_64|eeepc|asus|dell' isos.txt || true)
  [ -z "$CANDS" ] && CANDS=$(grep -v x86_64 isos.txt || true)
  PREF=$(printf '%s\n' "$CANDS" | grep -i generic || true); [ -n "$PREF" ] && CANDS="$PREF"
  P=$(printf '%s\n' "$CANDS" | sed '/^$/d' | sort -V | tail -1)
  if [ -z "$P" ]; then echo "Android $V: NO ENCONTRADA" | tee -a report.txt; continue; fi
  F0=$(basename "$P"); URL="$SF$(printf '%s' "$P" | sed 's/ /%20/g')/download"
  F="$F0"
  echo ">> Android $V: $P"
  ENC=$(printf '%s' "$P" | sed 's/ /%20/g'); OK=0
  for U in "https://downloads.sourceforge.net/project/android-x86$ENC" \
           "$URL" \
           "https://master.dl.sourceforge.net/project/android-x86$ENC" \
           "https://netcologne.dl.sourceforge.net/project/android-x86$ENC" \
           "https://versaweb.dl.sourceforge.net/project/android-x86$ENC" \
           "https://cfhcable.dl.sourceforge.net/project/android-x86$ENC" \
           "https://phoenixnap.dl.sourceforge.net/project/android-x86$ENC" \
           "https://deac-ams.dl.sourceforge.net/project/android-x86$ENC"; do
    CODE=$(curl -sSL --retry 2 -m 2400 -A "$UA" -e "$SF/" -w '%{http_code}' -o "$F" "$U" 2>/dev/null || true)
    echo "   $CODE <- $U"
    if [ "$CODE" = 200 ] && [ "$(stat -c %s "$F")" -gt 50000000 ]; then OK=1; break; fi
    rm -f "$F"
  done
  [ "$OK" = 1 ] || { echo "Android $V: DESCARGA FALLIDA ($P)" | tee -a report.txt; continue; }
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
