<#
.SYNOPSIS  SADECE LAB İÇİN: x86 emülasyonunda Windows Server'ı hızlandırır. Gerçek ortamda KULLANMAYIN.
  - Microsoft Defender kaldırılır        (emülasyonda en çok CPU yiyen servis)
  - Windows Update servisi kapatılır     (arka planda tarama/indirme yapmasın)
  - Güç planı: Yüksek performans
  - Server Manager açılışta başlamaz, görsel efektler kapalı
  Sonunda yeniden başlar.
#>
. "$PSScriptRoot\_common.ps1"

Write-Step 'Microsoft Defender kaldırılıyor (lab için)'
if ((Get-WindowsFeature Windows-Defender).Installed) { Uninstall-WindowsFeature Windows-Defender | Out-Null }

Write-Step 'Windows Update servisi kapatılıyor'
Stop-Service wuauserv -Force -ErrorAction SilentlyContinue
Set-Service wuauserv -StartupType Disabled

Write-Step 'Güç planı: Yüksek performans'
powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c

Write-Step 'Server Manager ve görsel efektler'
Get-ScheduledTask -TaskName ServerManager -ErrorAction SilentlyContinue | Disable-ScheduledTask | Out-Null
$fx = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'
New-Item $fx -Force | Out-Null
Set-ItemProperty $fx -Name VisualFXSetting -Value 2

Write-Host "`nBitti. Yeniden başlatılıyor..." -ForegroundColor Green
Restart-Computer -Force
