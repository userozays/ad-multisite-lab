@{
    # ---- Orman / domain ----
    Domain = @{
        FQDN        = 'atlas.lab'
        NetBIOS     = 'ATLAS'
        DN          = 'DC=atlas,DC=lab'
        Mode        = 'WinThreshold'          # Server 2016 seviyesi (2022'nin en yükseği)
        RootOU      = 'Atlas'
        Forwarders  = @('1.1.1.1', '8.8.8.8')
        MinPasswordLength = 12                # domain parola politikası (06) ve DSRM kontrolü (07)
    }

    # ---- Lokasyonlar = AD Site'ları ----
    # Mac'in kendi ağı 192.168.0.x; lab blokları onunla çakışmaz.
    Sites = @(
        @{ Code = 'IST'; Name = 'İstanbul Merkez'; Subnet = '192.168.10.0/24'; Gateway = '192.168.10.1'; City = 'İstanbul'; ReverseZone = '192.168.10.0/24' }
        @{ Code = 'KOC'; Name = 'Kocaeli Fabrika'; Subnet = '192.168.20.0/24'; Gateway = '192.168.20.1'; City = 'Kocaeli';  ReverseZone = '192.168.20.0/24' }
        @{ Code = 'IZM'; Name = 'İzmir Şube';      Subnet = '192.168.30.0/24'; Gateway = '192.168.30.1'; City = 'İzmir';    ReverseZone = '192.168.30.0/24' }
    )

    # Site link'leri (WAN hatları). Düşük maliyet = tercih edilen yol.
    SiteLinks = @(
        @{ Name = 'IST-KOC'; Sites = @('IST', 'KOC'); Cost = 100; Interval = 15 }
        @{ Name = 'IST-IZM'; Sites = @('IST', 'IZM'); Cost = 200; Interval = 30 }
    )

    # ---- Makineler ----
    # Dns: kurulum anındaki DNS sunucuları (ilk DC kendini, diğerleri IST-DC01'i gösterir)
    Machines = @{
        'IST-DC01'   = @{ IP = '192.168.10.10';  Site = 'IST'; Role = 'Forest kök DC, DNS, GC, FSMO'; Dns = @('127.0.0.1') }
        'IST-FS01'   = @{ IP = '192.168.10.20';  Site = 'IST'; Role = 'Dosya sunucusu';               Dns = @('192.168.10.10') }
        'KOC-DC01'   = @{ IP = '192.168.20.10';  Site = 'KOC'; Role = 'Ek DC, DNS, GC';                Dns = @('192.168.10.10') }
        'IZM-RODC01' = @{ IP = '192.168.30.10';  Site = 'IZM'; Role = 'RODC, DNS';                     Dns = @('192.168.10.10') }
        'IST-PC01'   = @{ IP = '192.168.10.101'; Site = 'IST'; Role = 'İstemci (Win11)';               Dns = @('192.168.10.10') ; OU = 'OU=Bilgisayarlar,OU=IST,OU=AtlasTeknoloji' }
        'KOC-PC01'   = @{ IP = '192.168.20.101'; Site = 'KOC'; Role = 'İstemci (Win11)';               Dns = @('192.168.20.10', '192.168.10.10'); OU = 'OU=Bilgisayarlar,OU=KOC,OU=AtlasMakina' }
        'IZM-PC01'   = @{ IP = '192.168.30.101'; Site = 'IZM'; Role = 'İstemci (Win11)';               Dns = @('192.168.30.10', '192.168.10.10'); OU = 'OU=Bilgisayarlar,OU=IZM,OU=AtlasTeknoloji' }
    }

    # ---- Şirket yapısı: 1 holding + 2 firma ----
    # Locations: site kodu -> departman listesi (N = departman, C = kişi sayısı)
    Firms = @(
        @{
            Key = 'Holding'; Short = 'HLD'; Company = 'Atlas Holding A.Ş.'; Upn = 'atlas.lab'
            Locations = @{
                IST = @(@{ N = 'Yönetim'; C = 4 }, @{ N = 'Bilgi Teknolojileri'; C = 8 }, @{ N = 'İnsan Kaynakları'; C = 5 }, @{ N = 'Mali İşler'; C = 6 }, @{ N = 'Hukuk'; C = 3 })
            }
        }
        @{
            Key = 'AtlasTeknoloji'; Short = 'TEK'; Company = 'Atlas Teknoloji A.Ş.'; Upn = 'atlasteknoloji.lab'
            Locations = @{
                IST = @(@{ N = 'Yazılım Geliştirme'; C = 25 }, @{ N = 'Satış'; C = 12 }, @{ N = 'Pazarlama'; C = 8 }, @{ N = 'Müşteri Destek'; C = 10 })
                IZM = @(@{ N = 'Satış'; C = 8 }, @{ N = 'Müşteri Destek'; C = 6 }, @{ N = 'Saha Hizmetleri'; C = 10 })
            }
        }
        @{
            Key = 'AtlasMakina'; Short = 'MAK'; Company = 'Atlas Makina San. ve Tic. A.Ş.'; Upn = 'atlasmakina.lab'
            Locations = @{
                KOC = @(@{ N = 'Üretim'; C = 60 }, @{ N = 'Kalite'; C = 12 }, @{ N = 'Bakım'; C = 15 }, @{ N = 'Depo ve Lojistik'; C = 14 }, @{ N = 'Üretim Planlama'; C = 6 }, @{ N = 'İSG'; C = 4 })
                IST = @(@{ N = 'Satış'; C = 9 }, @{ N = 'Satın Alma'; C = 6 })
            }
        }
    )

    # İşten ayrılmış (devre dışı) hesap sayısı
    LeaverCount = 10
    # Rastgele üretimi tekrarlanabilir kılar (aynı seed = aynı kişiler)
    Seed = 2026
}
