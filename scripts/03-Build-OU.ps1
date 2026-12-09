<#
.SYNOPSIS  IST-DC01: OU ağacı. Yapı:
  Atlas
  ├─ Tier0 (Yonetici Hesaplari, Yonetici Gruplari)
  ├─ Servis Hesaplari
  ├─ Sunucular (IST, KOC, IZM)
  ├─ Kaynak Gruplari         (DL_ grupları: dosya paylaşım izinleri)
  ├─ Ayrilanlar              (devre dışı hesaplar)
  ├─ Yeni Nesneler           (varsayılan Users/Computers buraya yönlendirilir)
  ├─ Holding        └─ IST ─ Kullanicilar, Bilgisayarlar   + Gruplar
  ├─ AtlasTeknoloji ├─ IST ─ ...  └─ IZM ─ ...             + Gruplar
  └─ AtlasMakina    ├─ KOC ─ ...  └─ IST ─ ...             + Gruplar
#>
. "$PSScriptRoot\_common.ps1"
Import-Module ActiveDirectory

Write-Step 'OU ağacı'
$root = New-LabOU $Lab.Domain.RootOU $DomainDN 'Atlas Holding kök OU'
$t0 = New-LabOU 'Tier0' $root 'Domain yöneticileri - sadece BT'
New-LabOU 'Yonetici Hesaplari' $t0 | Out-Null
New-LabOU 'Yonetici Gruplari' $t0 | Out-Null
New-LabOU 'Servis Hesaplari' $root 'Uygulama/servis hesapları' | Out-Null
$srv = New-LabOU 'Sunucular' $root 'Üye sunucular'
foreach ($s in $Lab.Sites) { New-LabOU $s.Code $srv $s.Name | Out-Null }
New-LabOU 'Kaynak Gruplari' $root 'Domain Local kaynak grupları (AGDLP)' | Out-Null
New-LabOU 'Ayrilanlar' $root 'İşten ayrılan, devre dışı hesaplar' | Out-Null
$new = New-LabOU 'Yeni Nesneler' $root 'Varsayılan Users/Computers konteyneri'

foreach ($f in $Lab.Firms) {
    $fou = New-LabOU $f.Key $root $f.Company
    New-LabOU 'Gruplar' $fou "$($f.Company) rol grupları" | Out-Null
    foreach ($code in ($f.Locations.Keys | Sort-Object)) {
        $lou = New-LabOU $code $fou "$($f.Company) - $((Get-SiteConfig $code).Name)"
        New-LabOU 'Kullanicilar' $lou | Out-Null
        New-LabOU 'Bilgisayarlar' $lou | Out-Null
    }
}

Write-Step 'Varsayılan konteynerler -> Yeni Nesneler'
redircmp.exe $new | Out-Null
redirusr.exe $new | Out-Null

Write-Host "`nBitti." -ForegroundColor Green
