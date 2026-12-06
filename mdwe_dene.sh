#!/usr/bin/env bash
# MDWE atlatma yolları: son birimin kullanıcı servisi karşılığı, sonra iki ek satırla.
set -u
BURA="$(cd "$(dirname "$0")" && pwd)"
KOD="$(cat "$BURA/mdwe_atlatma.py")"
SERVIS="$(cat "$BURA/notkuyrugu.py")"
H=$HOME
P=(-p NoNewPrivileges=yes -p PrivateTmp=yes -p ProtectSystem=strict -p StateDirectory=notkuyrugu
   -p ConfigurationDirectory=notkuyrugu -p ProtectHome=tmpfs -p BindPaths=$H/.local/state/notkuyrugu
   -p BindReadOnlyPaths=$H/.config/notkuyrugu -p PrivateDevices=yes -p ProtectKernelTunables=yes
   -p ProtectKernelModules=yes -p ProtectKernelLogs=yes -p ProtectControlGroups=yes -p ProtectClock=yes
   -p ProtectHostname=yes -p CapabilityBoundingSet= -p RestrictSUIDSGID=yes -p LockPersonality=yes
   -p RestrictRealtime=yes -p RestrictNamespaces=yes -p MemoryDenyWriteExecute=yes
   -p SystemCallFilter=@system-service -p "SystemCallFilter=~@privileged @resources"
   -p SystemCallArchitectures=native -p SystemCallErrorNumber=EPERM
   -p "RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX" -p UMask=0077 -p PrivateUsers=yes)
EK=(-p "SystemCallFilter=~memfd_create" -p "InaccessiblePaths=-/dev/shm")
echo "--- son birimin ayarları"
systemd-run --user --wait --pipe -q "${P[@]}" python3 -c "$KOD"
echo "--- + SystemCallFilter=~memfd_create + InaccessiblePaths=-/dev/shm"
systemd-run --user --wait --pipe -q "${P[@]}" "${EK[@]}" python3 -c "$KOD"
echo "--- servis bu iki satırla çalışıyor mu?"
systemctl --user stop yk-mdwe 2>/dev/null; systemctl --user reset-failed yk-mdwe 2>/dev/null
systemd-run --user -q --unit=yk-mdwe --collect "${P[@]}" "${EK[@]}" -E YK_PORT=18080 python3 -c "$SERVIS"
sleep 1.2
curl -s -m 2 http://127.0.0.1:18080/saglik
curl -s -m 2 -X POST --data "mdwe denemesi" http://127.0.0.1:18080/not
systemctl --user stop yk-mdwe
