# Atlas Holding — AD Test Lab (Windows Server 2022)

🇬🇧 [English](README.md)

Kurgusal bir holding: **1 holding + 2 firma, 3 lokasyon**, tek AD ormanı `atlas.lab`.

| Firma | Lokasyon | Departmanlar |
|---|---|---|
| Atlas Holding A.Ş. (`HLD`) | İstanbul Merkez | Yönetim, BT, İK, Mali İşler, Hukuk |
| Atlas Teknoloji A.Ş. (`TEK`) | İstanbul Merkez + İzmir Şube | Yazılım, Satış, Pazarlama, Destek, Saha |
| Atlas Makina San. A.Ş. (`MAK`) | Kocaeli Fabrika + İstanbul | Üretim, Kalite, Bakım, Depo, Planlama, İSG, Satış, Satın Alma |

Toplam ~250 hesap (231 çalışan) (müdür/yönetici ilişkileri, unvan, dahili no, sicil no), ~180 bilgisayar nesnesi, yönetici/servis/ayrılan hesaplar.
Tüm adlar, departmanlar ve kişi sayıları [config/lab-config.psd1](config/lab-config.psd1) içinde; değiştir, scriptler ona göre üretir.

## Topoloji

![Lab topolojisi](docs/topology.svg)

<details><summary>Metin hali</summary>

```
                         İnternet
                            │  (UTM Shared Network / NAT)
                       ┌────┴────┐
                       │  RTR01  │  Alpine router + WAN gecikme simülasyonu
                       └────┬────┘
        192.168.10.1 / 192.168.20.1 / 192.168.30.1   (UTM Host Only, tek L2)
     ┌──────────────────────┼──────────────────────┐
 İSTANBUL MERKEZ (IST)   KOCAELİ FABRİKA (KOC)   İZMİR ŞUBE (IZM)
 192.168.10.0/24         192.168.20.0/24         192.168.30.0/24
 IST-DC01  .10           KOC-DC01  .10           IZM-RODC01 .10
 IST-FS01  .20           KOC-PC01  .101          IZM-PC01   .101
 IST-PC01  .101
        └── site link IST-KOC (maliyet 100, 15 dk) ──┘
        └── site link IST-IZM (maliyet 200, 30 dk) ──────────────┘
```

</details>

| VM | Rol | RAM | Not |
|---|---|---|---|
| RTR01 | Router, NAT, WAN gecikmesi | 512 MB | Alpine aarch64, seri konsol `localhost:4555` |
| IST-DC01 | Kök DC, DNS, GC, tüm FSMO | 4 GB | Desktop Experience (GUI araçlar) |
| KOC-DC01 | Ek DC, DNS, GC | 2 GB | Server Core |
| IZM-RODC01 | Salt okunur DC (şube) | 2 GB | Server Core |
| IST-FS01 | Dosya sunucusu | 2 GB | Server Core |
| *-PC01 | Windows 11 istemci | 4 GB | Henüz eklenmedi |

24 GB RAM'de hepsi aynı anda açık olmaz: önce RTR01 + 3 DC (~8.5 GB), istemcileri tek tek aç.

## Kurulum sırası

UTM ile kurulumda scriptler her VM'de otomatik olarak `C:\lab\scripts` içine gelir ([docs/utm-kurulum.md](docs/utm-kurulum.md)). Hepsi yönetici PowerShell'de çalışır.

