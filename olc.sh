#!/usr/bin/env bash
# Başlatma süresi ve istek gecikmesi: ayarsız birim ile sertleştirilmiş kullanıcı birimi.
# Başlatma süresine systemd-run istemcisi, servis yöneticisiyle iletişim ve sürecin bitişini
# beklemek de dahildir (uçtan uca süre). Yalnızca 127.0.0.1 kullanılır.
set -u
BURA="$(cd "$(dirname "$0")" && pwd)"
KOD="$(cat "$BURA/notkuyrugu.py")"
H=$HOME
P=(-p NoNewPrivileges=yes -p PrivateTmp=yes -p ProtectSystem=strict -p StateDirectory=notkuyrugu
   -p ConfigurationDirectory=notkuyrugu -p ProtectHome=tmpfs -p BindPaths=$H/.local/state/notkuyrugu
   -p BindReadOnlyPaths=$H/.config/notkuyrugu -p PrivateDevices=yes -p ProtectKernelTunables=yes
   -p ProtectKernelModules=yes -p ProtectKernelLogs=yes -p ProtectControlGroups=yes -p ProtectClock=yes
   -p ProtectHostname=yes -p CapabilityBoundingSet= -p RestrictSUIDSGID=yes -p LockPersonality=yes
   -p RestrictRealtime=yes -p RestrictNamespaces=yes -p MemoryDenyWriteExecute=yes
   -p SystemCallFilter=@system-service -p SystemCallArchitectures=native -p SystemCallErrorNumber=EPERM
   -p "RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX" -p UMask=0077 -p PrivateUsers=yes)

olc() {  # 30 başlatma, tekil süreler ms olarak
  for i in $(seq 1 30); do
    s=$(date +%s%N); systemd-run --user --wait -q "$@" /bin/true; e=$(date +%s%N)
    echo $(( (e - s) / 1000 ))
  done
}
ozet() { sort -n | awk '{a[NR]=$1} END{printf "medyan=%.1f ms  p90=%.1f ms  n=%d\n", a[int(NR/2)+1]/1000, a[int(NR*0.9)]/1000, NR}'; }

for tur in 1 2; do
  olc > "/tmp/yk-olc-ayarsiz-$tur.txt";      echo "baslatma tur$tur ayarsız: $(ozet < /tmp/yk-olc-ayarsiz-$tur.txt)"
  olc "${P[@]}" > "/tmp/yk-olc-sert-$tur.txt"; echo "baslatma tur$tur sertleştirilmiş: $(ozet < /tmp/yk-olc-sert-$tur.txt)"
  echo "  tekil (µs) ayarsız: $(tr '\n' ' ' < /tmp/yk-olc-ayarsiz-$tur.txt)"
  echo "  tekil (µs) sertleştirilmiş: $(tr '\n' ' ' < /tmp/yk-olc-sert-$tur.txt)"
done

TUR=${TUR:-5}
for tur in $(seq 1 $TUR); do
  # sıra her turda değişir: tek turlarda önce ayarsız, çift turlarda önce sertleştirilmiş
  if [ $((tur % 2)) -eq 1 ]; then sira="ayarsiz sert"; else sira="sert ayarsiz"; fi
  for ad in $sira; do
    systemctl --user stop yk-olc 2>/dev/null; systemctl --user reset-failed yk-olc 2>/dev/null
    if [ $ad = sert ]; then systemd-run --user -q --unit=yk-olc --collect "${P[@]}" python3 -c "$KOD"
    else systemd-run --user -q --unit=yk-olc --collect python3 -c "$KOD"; fi
    sleep 1.2
    echo "istek tur$tur $ad: $(python3 "$BURA/istek_olc.py" 3000)"
    systemctl --user stop yk-olc
  done
done
