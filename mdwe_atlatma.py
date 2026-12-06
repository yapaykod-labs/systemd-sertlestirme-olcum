"""MemoryDenyWriteExecute=yes açıkken çalıştırılabilir bellek almanın iki dolaylı yolu.
Hiçbir şey çalıştırılmaz; yalnızca okunabilir+çalıştırılabilir eşleme istenir."""
import mmap
import os

YOL = "/dev/shm/yk-mdwe-deneme"


def dene(ad, is_):
    try:
        is_()
        print(f"{ad:<22} AÇIK")
    except OSError as hata:
        print(f"{ad:<22} KAPALI  {hata.strerror or hata}")


def anonim_wx():
    mmap.mmap(-1, 4096, prot=mmap.PROT_READ | mmap.PROT_WRITE | mmap.PROT_EXEC).close()


def memfd_rx():
    fd = os.memfd_create("yk-deneme")
    try:
        os.write(fd, b"\x00" * 4096)
        mmap.mmap(fd, 4096, prot=mmap.PROT_READ | mmap.PROT_EXEC, flags=mmap.MAP_SHARED).close()
    finally:
        os.close(fd)


def shm_rx():
    fd = os.open(YOL, os.O_RDWR | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        os.write(fd, b"\x00" * 4096)
        mmap.mmap(fd, 4096, prot=mmap.PROT_READ | mmap.PROT_EXEC, flags=mmap.MAP_SHARED).close()
    finally:
        os.close(fd)
        os.unlink(YOL)


dene("anonim W+X", anonim_wx)
dene("memfd üzerinden R+X", memfd_rx)
dene("/dev/shm üzerinden R+X", shm_rx)
