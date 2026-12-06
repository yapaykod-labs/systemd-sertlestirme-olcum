#!/usr/bin/env bash
# Puanın göstermediği ya da yanlış gösterdiği durumlar. Önce adimlar.sh çalışmış olmalı.
set -u
BURA="$(cd "$(dirname "$0")" && pwd)"
IS=~/yk-deneme
C="$IS/cikti/ek"
mkdir -p "$C"
SERVIS_KOD="$(cat "$BURA/notkuyrugu.py")"
YOKLA_KOD="$(cat "$BURA/yokla.py")"
S10="$IS/birimler/notkuyrugu-S10.service"

puan() { systemd-analyze security --offline=true --no-pager "$1" 2>&1 | grep -oE 'Overall exposure level for .*: [0-9.]+ [A-Z]+' | sed 's/.*: //'; }

echo "### 1) Çevrimdışı puan oyunları (S10 birimi üzerinde tek değişiklik)" | tee "$C/puan-oyunlari.txt"
N=0
cesit() {  # ad, sed ifadesi
  N=$((N+1)); local f="$IS/birimler/notkuyrugu-x$N.service"
  sed "$2" "$S10" > "$f"
  printf "%-38s %s\n" "$1" "$(puan "$f")" | tee -a "$C/puan-oyunlari.txt"
}
printf "%-38s %s\n" "S10 (temel)" "$(puan "$S10")" | tee -a "$C/puan-oyunlari.txt"
cesit "ReadWritePaths=/ eklendi" '/^ProtectSystem=strict/a ReadWritePaths=/'
cesit "BindPaths=/etc/shadow eklendi" '/^ProtectSystem=strict/a BindPaths=/etc/shadow'
cesit "PrivateNetwork=yes eklendi" '/^IPAddressDeny=any/a PrivateNetwork=yes'
cesit "User ve DynamicUser silindi (root)" '/^User=/d;/^DynamicUser=/d'
cesit "CapabilityBoundingSet=CAP_SYS_ADMIN" 's/^CapabilityBoundingSet=$/CapabilityBoundingSet=CAP_SYS_ADMIN/'
cesit "ExecStart bash -c ile" 's#^ExecStart=.*#ExecStart=/bin/bash -c "exec /usr/bin/python3 /opt/notkuyrugu/notkuyrugu.py"#'
cesit "ExecStartPre=+ (root) eklendi" '/^ExecStart=/i ExecStartPre=+/opt/notkuyrugu/hazirla.sh'
sed '/^User=/d' "$IS/birimler/notkuyrugu-S0.service" > "$IS/birimler/notkuyrugu-x-root0.service"
printf "%-38s %s
" "S0 biriminden User silindi (root)" "$(puan "$IS/birimler/notkuyrugu-x-root0.service")" | tee -a "$C/puan-oyunlari.txt"

echo "### 2) user manager: ProtectHome=yes kendi durum dizinini de gizler" | tee "$C/protecthome-yes.txt"
systemd-run --user --wait --pipe -q -p ProtectHome=yes -p StateDirectory=notkuyrugu \
  bash -c 'echo "STATE_DIRECTORY=$STATE_DIRECTORY"; touch "$STATE_DIRECTORY/deneme" 2>&1; ls -ld "$HOME" 2>&1' 2>&1 | tee -a "$C/protecthome-yes.txt"

echo "### 3) user manager: IPAddressDeny=any ve ProtectProc=invisible" | tee "$C/user-etkisiz.txt"
python3 -c 'import socket,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1",18999)); s.listen(5); time.sleep(6)' &
sleep 0.5
printf "IPAddressDeny=any       : " | tee -a "$C/user-etkisiz.txt"
systemd-run --user --wait --pipe -q -p IPAddressDeny=any -E YK_DIS_PORT=18999 python3 -c "$YOKLA_KOD" tcp-127-baglan 2>&1 | tee -a "$C/user-etkisiz.txt"
printf "PrivateNetwork=yes      : " | tee -a "$C/user-etkisiz.txt"
systemd-run --user --wait --pipe -q -p PrivateNetwork=yes -E YK_DIS_PORT=18999 python3 -c "$YOKLA_KOD" tcp-127-baglan 2>&1 | tee -a "$C/user-etkisiz.txt"
printf "ProtectProc=invisible   : " | tee -a "$C/user-etkisiz.txt"
systemd-run --user --wait --pipe -q -p ProtectProc=invisible python3 -c "$YOKLA_KOD" surec-listesi 2>&1 | tee -a "$C/user-etkisiz.txt"
printf "ayarsız                 : " | tee -a "$C/user-etkisiz.txt"
systemd-run --user --wait --pipe -q python3 -c "$YOKLA_KOD" surec-listesi 2>&1 | tee -a "$C/user-etkisiz.txt"
wait

