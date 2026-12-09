#!/usr/bin/env python3
"""Baja ISOs de Android-x86 (1.6 a 5.1) desde archive.org y las empaqueta como AndroidX_YOSSystem.zip"""
import json, os, re, sys, urllib.request, urllib.parse, zipfile, hashlib, shutil

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"}
OUT = os.path.abspath("out"); os.makedirs(OUT, exist_ok=True); os.makedirs("work", exist_ok=True)

# version -> (identificadores de archive.org a probar, patrones de busqueda de respaldo)
SOURCES = {
    "1.6": (["android-x86-1.6"], []),
    "2.2": (["android-x86-2.2-generic", "sjarb_android_2.2r2", "sjarb_android_2.2"], []),
    "2.3": ([], ["sjarb_android_2.3*", "android-x86-2.3*"]),
    "3.2": (["sjarb_android_3.2RC2"], ["sjarb_android_3.2*", "android-x86-3.2*"]),
    "4.0": (["android-x86-4.0-eeepc-20120101-v20250728"], ["sjarb_android_4.0*", "android-x86-4.0*"]),
    "4.3": ([], ["sjarb_android_4.3*", "android-x86-4.3*"]),
    "4.4": (["android-x86-4.4-r5_202208", "sjarb_android_4.4r1", "android-x86-4.4-r3"], []),
    "5.1": (["android-x86-5.1-rc2", "sjarb_android_5.1RC1", "android-x86-5.1-rc0"], []),
}

def get(url, timeout=120):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()

def search(pattern):
    q = urllib.parse.urlencode({"q": "identifier:" + pattern, "fl[]": "identifier", "rows": 20, "output": "json"})
    try:
        return [d["identifier"] for d in json.loads(get("https://archive.org/advancedsearch.php?" + q))["response"]["docs"]]
    except Exception as e:
        print("   busqueda fallo:", pattern, e); return []

def isos_of(ident, v):
    try:
        files = json.loads(get("https://archive.org/metadata/" + urllib.parse.quote(ident)))["files"]
    except Exception as e:
        print("   sin metadatos:", ident, e); return []
    res = []
    for f in files:
        n = f.get("name", "")
        if re.search(r"(^|[-_])" + re.escape(v) + r"(?![0-9])", n) and n.lower().endswith(".iso") and int(f.get("size", 0) or 0) > 50_000_000 and "x86_64" not in n.lower() and "extra" not in n.lower():
            res.append((ident, n, int(f["size"])))
    return res

def is_iso(path):
    with open(path, "rb") as f:
        f.seek(0x8001); return f.read(5) == b"CD001"

def download(ident, name, dest):
    url = "https://archive.org/download/%s/%s" % (urllib.parse.quote(ident), urllib.parse.quote(name))
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=300) as r, open(dest, "wb") as o:
        shutil.copyfileobj(r, o, 1 << 20)

report, ok_any = [], False
for v, (ids, pats) in SOURCES.items():
    print("== Android", v)
    cands = []
    for i in ids: cands += isos_of(i, v)
    if not cands:
        for p in pats:
            for i in search(p): cands += isos_of(i, v)
            if cands: break
    # preferir "generic", luego la ISO mas grande-nombre
    def rank(c):
        n = c[1].lower()
        return next((k for k, w in enumerate(("generic", "eeepc", "asus_laptop")) if w in n), 9)
    cands = sorted(dict.fromkeys(cands), key=lambda c: c[1], reverse=True)   # nombre mas reciente primero
    cands.sort(key=rank)                                                     # y, a igualdad, generic/eeepc primero
    for c in cands: print("   candidata:", c)
    done = False
    for ident, name, size in cands:
        dest = os.path.join("work", os.path.basename(name))
        try:
            print("   bajando", ident, name, size)
            download(ident, name, dest)
            if os.path.getsize(dest) < 50_000_000 or not is_iso(dest):
                print("   no es una ISO valida"); os.remove(dest); continue
        except Exception as e:
            print("   fallo:", e); 
            if os.path.exists(dest): os.remove(dest)
            continue
        folder = "Android%sOSSystem" % v.replace(".", "_")
        zpath = os.path.join(OUT, folder + ".zip")
        with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=1) as z:
            z.write(dest, folder + "/" + os.path.basename(name))
            z.writestr(folder + "/LEEME.txt",
                "Android-x86 %s (%s)\nFuente: archive.org/details/%s\nProyecto: https://www.android-x86.org (GPL/Apache, sin apps de Google)\n"
                "Uso: ./android-emu.sh %s.zip   (Termux o Linux con QEMU)\nNo hacen falta drivers: QEMU emula video std, red e1000 y tablet USB.\n"
                % (v, name, ident, folder))
        os.remove(dest)
        report.append("Android %s: OK  %s.zip (%d bytes) [%s / %s]" % (v, folder, os.path.getsize(zpath), ident, name))
        done = ok_any = True; break
    if not done: report.append("Android %s: NO DISPONIBLE" % v)
    print(report[-1])

with open(os.path.join(OUT, "informe.txt"), "w") as f: f.write("\n".join(report) + "\n")
with open(os.path.join(OUT, "sha256sums.txt"), "w") as f:
    for n in sorted(os.listdir(OUT)):
        if n.endswith(".zip"):
            h = hashlib.sha256()
            with open(os.path.join(OUT, n), "rb") as z:
                for b in iter(lambda: z.read(1 << 20), b""): h.update(b)
            f.write("%s  %s\n" % (h.hexdigest(), n))
print("\n".join(report))
sys.exit(0 if ok_any else 1)
