# systemd servis sertleştirme ölçümü

Küçük bir HTTP servisini on değişiklikle, başlangıç dahil 11 aşamada sertleştirip her aşamada üç şeye baktık: `systemd-analyze security --offline` puanı, servisin hâlâ çalışıp çalışmadığı ve servisin içinden çalışan 12 denemelik bir "ele geçirilmiş süreç" yoklamasının neleri hâlâ yapabildiği. Ayrıca puanın yanıldığı tek satırlık değişiklikleri, `MemoryDenyWriteExecute` atlatmasını ve sandbox'ın başlatma/istek süresine etkisini ölçtük. Ölçümlerin anlatımı ve yorumları YapayKod'daki makalede:
Makale: https://yapaykod.com/t/78

Bu depo, makaledeki her sayıyı ve her çıktıyı kendi Linux makinende yeniden üretebilmen için var.

## Sonuçlar

| Aşama | Eklenen | Puan | Etiket | Servis çalışıyor | Açık yoklama (12) |
|---|---|---|---|---|---|
| 0 | başlangıç (`User=`) | 9.0 | UNSAFE | evet | 12 |
| 1 | NoNewPrivileges | 8.8 | EXPOSED | evet | 11 |
| 2 | PrivateTmp | 8.7 | EXPOSED | evet | 10 |
| 3 | ProtectSystem=strict + dizinler | 8.5 | EXPOSED | evet | 10 |
| 4 | ProtectHome | 8.3 | EXPOSED | evet | 7 |
| 5 | çekirdek ve cihaz korumaları | 6.3 | MEDIUM | evet | 6 |
| 6 | yetenekler ve kilitler | 4.2 | OK | evet | 6 |
| 7 | namespace + W^X | 3.4 | OK | evet | 4 |
| 8 | sistem çağrısı filtresi | 1.7 | OK | evet | 3 |
| 9 | ağ aileleri ve IP izinleri | 1.1 | OK | evet | 2 |
| 10 | DynamicUser, UMask, PrivateUsers | 0.9 | SAFE | evet | 2 |

Ham sonuçlar: `sonuclar/ozet.tsv`, her aşamanın puan dökümü `sonuclar/puan-S*.txt`, yoklama çıktısı `sonuclar/yokla-S*.txt`, birim dosyaları `birimler/`.

## Nasıl ölçüldü (önemli)

- **Puan**, birim dosyası bir sistem servisi gibi yazılıp (`User=`, `/opt` altında program) `systemd-analyze security --offline=true` ile alındı. Birim kurulmadı.
- **Çalışma ve yoklama testleri** root gerektirmemesi için aynı ayarlarla `systemd-run --user` altında, oturum kullanıcısıyla yapıldı. Servis kodu `python3 -c` ile verildi.
- Kullanıcı servisinde uygulanmayan ayarlar: `ProtectProc=`, `ProcSubset=`, `ProtectControlGroups=`, `RemoveIPC=`, `DynamicUser=`. `IPAddressDeny=` bu ortamda uyarı vermeden etkisiz kaldı. 4. aşamada kullanıcı testi `ProtectHome=tmpfs` ve iki bağlama ile yapıldı (kullanıcı servisinde `ProtectHome=yes` servisin kendi durum dizinini de gizliyor; bkz. `sonuclar/ek/protecthome-yes.txt`).
- Deney servisi (`notkuyrugu.py`) bilerek basit bir oyuncak: gövde doğrulaması, eşzamanlılık sınırı ve dosya boyutu sınırı yok. Üretim için örnek değil.

## Dosyalar

| Dosya | Ne yapar |
|---|---|
| `notkuyrugu.py` | Deney servisi: yalnızca 127.0.0.1:18080, `/saglik`, `/not`, `/notlar` |
| `yokla.py` | 12 denemelik yoklama (ev dizini, `/tmp`, setuid, namespace, W+X bellek, ptrace, netlink, 127.0.0.1 bağlantısı…) |
| `mini_yokla.py` | Makaledeki üç denemelik küçük sürüm |
| `adimlar.sh` | 11 aşamanın puanı, çalışma testi ve yoklaması; `sonuclar/ozet.tsv` |
| `ek_deneyler.sh` | Puan oyunları, ProtectHome tuzağı, kullanıcı servisinde etkisiz ayarlar, PrivateNetwork, SIGSYS/EPERM, MDWE ve Node.js |
| `mdwe_atlatma.py`, `mdwe_dene.sh` | `memfd_create` ve `/dev/shm` üzerinden çalıştırılabilir bellek; iki ek satırla kapanması |
| `olc.sh`, `istek_olc.py` | Başlatma süresi (2 tur × 30) ve istek gecikmesi (5 tur × 3000, sıra her turda değişir); ilk çalıştırma `sonuclar/olc_cikti.txt`, depo klasöründen tekrar `sonuclar/depodan_tekrar.txt` |
| `temizle.sh` | Deneyin oluşturduğu dosyaları siler (yalnızca `.yk-deney` işaretli dizinler) |

## Çalıştırma

Gerekenler: systemd 250 veya üstü (kullanıcı oturumuyla), Python 3, `curl`. Python için ek paket gerekmez, yalnızca standart kütüphane. Root gerekmez, hiçbir sistem ayarı değiştirilmez, ağ yalnızca 127.0.0.1.

```bash
bash adimlar.sh        # yaklaşık 1 dakika
bash ek_deneyler.sh
bash mdwe_dene.sh
bash olc.sh            # birkaç dakika
bash temizle.sh        # bitince
```

Betikler `~/yk-gizli`, `~/.config/notkuyrugu`, `~/.local/state/notkuyrugu` ve `/tmp/yk-baska-servis.txt` oluşturur. Bu adlarda senin bir dosyan varsa betik durur, üzerine yazmaz. Çıktılar `~/yk-deneme/` altına yazılır. 18080 ve 18999 portları boş olmalı.

`sonuclar/` klasöründeki dosyalar bizim çalıştırmamızın çıktıları; ev dizini yolu `/home/<kullanici>` olarak kısaltıldı. Süreler ve süreç sayıları makineye göre değişir.

## Ölçüm ortamı

- Windows 11 üzerinde WSL2, Ubuntu 26.04.1 LTS, çekirdek 6.18.58.1-microsoft-standard-WSL2
- systemd 259 (259.9-0ubuntu0.1), PID 1
- Python 3.14.4, Node.js v24.22.1 (yalnızca MDWE denemesi için)
- 32 mantıksal çekirdek

## Sınırlar

- Tek makine, WSL. WSL çekirdeğinde AppArmor kapalı; ayrıcalıksız user namespace'i kısıtlayan Ubuntu kurulumlarında kullanıcı servisi sonuçları farklı çıkabilir.
- Sistem servisi olarak hiçbir birim çalıştırılmadı; sistem servisine özgü davranışlar (IP süzgeci, ProtectProc, DynamicUser) yalnızca belgeye dayanıyor.
- Puan oyunları tablosundaki satırların çoğu yalnızca puanlandı, çalıştırılmadı (PrivateNetwork ve MDWE satırları çalıştırıldı).
- İstek gecikmesinde turlar arası oynama, sertleştirilmiş ve ayarsız servis arasındaki farktan büyük çıktı.

## Lisans

MIT, bkz. `LICENSE`.