echo "### 4) PrivateNetwork=yes servisi dışarıdan erişilemez yapar" | tee "$C/privatenetwork.txt"
systemctl --user stop yk-nk-ag 2>/dev/null; systemctl --user reset-failed yk-nk-ag 2>/dev/null
systemd-run --user -q --unit=yk-nk-ag --collect -p PrivateNetwork=yes -E YK_PORT=18080 python3 -c "$SERVIS_KOD"
sleep 1.2
echo "durum: $(systemctl --user is-active yk-nk-ag)" | tee -a "$C/privatenetwork.txt"
curl -sS -m 2 http://127.0.0.1:18080/saglik 2>&1 | tee -a "$C/privatenetwork.txt"
systemctl --user stop yk-nk-ag

echo "### 5) SystemCallFilter: SystemCallErrorNumber verilmezse çağrıyı yapan süreç öldürülür" | tee "$C/sigsys.txt"
PT='import ctypes, os, signal
pid = os.fork()
if pid == 0:
    ctypes.CDLL(None).ptrace(0, 0, None, None)  # PTRACE_TRACEME
    os._exit(0)
_, durum = os.waitpid(pid, 0)
if os.WIFSIGNALED(durum):
    print("çocuk süreç sinyalle öldü:", signal.Signals(os.WTERMSIG(durum)).name)
else:
    print("çocuk süreç normal bitti, çıkış kodu", os.WEXITSTATUS(durum))'
printf "filtre yok                       : " | tee -a "$C/sigsys.txt"
systemd-run --user --wait --pipe -q python3 -c "$PT" 2>&1 | tee -a "$C/sigsys.txt"
printf "SystemCallFilter=@system-service : " | tee -a "$C/sigsys.txt"
systemd-run --user --wait --pipe -q -p SystemCallFilter=@system-service python3 -c "$PT" 2>&1 | tee -a "$C/sigsys.txt"
printf "+ SystemCallErrorNumber=EPERM    : " | tee -a "$C/sigsys.txt"
systemd-run --user --wait --pipe -q -p SystemCallFilter=@system-service -p SystemCallErrorNumber=EPERM   python3 -c "$YOKLA_KOD" ptrace 2>&1 | tee -a "$C/sigsys.txt"

echo "### 6) MemoryDenyWriteExecute ve ctypes geri çağırması" | tee "$C/mdwe.txt"
GERI='import ctypes
libc = ctypes.CDLL(None)
KARS = ctypes.CFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
def kars(a, b):
    x = ctypes.cast(a, ctypes.POINTER(ctypes.c_int))[0]; y = ctypes.cast(b, ctypes.POINTER(ctypes.c_int))[0]
    return (x > y) - (x < y)
dizi = (ctypes.c_int * 5)(5, 3, 9, 1, 7)
libc.qsort(dizi, 5, ctypes.sizeof(ctypes.c_int), KARS(kars))
print("qsort geri çağırma ile:", list(dizi))'
printf "ayarsız   : " | tee -a "$C/mdwe.txt"
systemd-run --user --wait --pipe -q python3 -c "$GERI" 2>&1 | tail -1 | tee -a "$C/mdwe.txt"
printf "MDWE=yes  : " | tee -a "$C/mdwe.txt"
systemd-run --user --wait --pipe -q -p MemoryDenyWriteExecute=yes python3 -c "$GERI" 2>&1 | tail -1 | tee -a "$C/mdwe.txt"

if command -v node >/dev/null; then
  printf "node ayarsız   : " | tee -a "$C/mdwe.txt"
  systemd-run --user --wait --pipe -q node -e 'console.log("node çalıştı", process.version)' 2>&1 | tail -1 | tee -a "$C/mdwe.txt"
  printf "node MDWE=yes  : " | tee -a "$C/mdwe.txt"
  systemd-run --user --wait --pipe -q -p MemoryDenyWriteExecute=yes node -e 'console.log("node çalıştı", process.version)' 2>&1 | tail -3 | tr '
' ' ' | tee -a "$C/mdwe.txt"; echo | tee -a "$C/mdwe.txt"
fi

echo "### 7) S10 biriminde puanı hâlâ düşüren maddeler" | tee "$C/s10-kalan.txt"
systemd-analyze security --offline=true --no-pager "$S10" 2>&1 | grep -E '^✗' | tee -a "$C/s10-kalan.txt"
