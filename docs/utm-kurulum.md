# UTM'de kurulum (Apple Silicon)

Windows Server VM'leri x86 **emülasyonu** ile çalışır, yani yavaştır: kurulum VM başına 30–90 dk.
Router (Alpine ARM) yerel hızda çalışır.

## 1. ISO'ları indir (~5 GB, `~/Downloads` içine)

| ISO | Nereden |
|---|---|
| Windows Server 2022 Evaluation (x64, English, ISO) | microsoft.com/evalcenter → Windows Server 2022. 180 gün geçerli. |
| Alpine Linux **Virtual**, **aarch64** | alpinelinux.org/downloads → "Virtual" satırı, aarch64 |

Microsoft her bağlantıyı ~0,35 MB/s ile sınırlıyor. [`tools/download-iso.sh`](../tools/download-iso.sh) dosyayı 16 paralel parça halinde indirir: ~5 saat yerine ~15 dk.

## 2. VM'leri oluştur

```bash
./utm/create-vms.sh
```

İlk çalıştırmada macOS "Terminal UTM'i kontrol etmek istiyor" diye sorar: **İzin Ver**.
5 VM oluşur, hiçbiri başlamaz:

| VM | Mimari | RAM | Disk | Ağ |
|---|---|---|---|---|
| RTR01 | ARM (yerel) | 512 MB | 2 GB | Shared (internet) + Host Only (lab) |
| IST-DC01 | x86 emülasyon | 4 GB | 60 GB | Host Only, e1000e |
| KOC-DC01 / IZM-RODC01 / IST-FS01 | x86 emülasyon | 2 GB | 40 GB | Host Only, e1000e |

Her Windows VM'e iki CD takılıdır: Server ISO + o VM'e özel `LAB_<ad>.iso` (otomatik kurulum dosyası + scriptler).

### Windows VM'leri için hız ayarı (önemli)

UTM, x86 emülasyonunda varsayılan olarak **tüm sanal çekirdekleri Mac'in tek bir çekirdeğinde** çalıştırır (`-accel tcg`, `thread=multi` yok). Bu ayar script ile değiştirilemiyor, her Windows VM için bir kez elle yap (VM kapalıyken):

UTM → VM'e sağ tık → **Edit** → **QEMU** → **Force Multicore** ✔ → Save

Kurulum bittikten sonra VM içinde `.\09-Lab-Performance.ps1` çalıştır (Defender'ı kaldırır, Windows Update'i kapatır; **sadece lab için**).

## 3. Router (RTR01) — 10 dk

RTR01'in seri konsolu Mac'te `localhost:4555` portunda (UTM penceresine ek olarak).

**Elle yapmak istemezsen:** Bu lab'da router seri konsol üzerinden tamamen otomatik kuruldu: [`tools/serial.py`](../tools/serial.py) ile `root` girişi, [`router/alpine-answers`](../router/alpine-answers) dosyasıyla `ERASE_DISKS=/dev/vda setup-alpine -e -f /tmp/answers`, ardından ISO'yu çıkarıp `setup-router.sh`.

Elle kurulum:

1. RTR01'i başlat, `root` ile gir (parola yok)
2. `setup-alpine` çalıştır. Alpine açılışta US klavye kullanır: tire (-) için Türkçe klavyede `*` tuşuna bas. Cevaplar: klavye `tr`/`tr`, hostname `rtr01`, eth0 `dhcp`, sonra `done`, root parolası belirle, disk `vda` → `sys`
3. `poweroff`. UTM'de Alpine ISO'yu çıkar (CD → Clear), tekrar başlat
4. Lab CD'sini bağla ve scripti çalıştır:
   ```sh
   mkdir -p /mnt/lab && mount -t iso9660 /dev/sr1 /mnt/lab && sh /mnt/lab/lab/router/setup-router.sh
   ```
   (`/dev/sr1` yoksa `blkid` ile `LAB_RTR01` etiketli aygıtı bul.)

## 4. Windows sunucular — otomatik

1. VM'i başlat. Kurulum kendiliğinden başlar, diski böler, Windows'u kurar (dokunma)
2. En sonda **Administrator parolası** sorar: belirle
3. Gir. Scriptler `C:\lab\scripts` içinde hazır
4. Yönetici PowerShell: `cd C:\lab\scripts` → [README.tr.md](../README.tr.md)'deki sırayla devam et (`.\00-Set-Network.ps1 -Name IST-DC01` ...)

Server Core'da (KOC/IZM/FS) açılışta komut satırı gelir: `powershell` yaz, sonra aynı adımlar.

Önerilen sıra: **RTR01 → IST-DC01** (scriptler 00–06 bitene kadar) **→ KOC-DC01 → IZM-RODC01 → IST-FS01**.
Aynı anda 2'den fazla x86 VM kurma: emülasyon CPU'yu doldurur.

## 5. İlk test

IST-DC01'de:
```powershell
ping 192.168.10.1      # router
ping 1.1.1.1           # internet (router NAT üzerinden)
```

## Sorun çıkarsa

| Belirti | Çözüm |
|---|---|
| VM penceresi siyah | VM'de ekran kartı yok: UTM → VM ayarları → Display ekle (x86: VGA, ARM: virtio-ramfb) |
| Kurulum CD'den açılmıyor | UTM → VM ayarları → Drives: Server ISO'nun en üstte olduğunu kontrol et |
| Kurulum disk seçimi soruyor | `LAB_*.iso` takılı değil ya da okunmadı: VM'i kapat, CD'yi kontrol et |
| Windows'ta ağ kartı yok | VM ayarları → Network → Hardware: `e1000e` yerine `rtl8139` dene |
| 192.168.x lab adresleri birbirine ping atamıyor | RTR01 açık mı? `ip -4 addr show eth1` üç adres göstermeli |
| Çok yavaş | Normal (emülasyon). Kurulum bitince her VM'in durumunu snapshot'la, hata olursa geri dön |
