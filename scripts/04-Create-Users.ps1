<#
.SYNOPSIS  IST-DC01: ~230 gerçekçi kullanıcı + bilgisayar nesnesi + yönetici/servis/ayrılan hesaplar.
           Aynı seed ile her çalıştırmada aynı kişiler üretilir; var olan hesapları atlar.
           Çıktı: ..\output\kullanicilar.csv
#>
. "$PSScriptRoot\_common.ps1"
Import-Module ActiveDirectory

$rnd = [System.Random]::new($Lab.Seed)
function Pick([array]$a) { $a[$rnd.Next($a.Count)] }

$maleNames   = 'Ahmet','Mehmet','Mustafa','Ali','Hüseyin','Hasan','İbrahim','Murat','Emre','Burak','Serkan','Oğuz','Çağlar','Kerem','Barış','Tolga','Onur','Uğur','Gökhan','Volkan','Cem','Deniz','Erkan','Fatih','Halil','İsmail','Kaan','Levent','Okan','Selim','Sinan','Tuncay','Yusuf','Ömer','Şahin','Doğan','Ercan','Batuhan','Furkan','Yiğit'
$femaleNames = 'Ayşe','Fatma','Emine','Zeynep','Elif','Merve','Esra','Büşra','Selin','Gizem','Ece','Derya','Seda','Pınar','Özlem','Gül','Hülya','Sevgi','Tuğba','Cansu','Dilek','Nur','Aslı','Burcu','Ebru','İrem','Melis','Şule','Yasemin','Ceren','Damla','Gamze','Hande','Kübra','Nihan','Sibel','Tülay','Begüm','Duygu','Ezgi'
$surnames    = 'Yılmaz','Kaya','Demir','Çelik','Şahin','Yıldız','Yıldırım','Öztürk','Aydın','Özdemir','Arslan','Doğan','Kılıç','Aslan','Çetin','Kara','Koç','Kurt','Özkan','Şimşek','Polat','Özcan','Korkmaz','Çakır','Erdoğan','Yavuz','Can','Acar','Şen','Aktaş','Güler','Yalçın','Güneş','Bozkurt','Bulut','Keskin','Ünal','Turan','Gül','Özer','Işık','Kaplan','Avcı','Sarı','Tekin','Taş','Köse','Yüksel','Ateş','Aksoy','Başaran','Karaca','Tunç','Uçar','Erdem','Ekinci','Uysal','Bayram','Sezer','Toprak'

$factoryDepts = 'Üretim','Bakım','Depo ve Lojistik'
$titles = @{
    'Üretim'           = @('Üretim Operatörü','Üretim Operatörü','Üretim Operatörü','CNC Operatörü','Kaynak Operatörü','Montaj Teknisyeni','Vardiya Amiri')
    'Bakım'            = @('Bakım Teknisyeni','Elektrik Teknisyeni','Mekanik Teknisyeni','Bakım Mühendisi')
    'Depo ve Lojistik' = @('Depo Sorumlusu','Forklift Operatörü','Sevkiyat Uzmanı','Depo Elemanı')
    'Yazılım Geliştirme' = @('Yazılım Geliştirici','Kıdemli Yazılım Geliştirici','Test Uzmanı','DevOps Mühendisi','Yazılım Mimarı')
    'Bilgi Teknolojileri' = @('Sistem Yöneticisi','Ağ Uzmanı','BT Destek Uzmanı','BT Destek Uzmanı','Bilgi Güvenliği Uzmanı')
    'Satış'            = @('Satış Temsilcisi','Kıdemli Satış Temsilcisi','Bölge Satış Sorumlusu')
}
$generic = @('Uzman','Uzman','Kıdemli Uzman','Uzman Yardımcısı','Şef')
# Sadece bu çalıştırmada üretilenleri izler: üretim deterministik, tekrar çalıştırınca aynı adlar çıkar ve atlanır
$used = @{}

function New-Sam([string]$Given, [string]$Sur) {
    $base = ((ConvertTo-Ascii $Given).Split(' ')[0] + '.' + (ConvertTo-Ascii $Sur)).ToLower() -replace '[^a-z.]', ''
    if ($base.Length -gt 18) { $base = $base.Substring(0, 18) }
    $sam = $base; $i = 2
    while ($used.ContainsKey($sam)) { $sam = "$base$i"; $i++ }
    $used[$sam] = $true
    $sam
}

$pw = Read-LabPassword 'Tüm lab kullanıcıları için ortak parola'
$out = [System.Collections.Generic.List[object]]::new()
$empId = 10000
$ext = 2000
$created = 0

