#!/bin/bash
UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"
echo "--- dotsrc"; curl -s -m 60 -L -A "$UA" -w '\nFINAL %{url_effective} %{http_code}\n' https://mirrors.dotsrc.org/osdn/android-x86/ | grep -E 'href=|FINAL' | head -40
echo "--- archive ids"
for q in 'identifier:android-x86*' 'title:(android-x86) AND mediatype:software' 'android-x86 iso lollipop' 'android-x86 4.4 iso' 'android-x86 2.2 froyo' 'android x86 honeycomb 3.2'; do
  echo "# $q"; curl -s -m 60 -A "$UA" -G --data-urlencode "q=$q" -d 'fl[]=identifier' -d 'fl[]=title' -d rows=15 -d output=json https://archive.org/advancedsearch.php | grep -oE '"(identifier|title)":"[^"]*"' | paste - - | head -15
done
