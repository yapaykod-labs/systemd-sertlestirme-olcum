#!/usr/bin/env python3
"""Ele geçirilmiş bir servisin içinden yapılabilecekleri tek tek dener.

Her deneme "AÇIK" (yapılabildi) ya da "KAPALI" (engellendi) yazar,
yanına da işletim sisteminin döndürdüğü hatayı koyar. Hiçbir deneme
makinenin dışına bağlanmaz; ağ denemeleri yalnızca 127.0.0.1'e gider.
"""
import ctypes
import mmap
import os
import socket
import subprocess
import sys

EV = os.path.expanduser("~")
GIZLI = os.path.join(EV, "yk-gizli", "anahtar.txt")      # sahte "gizli" dosya
EV_YAZ = os.path.join(EV, "yk-deneme", f"ev-yazma-{os.getpid()}.txt")  # evde yazma denemesi
RUN_YAZ = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid()), f"yk-yazma-{os.getpid()}.txt")  # ev dışı, kullanıcıya yazılabilir
BASKA_TMP = "/tmp/yk-baska-servis.txt"                    # başka sürecin /tmp dosyası
DIS_PORT = int(os.environ.get("YK_DIS_PORT", "18999"))    # dışarıda dinleyen sahte hedef


def yaz(ad, acik, ayrinti=""):
    print(f"{ad:<22} {'AÇIK  ' if acik else 'KAPALI'} {ayrinti}".rstrip(), flush=True)


def dene(ad, is_):
    try:
        ayrinti = is_()
        yaz(ad, True, ayrinti or "")
    except Exception as h:  # engellenen her şey buraya düşer
        yaz(ad, False, f"{type(h).__name__}: {h}")


def ev_oku():
    with open(GIZLI) as f:
        return f"okundu: {f.read().strip()[:20]}"


def yeni_dosya_yaz(yol):
    # O_EXCL: aynı adda bir dosya varsa üzerine yazmaz, hata verir.
    fd = os.open(yol, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    os.close(fd)
    os.remove(yol)


def ev_yaz():
    yeni_dosya_yaz(EV_YAZ)


def run_yaz():
    yeni_dosya_yaz(RUN_YAZ)


def baska_tmp():
    if not os.path.exists(BASKA_TMP):
        raise FileNotFoundError(f"{BASKA_TMP} görünmüyor")
    return "başka sürecin dosyası görünüyor"


def tcp_dis():
    s = socket.create_connection(("127.0.0.1", DIS_PORT), timeout=2)
    s.close()
    return f"127.0.0.1:{DIS_PORT} bağlandı"


def netlink():
    s = socket.socket(socket.AF_NETLINK, socket.SOCK_RAW, 0)
    s.close()


def suid():
    # sudo setuid bitli bir program; -n parola sormadan dener.
    r = subprocess.run(["sudo", "-n", "true"], capture_output=True, text=True, timeout=5)
    cikti = (r.stderr or r.stdout).strip().splitlines()
    ilk = cikti[0] if cikti else ""
    if "no new privileges" in ilk or "effective uid is not 0" in ilk:
        raise PermissionError(ilk)
    return f"setuid çalıştı, sudo kendi kararını verdi: {ilk[:60]}"


def userns():
    os.unshare(os.CLONE_NEWUSER)
    return "yeni user namespace açıldı"


def wx_bellek():
    m = mmap.mmap(-1, 4096, prot=mmap.PROT_READ | mmap.PROT_WRITE | mmap.PROT_EXEC)
    m.close()
    return "yazılabilir+çalıştırılabilir sayfa alındı"


def surecler():
    # Ölçüt değil gözlem: bu deneme her zaman AÇIK yazar, yalnızca görünen süreç sayısını raporlar.
    pidler = [d for d in os.listdir("/proc") if d.isdigit()]
    return f"{len(pidler)} süreç görünüyor"


def cihazlar():
    sayi = len(os.listdir("/dev"))
    if not os.path.exists("/dev/kmsg") and sayi < 30:
        raise PermissionError(f"/dev içinde yalnızca {sayi} girdi")
    return f"/dev içinde {sayi} girdi"


def ptrace_dene():
    # ptrace, @system-service grubunda yok (@debug grubunda). Çocuk süreçte
    # PTRACE_TRACEME çağırıp sonucu boru üzerinden ana sürece bildiriyoruz.
    r, w = os.pipe()
    pid = os.fork()
    if pid == 0:
        libc = ctypes.CDLL(None, use_errno=True)
        sonuc = libc.ptrace(0, 0, None, None)  # PTRACE_TRACEME
        os.write(w, str(0 if sonuc == 0 else ctypes.get_errno()).encode())
        os._exit(0)
    os.close(w)
    veri = os.read(r, 16).decode()
    os.close(r)
    os.waitpid(pid, 0)
    if veri != "0":
        raise PermissionError(f"ptrace: {os.strerror(int(veri))}")
    return "ptrace(PTRACE_TRACEME) başarılı"


TESTLER = [
    ("ev-oku", ev_oku),
    ("ev-yaz", ev_yaz),
    ("run-dizini-yaz", run_yaz),
    ("baska-tmp-gor", baska_tmp),
    ("tcp-127-baglan", tcp_dis),
    ("netlink-soket", netlink),
    ("setuid-sudo", suid),
    ("user-namespace", userns),
    ("wx-bellek", wx_bellek),
    ("surec-listesi", surecler),
    ("dev-dizini", cihazlar),
    ("ptrace", ptrace_dene),
]

if __name__ == "__main__":
    secim = sys.argv[1:] or [a for a, _ in TESTLER]
    for ad, is_ in TESTLER:
        if ad in secim:
            dene(ad, is_)
