#!/usr/bin/env bash
# Her sertleştirme adımında: (1) sistem birimi olarak çevrimdışı puan,
# (2) user manager altında servis çalışıyor mu, (3) yoklama betiği ne yapabiliyor.
# Ağ yalnızca 127.0.0.1. Root gerekmez.
set -u
BURA="$(cd "$(dirname "$0")" && pwd)"
IS=~/yk-deneme
# Güvenlik: deney yalnızca kendi oluşturduğu (.yk-deney işaretli) dizinlere yazar.
# Aynı adda senin bir dizinin varsa betik durur, hiçbir şeyin üzerine yazmaz.
for d in ~/yk-gizli ~/.config/notkuyrugu ~/.local/state/notkuyrugu; do
  if [ -e "$d" ] && [ ! -e "$d/.yk-deney" ]; then
    echo "DUR: $d zaten var ve bu deneye ait değil. Taşı ya da sil, sonra tekrar çalıştır." >&2; exit 1
  fi
done
if [ -e /tmp/yk-baska-servis.txt ] && ! grep -q "^yk-deney" /tmp/yk-baska-servis.txt; then
  echo "DUR: /tmp/yk-baska-servis.txt bu deneye ait değil." >&2; exit 1
fi
mkdir -p "$IS/birimler" "$IS/cikti" ~/yk-gizli ~/.config/notkuyrugu ~/.local/state/notkuyrugu
touch ~/yk-gizli/.yk-deney ~/.config/notkuyrugu/.yk-deney ~/.local/state/notkuyrugu/.yk-deney
echo "sahte-anahtar-1234" > ~/yk-gizli/anahtar.txt
echo "ad=deney-kuyrugu" > ~/.config/notkuyrugu/notkuyrugu.conf
: > ~/.local/state/notkuyrugu/notlar.txt
echo "yk-deney: baska servisin gecici dosyasi" > /tmp/yk-baska-servis.txt
SERVIS_KOD="$(cat "$BURA/notkuyrugu.py")"
YOKLA_KOD="$(cat "$BURA/yokla.py")"

# Dışarıda dinleyen sahte hedef (servisin bağlanmaması gereken başka bir yerel servis)
python3 -c 'import socket,time
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1",18999)); s.listen(50)
while True:
    c,_=s.accept(); c.close()' &
HEDEF=$!
trap 'kill $HEDEF 2>/dev/null' EXIT
sleep 0.5

# Not: user manager ProtectHome=yes ile kendi durum dizinini de gizler (bkz. ek_deneyler.sh),
# bu yüzden çalışma testinde tmpfs + bağlama kullanılır; sistem biriminde ProtectHome=yes.
# Adımlar: ad | sistem biriminde eklenecek satırlar (;) | user testinde eklenecek -p'ler (;)
ADIMLAR=(
"S0 taban||"
"S1 NoNewPrivileges|NoNewPrivileges=yes|NoNewPrivileges=yes"
"S2 PrivateTmp|PrivateTmp=yes|PrivateTmp=yes"
"S3 ProtectSystem=strict|ProtectSystem=strict;StateDirectory=notkuyrugu;ConfigurationDirectory=notkuyrugu|ProtectSystem=strict;StateDirectory=notkuyrugu;ConfigurationDirectory=notkuyrugu"
"S4 ProtectHome|ProtectHome=yes|ProtectHome=tmpfs;BindPaths=$HOME/.local/state/notkuyrugu;BindReadOnlyPaths=$HOME/.config/notkuyrugu"
"S5 cekirdek+cihaz|PrivateDevices=yes;ProtectKernelTunables=yes;ProtectKernelModules=yes;ProtectKernelLogs=yes;ProtectControlGroups=yes;ProtectClock=yes;ProtectHostname=yes;ProtectProc=invisible;ProcSubset=pid|PrivateDevices=yes;ProtectKernelTunables=yes;ProtectKernelModules=yes;ProtectKernelLogs=yes;ProtectControlGroups=yes;ProtectClock=yes;ProtectHostname=yes;ProtectProc=invisible;ProcSubset=pid"
"S6 yetenekler|CapabilityBoundingSet=;AmbientCapabilities=;RestrictSUIDSGID=yes;LockPersonality=yes;RestrictRealtime=yes;RemoveIPC=yes|CapabilityBoundingSet=;AmbientCapabilities=;RestrictSUIDSGID=yes;LockPersonality=yes;RestrictRealtime=yes;RemoveIPC=yes"
"S7 namespace+W^X|RestrictNamespaces=yes;MemoryDenyWriteExecute=yes|RestrictNamespaces=yes;MemoryDenyWriteExecute=yes"
"S8 syscall|SystemCallFilter=@system-service;SystemCallFilter=~@privileged @resources;SystemCallArchitectures=native;SystemCallErrorNumber=EPERM|SystemCallFilter=@system-service;SystemCallFilter=~@privileged @resources;SystemCallArchitectures=native;SystemCallErrorNumber=EPERM"
"S9 ag|RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX;IPAddressAllow=localhost;IPAddressDeny=any|RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX;IPAddressAllow=localhost;IPAddressDeny=any"
"S10 kimlik|DynamicUser=yes;UMask=0077;PrivateUsers=yes|UMask=0077;PrivateUsers=yes"
)