| # | Nerede | Komut | Süre (yerel hız) |
|---|---|---|---|
| 1 | RTR01 | `sh /mnt/lab/lab/router/setup-router.sh` | 5 dk |
| 2 | IST-DC01 | `.\00-Set-Network.ps1 -Name IST-DC01` → yeniden başlar | 2 dk |
| 3 | IST-DC01 | `.\01-New-Forest.ps1` → yeniden başlar | 10 dk |
| 4 | IST-DC01 | `.\02-Configure-Sites.ps1` | 1 dk |
| 5 | IST-DC01 | `.\03-Build-OU.ps1` | 1 dk |
| 6 | IST-DC01 | `.\04-Create-Users.ps1` | 3 dk |
| 7 | IST-DC01 | `.\05-Create-Groups.ps1` | 1 dk |
| 8 | IST-DC01 | `.\06-Configure-GPO.ps1` | 1 dk |
| 8b | her Windows VM | `.\09-Lab-Performance.ps1` (sadece lab: Defender/Update kapatır) | 2 dk |
| 9 | KOC-DC01 | `.\00-Set-Network.ps1 -Name KOC-DC01` → `.\07-Promote-DC.ps1` | 15 dk |
| 10 | IZM-RODC01 | `.\00-Set-Network.ps1 -Name IZM-RODC01` → `.\07-Promote-DC.ps1` | 15 dk |
| 11 | IST-FS01 | `.\20-Join-Domain.ps1 -Name IST-FS01` → `.\08-FileServer.ps1` | 5 dk |
| 12 | istemciler | `.\20-Join-Domain.ps1 -Name KOC-PC01` | 3 dk |

Süreler x86 emülasyonunda 5–10 kat uzar.
Scriptler tekrar çalıştırılabilir: var olanı atlar.

## Kontrol komutları

```powershell
Get-ADReplicationSite -Filter * | ft Name, Description
repadmin /replsummary
nltest /dsgetdc:atlas.lab        # istemcide: kendi lokasyonundaki DC'yi bulmalı
Get-ADUser -Filter * -SearchBase "OU=AtlasMakina,OU=Atlas,DC=atlas,DC=lab" | measure
Test-NetConnection 192.168.20.10 -TraceRoute   # IST -> KOC, router üzerinden, ~15 ms
```

## Neler gerçekçi

- **Site/subnet/site link**: istemciler kendi lokasyonunun DC'sine gider, replikasyon WAN üzerinden.
- **WAN gecikmesi**: lokasyonlar arası trafik router'dan geçer, gecikme + İzmir hattında %0.1 paket kaybı.
- **RODC**: İzmir şubesi sadece İzmir çalışanlarının parolasını önbelleğe alır.
- **AGDLP**: `GG_` rol grupları → `DL_FS_` izin grupları → NTFS.
- **Tier0**: ayrı `adm.*` yönetici hesapları, yöneticilere 16 karakter PSO.
- **Helpdesk yetki devri**: `GG_BT_Helpdesk` sadece parola sıfırlar / kilit açar.
- **GPO**: giriş uyarısı, ekran kilidi, fabrikada USB yasağı, sunucularda RDP.
- **Kirli veri**: `svc_*` hesapları (parola süresi dolmaz, `svc_sql`'de SPN), 10 devre dışı ayrılan hesap, fabrikada ortak terminaller.
- Firma bazlı **UPN**: `ad.soyad@atlasteknoloji.lab`, `ad.soyad@atlasmakina.lab`.

## Gerçek dünyada bu proje nasıl yürütülür

Keşiften operasyona 8 aşama, her aşamanın lab'daki karşılığı: [docs/gercek-dunya-yaklasimi.md](docs/gercek-dunya-yaklasimi.md)

## Apple Silicon (M4) / UTM

Windows Server 2022'nin ARM sürümü yok; UTM'de x86 emülasyonu ile çalışır (yavaş).
VM'leri oluşturma ve otomatik kurulum: **[docs/utm-kurulum.md](docs/utm-kurulum.md)**.

## Bilinen sınırlar

- Windows 11 istemciler (`*-PC01`) için UTM scripti henüz yok; sunucular bitince eklenecek.
- DHCP yok: UTM Host Only ağında macOS'un kendi DHCP'si var, çakışır. Tüm makineler statik IP.
- AD scriptleri (01–08) henüz gerçek Windows Server üzerinde çalıştırılmadı; Mac'te sözdizimi kontrolünden geçti.
