<#
.SYNOPSIS  IST-DC01: Parola politikaları ve temel GPO'lar.
  - Domain parola/kilit politikası + yöneticiler için sıkı PSO
  - GPO_Domain_GirisUyarisi      : giriş ekranı yasal uyarı (tüm domain)
  - GPO_Kullanici_EkranKilidi    : 10 dk ekran kilidi (firma OU'ları)
  - GPO_KOC_USB_Engel            : fabrika bilgisayarlarında USB depolama yasak
  - GPO_Sunucu_RDP               : sunucularda RDP açık
#>
. "$PSScriptRoot\_common.ps1"
Import-Module ActiveDirectory, GroupPolicy

Write-Step 'Parola politikası'
Set-ADDefaultDomainPasswordPolicy -Identity $Lab.Domain.FQDN -MinPasswordLength $Lab.Domain.MinPasswordLength -ComplexityEnabled $true `
    -MaxPasswordAge 90.00:00:00 -MinPasswordAge 1.00:00:00 -PasswordHistoryCount 12 `
    -LockoutThreshold 5 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00

if (-not (Get-ADFineGrainedPasswordPolicy -Filter "Name -eq 'PSO_Yoneticiler'" -ErrorAction SilentlyContinue)) {
    New-ADFineGrainedPasswordPolicy -Name 'PSO_Yoneticiler' -Precedence 10 -MinPasswordLength 16 -ComplexityEnabled $true `
        -MaxPasswordAge 60.00:00:00 -MinPasswordAge 1.00:00:00 -PasswordHistoryCount 24 -ReversibleEncryptionEnabled $false `
        -LockoutThreshold 3 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00
    Add-ADFineGrainedPasswordPolicySubject 'PSO_Yoneticiler' -Subjects 'Domain Admins', 'GG_BT_SunucuYoneticileri'
}

function New-LabGPO([string]$Name, [string]$Comment, [string[]]$LinkTo) {
    $gpo = Get-GPO -Name $Name -ErrorAction SilentlyContinue
    if (-not $gpo) { $gpo = New-GPO -Name $Name -Comment $Comment }
    foreach ($t in $LinkTo) {
        if (-not ((Get-GPInheritance -Target $t).GpoLinks | Where-Object DisplayName -eq $Name)) {
            New-GPLink -Name $Name -Target $t -LinkEnabled Yes | Out-Null
        }
    }
    Write-Host "   $Name -> $($LinkTo.Count) bağlantı"
    $gpo
}

Write-Step 'GPO''lar'
$g = New-LabGPO 'GPO_Domain_GirisUyarisi' 'Giriş ekranı yasal uyarı' @($DomainDN)
$sys = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System'
Set-GPRegistryValue -Name $g.DisplayName -Key $sys -ValueName 'legalnoticecaption' -Type String -Value 'Atlas Holding - Yetkili Kullanım' | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key $sys -ValueName 'legalnoticetext' -Type String -Value 'Bu sistem yalnızca Atlas Holding grubu çalışanlarının yetkili kullanımı içindir. Tüm erişimler kayıt altına alınmaktadır.' | Out-Null

$firmOUs = $Lab.Firms | ForEach-Object { "OU=$($_.Key),$RootDN" }
$g = New-LabGPO 'GPO_Kullanici_EkranKilidi' '10 dakika sonra parolalı ekran kilidi' $firmOUs
$desk = 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
Set-GPRegistryValue -Name $g.DisplayName -Key $desk -ValueName 'ScreenSaveActive' -Type String -Value '1' | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key $desk -ValueName 'ScreenSaverIsSecure' -Type String -Value '1' | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key $desk -ValueName 'ScreenSaveTimeOut' -Type String -Value '600' | Out-Null

$g = New-LabGPO 'GPO_KOC_USB_Engel' 'Fabrika: çıkarılabilir depolama yasak' @("OU=Bilgisayarlar,OU=KOC,OU=AtlasMakina,$RootDN")
Set-GPRegistryValue -Name $g.DisplayName -Key 'HKLM\Software\Policies\Microsoft\Windows\RemovableStorageDevices' -ValueName 'Deny_All' -Type DWord -Value 1 | Out-Null

$g = New-LabGPO 'GPO_Sunucu_RDP' 'Sunucularda uzak masaüstü' @("OU=Sunucular,$RootDN", "OU=Domain Controllers,$DomainDN")
$ts = 'HKLM\Software\Policies\Microsoft\Windows NT\Terminal Services'
Set-GPRegistryValue -Name $g.DisplayName -Key $ts -ValueName 'fDenyTSConnections' -Type DWord -Value 0 | Out-Null
Set-GPRegistryValue -Name $g.DisplayName -Key $ts -ValueName 'UserAuthentication' -Type DWord -Value 1 | Out-Null

Write-Host "`nBitti. Kontrol: Get-GPO -All | ft DisplayName" -ForegroundColor Green
Write-Host 'Not: RDP güvenlik duvarı kuralı GPO ile açılmaz; sunucuda: Enable-NetFirewallRule -DisplayGroup "Remote Desktop"' -ForegroundColor Yellow