foreach ($f in $Lab.Firms) {
    foreach ($code in ($f.Locations.Keys | Sort-Object)) {
        $site = Get-SiteConfig $code
        $userOU = "OU=Kullanicilar,OU=$code,OU=$($f.Key),$RootDN"
        $pcOU = "OU=Bilgisayarlar,OU=$code,OU=$($f.Key),$RootDN"
        foreach ($d in $f.Locations[$code]) {
            $dept = $d.N; $count = $d.C
            $managerDN = $null
            for ($n = 0; $n -lt $count; $n++) {
                $female = $rnd.Next(2) -eq 0
                $given = if ($female) { Pick $femaleNames } else { Pick $maleNames }
                $sur = Pick $surnames
                $sam = New-Sam $given $sur
                $empId++; $ext++

                $title = if ($n -eq 0) {
                    if ($dept -eq 'Yönetim') { 'Genel Müdür' } else { "$dept Müdürü" }
                } elseif ($titles.ContainsKey($dept)) { Pick $titles[$dept] } else { "$dept $(Pick $generic)" }

                $upn = "$sam@$($f.Upn)"
                $cn = if ($sam -match '(\d+)$') { "$given $sur ($($Matches[1]))" } else { "$given $sur" }
                $params = @{
                    Name = $cn; GivenName = $given; Surname = $sur; DisplayName = "$given $sur"
                    SamAccountName = $sam; UserPrincipalName = $upn; EmailAddress = $upn
                    Path = $userOU; Company = $f.Company; Department = $dept; Title = $title
                    Office = $site.Name; City = $site.City; Country = 'TR'
                    OfficePhone = "Dahili $ext"; EmployeeID = "$empId"
                    AccountPassword = $pw; Enabled = $true; ChangePasswordAtLogon = $false
                    OtherAttributes = @{ extensionAttribute1 = $f.Short; extensionAttribute2 = $code }
                }
                if ($managerDN) { $params.Manager = $managerDN }

                if (-not (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue)) {
                    New-ADUser @params
                    $created++
                }
                if ($n -eq 0) { $managerDN = (Get-ADUser $sam).DistinguishedName }

                # Kullanıcıya ait bilgisayar nesnesi (fabrika sahasında ortak terminaller hariç)
                $isShared = ($factoryDepts -contains $dept) -and ($rnd.Next(3) -ne 0)
                if (-not $isShared) {
                    $kind = if ($rnd.Next(3) -eq 0) { 'PC' } else { 'NB' }
                    $pc = "$code-$kind$empId"
                    if (-not (Get-ADComputer -Filter "Name -eq '$pc'" -ErrorAction SilentlyContinue)) {
                        New-ADComputer -Name $pc -Path $pcOU -Description "$given $sur" -ManagedBy (Get-ADUser $sam).DistinguishedName -Enabled $true
                    }
                }

                $out.Add([pscustomobject]@{ Firma = $f.Short; Site = $code; Departman = $dept; Ad = "$given $sur"; Unvan = $title; Kullanici = $sam; UPN = $upn })
            }
        }
        # Fabrikada vardiya terminalleri
        if ($code -eq 'KOC') {
            1..8 | ForEach-Object {
                $pc = 'KOC-TERM{0:D2}' -f $_
                if (-not (Get-ADComputer -Filter "Name -eq '$pc'" -ErrorAction SilentlyContinue)) {
                    New-ADComputer -Name $pc -Path $pcOU -Description 'Üretim hattı ortak terminal' -Enabled $true
                }
            }
        }
    }
    Write-Host "   $($f.Company): tamam"
}

Write-Step 'Yönetici hesapları (Tier0)'
$adminOU = "OU=Yonetici Hesaplari,OU=Tier0,$RootDN"
$it = $out | Where-Object { $_.Departman -eq 'Bilgi Teknolojileri' } | Select-Object -First 4
foreach ($u in $it) {
    $adm = "adm.$($u.Kullanici)"; if ($adm.Length -gt 20) { $adm = $adm.Substring(0, 20) }
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$adm'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name "ADM $($u.Ad)" -SamAccountName $adm -UserPrincipalName "$adm@$($Lab.Domain.FQDN)" -Path $adminOU `
            -Description "Yönetici hesabı - $($u.Ad)" -AccountPassword $pw -Enabled $true -AccountNotDelegated $true
    }
}

Write-Step 'Servis hesapları'
$svcOU = "OU=Servis Hesaplari,$RootDN"
$svcs = @(
    @{ N = 'svc_backup'; D = 'Yedekleme yazılımı' }
    @{ N = 'svc_sql';    D = 'SQL Server servis hesabı (ERP)' }
    @{ N = 'svc_scan';   D = 'Tarayıcı / SMTP tarama hesabı' }
    @{ N = 'svc_erp';    D = 'ERP uygulama hesabı' }
    @{ N = 'svc_mes';    D = 'Fabrika MES sistemi' }
)
foreach ($s in $svcs) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($s.N)'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name $s.N -SamAccountName $s.N -UserPrincipalName "$($s.N)@$($Lab.Domain.FQDN)" -Path $svcOU `
            -Description $s.D -AccountPassword $pw -Enabled $true -PasswordNeverExpires $true -CannotChangePassword $true
    }
}
Set-ADUser svc_sql -ServicePrincipalNames @{ Add = "MSSQLSvc/ist-sql01.$($Lab.Domain.FQDN):1433" } -ErrorAction SilentlyContinue

Write-Step "Ayrılan çalışanlar ($($Lab.LeaverCount))"
$leaverOU = "OU=Ayrilanlar,$RootDN"
for ($i = 0; $i -lt $Lab.LeaverCount; $i++) {
    $given = Pick ($maleNames + $femaleNames); $sur = Pick $surnames
    $sam = New-Sam $given $sur
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name "$given $sur ($sam)" -GivenName $given -Surname $sur -SamAccountName $sam -Path $leaverOU `
            -Description "Ayrıldı: $((Get-Date).AddDays(-$rnd.Next(10, 400)).ToString('dd.MM.yyyy'))" -AccountPassword $pw -Enabled $false
    }
}

$outDir = Join-Path $PSScriptRoot '..\output'
New-Item -ItemType Directory -Force $outDir | Out-Null
$out | Export-Csv (Join-Path $outDir 'kullanicilar.csv') -NoTypeInformation -Encoding UTF8
Write-Host "`nBitti. Yeni kullanıcı: $created  | Liste: output\kullanicilar.csv" -ForegroundColor Green
