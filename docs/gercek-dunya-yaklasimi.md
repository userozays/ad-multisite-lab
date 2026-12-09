# Gerçek bir şirkette bu yapı nasıl kurulur

Gerçek projede işin yaklaşık %70'i kurulumdan **önce** yapılır: keşif ve tasarım. Kurulumun kendisi bu lab'daki scriptlere çok benzer.

## Aşama 1 — Keşif (1–2 hafta)

1. **Organizasyon:** Kaç firma, kaç lokasyon, kaç kişi var? Kim kime bağlı? Bu bilgi İK'dan alınır.
2. **Lokasyonlar arası hat:** Hangi hat var (MPLS, SD-WAN, VPN)? Hızı ne? Kesilirse şube çalışmaya devam etmeli mi?
3. **Uygulamalar:** ERP, MES, dosya paylaşımları, yazıcılar. Hangisi AD'ye bağlanacak?
4. **Güvenlik ve uyum:** KVKK, ISO 27001, denetim gereksinimleri.
5. **Mevcut durum:** Halihazırda bir domain var mı? Workgroup mu? Göç mü yapılacak, sıfırdan kurulum mu?

**Lab'da karşılığı:** [`config/lab-config.psd1`](../config/lab-config.psd1)

## Aşama 2 — Tasarım (1–2 hafta)

Bu aşamadaki kararlar sonradan değiştirmesi en pahalı olanlardır.

| Karar | Gerçek dünyada | Lab'da |
|---|---|---|
| Domain adı | Şirketin sahip olduğu alan adının bir alt alanı: `ad.sirket.com.tr` | `atlas.lab` |
| Orman yapısı | Holdinglerde genelde tek orman, tek domain; firmalar OU ile ayrılır | Aynı |
| IP planı | Lokasyon başına ayrı blok, büyümeye pay bırakılır | 192.168.10/20/30 |
| Site tasarımı | Her fiziksel lokasyon bir site, hat hızına göre maliyet | 3 site, maliyet 100/200 |
| Şube DC'si | Fiziksel güvenlik zayıfsa RODC, sağlamsa tam DC | Kocaeli tam DC, İzmir RODC |
| İsimlendirme | Sunucu, bilgisayar, kullanıcı ve grup adlandırma standardı yazılı hale getirilir | `IST-DC01`, `GG_`/`DL_` önekleri |
| Yönetim modeli | Tier 0/1/2 ayrımı, ayrı yönetici hesapları | `adm.*` hesapları, Tier0 OU |

**Çıktı:** Yöneticinin onayladığı bir tasarım dokümanı. Onay alınmadan kuruluma geçilmez.

## Aşama 3 — Altyapı hazırlığı

1. **WAN ve firewall:** Lokasyonlar arası hatlar devreye alınır. AD'nin kullandığı portlar açılır: DNS 53, Kerberos 88, RPC 135 + 49152–65535, LDAP 389/636, SMB 445, GC 3268.
2. **Sunucu donanımı ya da sanallaştırma:** Merkezde genelde Hyper-V/VMware kümesi bulunur.
3. **Zaman senkronu:** Kerberos, makineler arasında 5 dakikadan fazla saat farkı olursa çalışmaz. PDC rolündeki DC dış bir NTP kaynağına bağlanır.

**Lab'da karşılığı:** RTR01 ve [`router/setup-router.sh`](../router/setup-router.sh)

## Aşama 4 — Merkez DC'ler

1. Önce ilk DC kurulup orman oluşturulur (`01-New-Forest.ps1`).
2. Merkeze **mutlaka ikinci bir DC** eklenir. Tek DC'si olan bir domain, o sunucu bozulduğunda tamamen durur. Lab'da RAM kısıtı yüzünden merkezde tek DC var.
3. Site, subnet, DNS ters bölgeleri ve forwarder'lar ayarlanır (`02`).
4. **Yedekleme ilk günden başlar:** DC'lerin system state yedeği alınır. AD geri dönüşüm kutusu açılır.

## Aşama 5 — Yapı: OU, grup, GPO

1. OU ağacı kurulur (`03`). Kural şu: OU'lar GPO'ları ve yetki devrini kolaylaştıracak şekilde kurulur, organizasyon şemasını birebir kopyalamak için değil.
2. Gruplar AGDLP modeliyle oluşturulur (`05`). İzinler hiçbir zaman doğrudan kullanıcıya verilmez.
3. GPO'lar **önce test OU'sunda** denenir, sonra yaygınlaştırılır (`06`).
4. Helpdesk'e yetki devri yapılır. Helpdesk Domain Admin **olmaz**.

## Aşama 6 — Şubeler

1. Şube DC'leri kurulur (`07`). Replikasyonun gerçekten çalıştığı kontrol edilir: `repadmin /replsummary`.
2. Şube istemcilerinin kendi lokasyonundaki DC'yi bulduğu test edilir: `nltest /dsgetdc`.
3. Hat kesintisi simüle edilir: şube merkeze ulaşamazken kullanıcılar oturum açabiliyor mu?

## Aşama 7 — Kullanıcı ve makine geçişi

1. Kullanıcılar İK listesinden **toplu olarak** oluşturulur (`04`). Gerçek dünyada bu iş genelde HR sistemiyle entegre edilir.
2. Bilgisayarlar domaine **dalga dalga** katılır: önce BT ekibi, sonra pilot bir departman, en son herkes.
3. Dosya paylaşımları taşınır (`08`). Taşımadan önce izinler temizlenir.

## Aşama 8 — Operasyon

| İş | Sıklık |
|---|---|
| Replikasyon ve DC sağlık kontrolü (`dcdiag`, `repadmin`) | Haftalık |
| DC yedeğinin geri yüklenebildiğinin testi | 3 ayda bir |
| İşten ayrılanların hesaplarını kapatma | Her ayrılışta, İK süreciyle |
| Yetkili grupların (Domain Admins) denetimi | Aylık |
| Windows güncellemeleri | Aylık (Patch Tuesday) |

Gerçek bir kurulumda ayrıca: **Windows LAPS** (her bilgisayara farklı yerel yönetici parolası), yönetici hesaplarına MFA ve olay günlüklerinin bir merkezde toplanması.
