import mmap
import os
import shutil
import subprocess


class Denenemedi(Exception):
    pass


def dene(ad, is_):
    try:
        print(f"{ad:<12} AÇIK    {is_() or ''}")
    except Denenemedi as neden:
        print(f"{ad:<12} DENENEMEDİ  {neden}")
    except OSError as hata:
        neden = hata.strerror or str(hata).splitlines()[0]
        print(f"{ad:<12} KAPALI  {type(hata).__name__}: {neden}")


def ev_oku():
    with open(os.path.expanduser("~/yk-gizli/anahtar.txt")) as f:
        return "okundu: " + f.read().strip()


def setuid():
    if shutil.which("sudo") is None:
        raise Denenemedi("sudo kurulu değil")
    r = subprocess.run(["sudo", "-n", "true"], capture_output=True, text=True)
    satirlar = (r.stderr or r.stdout).strip().splitlines()
    satir = satirlar[0] if satirlar else f"çıkış kodu {r.returncode}"
    if "no new privileges" in satir:
        raise PermissionError(satir)
    return "sudo çalıştı: " + satir


def wx_bellek():
    m = mmap.mmap(-1, 4096, prot=mmap.PROT_READ | mmap.PROT_WRITE | mmap.PROT_EXEC)
    m.close()
    return "W+X sayfa alındı"


for ad, is_ in [("ev-oku", ev_oku), ("setuid", setuid), ("wx-bellek", wx_bellek)]:
    dene(ad, is_)