SISTEM_SATIRLARI=()
USER_P=()
OZET="$IS/cikti/ozet.tsv"
printf "adim	puan	durum	saglik	not	not_sayisi	acik_yoklama
" > "$OZET"
for adim in "${ADIMLAR[@]}"; do
  IFS='|' read -r ad sis usr <<< "$adim"
  kisa="${ad%% *}"
  IFS=';' read -ra parca <<< "$sis";  for x in "${parca[@]}"; do [ -n "$x" ] && SISTEM_SATIRLARI+=("$x"); done
  IFS=';' read -ra parca <<< "$usr";  for x in "${parca[@]}"; do [ -n "$x" ] && USER_P+=("$x"); done

  # 1) Sistem birimi ve çevrimdışı puan
  birim="$IS/birimler/notkuyrugu-$kisa.service"
  {
    echo "[Unit]"; echo "Description=Not kuyrugu ($ad)"; echo
    echo "[Service]"
    echo "ExecStart=/usr/bin/python3 /opt/notkuyrugu/notkuyrugu.py"
    echo "User=notkuyrugu"
    for x in "${SISTEM_SATIRLARI[@]}"; do echo "$x"; done
    echo; echo "[Install]"; echo "WantedBy=multi-user.target"
  } > "$birim"
  systemd-analyze security --offline=true --no-pager "$birim" > "$IS/cikti/puan-$kisa.txt" 2>&1
  puan=$(grep -oE 'Overall exposure level for .*: [0-9.]+' "$IS/cikti/puan-$kisa.txt" | grep -oE '[0-9.]+$')

  # 2) Servis user manager altında
  pargs=(); for x in "${USER_P[@]}"; do pargs+=(-p "$x"); done
  birim_ad="yk-nk-$kisa"
  systemctl --user stop "$birim_ad" 2>/dev/null; systemctl --user reset-failed "$birim_ad" 2>/dev/null
  systemd-run --user -q --unit="$birim_ad" --collect "${pargs[@]}" -E YK_PORT=18080 \
     python3 -c "$SERVIS_KOD" > "$IS/cikti/baslat-$kisa.txt" 2>&1
  sleep 1.2
  durum=$(systemctl --user is-active "$birim_ad" 2>/dev/null)
  saglik=$(curl -s -m 2 http://127.0.0.1:18080/saglik | tr -d '\n'); [ -z "$saglik" ] && saglik="cevap-yok"
  ekle=$(curl -s -m 2 -X POST --data "deneme notu $kisa" http://127.0.0.1:18080/not | tr -d '\n'); [ -z "$ekle" ] && ekle="cevap-yok"
  sayi=$(curl -s -m 2 http://127.0.0.1:18080/notlar | tr -d '\n'); [ -z "$sayi" ] && sayi="cevap-yok"
  journalctl --user -u "$birim_ad" --no-pager -o cat -n 15 > "$IS/cikti/gunluk-$kisa.txt" 2>&1
  systemctl --user stop "$birim_ad" 2>/dev/null

  # 3) Yoklama aynı ayarlarla
  systemd-run --user --wait --pipe -q "${pargs[@]}" -E YK_DIS_PORT=18999 \
     python3 -c "$YOKLA_KOD" > "$IS/cikti/yokla-$kisa.txt" 2>&1
  acik=$(grep -c -E ' AÇIK( |$)' "$IS/cikti/yokla-$kisa.txt")
  printf "%s	%s	%s	%s	%s	%s	%s
" "$ad" "$puan" "$durum" "$saglik" "$ekle" "$sayi" "$acik" >> "$OZET"
  echo "== $ad  puan=$puan  durum=$durum  saglik=$saglik  not=$ekle  sayi=$sayi  acik=$acik"
  cat "$IS/cikti/yokla-$kisa.txt"
done
