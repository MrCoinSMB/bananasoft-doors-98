#!/bin/bash
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"
t() { printf '%-4s %s\n' "$(curl -s -o /dev/null -m 40 -L -A "$UA" -w '%{http_code}' "$1")" "$1"; }
for u in https://mirrors.tuna.tsinghua.edu.cn/osdn/android-x86/ https://mirrors.ustc.edu.cn/osdn/android-x86/ \
  https://osdn.net/projects/android-x86/releases/ https://ftp.jaist.ac.jp/pub/osdn.jp/android-x86/ \
  https://mirror.accum.se/mirror/osdn.net/android-x86/ https://mirrors.dotsrc.org/osdn/android-x86/ \
  'https://archive.org/advancedsearch.php?q=android-x86&fl%5B%5D=identifier&rows=50&output=json' \
  https://www.fosshub.com/Android-x86.html https://www.android-x86.org/download https://mirror.fcix.net/ ; do t "$u"; done
echo "--- tuna root"; curl -s -m 60 -L -A "$UA" https://mirrors.tuna.tsinghua.edu.cn/osdn/android-x86/ | grep -oE 'href="[^"]+"' | head -40
echo "--- archive.org"; curl -s -m 60 -A "$UA" "https://archive.org/advancedsearch.php?q=android-x86&fl%5B%5D=identifier&rows=50&output=json" | head -c 1500
