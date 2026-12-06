#!/usr/bin/env bash
# Deneyin oluşturduğu dosyaları siler. Yalnızca .yk-deney işaretli dizinlere dokunur.
set -u
for d in ~/yk-gizli ~/.config/notkuyrugu ~/.local/state/notkuyrugu; do
  if [ -e "$d/.yk-deney" ]; then rm -r -- "$d" && echo "silindi: $d"; fi
done
if [ -f /tmp/yk-baska-servis.txt ] && grep -q "^yk-deney" /tmp/yk-baska-servis.txt; then
  rm -- /tmp/yk-baska-servis.txt && echo "silindi: /tmp/yk-baska-servis.txt"
fi
echo "Not: ~/yk-deneme klasörünü (çıktılar) kendin silebilirsin."
