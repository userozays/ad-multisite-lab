<#
.SYNOPSIS  Makineye adını, statik IP'sini ve DNS'ini verir, sonra yeniden başlatır.
.EXAMPLE   .\00-Set-Network.ps1                 (ad kurulumda verildiyse)
           .\00-Set-Network.ps1 -Name IST-DC01
           Her sunucuda/istemcide İLK çalıştırılacak script. (İstemciler için 20-Join-Domain.ps1 bunu kendisi yapar.)
#>
param([string]$Name = $env:COMPUTERNAME, [switch]$NoRestart, [switch]$SkipRename)
. "$PSScriptRoot\_common.ps1"

$m = Get-MachineConfig $Name
$site = Get-SiteConfig $m.Site
$prefix = [int]($site.Subnet -split '/')[1]

$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Sort-Object ifIndex | Select-Object -First 1
if (-not $nic) { throw 'Bağlı ağ kartı bulunamadı. (UTM: x86 VM için NIC = e1000e, ARM için guest tools kurulu olmalı)' }

Write-Step "$($nic.Name): $($m.IP)/$prefix gw $($site.Gateway) dns $($m.Dns -join ',')"
Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
Get-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $m.IP -PrefixLength $prefix -DefaultGateway $site.Gateway | Out-Null
Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $m.Dns
Rename-NetAdapter -Name $nic.Name -NewName "LAN-$($m.Site)" -ErrorAction SilentlyContinue

Set-TimeZone -Id 'Turkey Standard Time'
# Lab içi ping'e izin ver
Enable-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue
Set-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In' -Enabled True -ErrorAction SilentlyContinue

if (-not $SkipRename -and $env:COMPUTERNAME -ne $Name) {
    Write-Step "Bilgisayar adı: $env:COMPUTERNAME -> $Name"
    Rename-Computer -NewName $Name -Force
}
if (-not $NoRestart) { Write-Step 'Yeniden başlatılıyor...'; Restart-Computer -Force }
