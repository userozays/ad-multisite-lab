<#
.SYNOPSIS  İstemci veya üye sunucuda: IP/DNS ayarlar, adını verir, doğru OU'ya domain'e katar, yeniden başlar.
.EXAMPLE   .\20-Join-Domain.ps1                 (ad kurulumda verildiyse)
           .\20-Join-Domain.ps1 -Name KOC-PC01
           .\20-Join-Domain.ps1 -Name IST-FS01
#>
param([string]$Name = $env:COMPUTERNAME)
. "$PSScriptRoot\_common.ps1"
$m = Get-MachineConfig $Name

& "$PSScriptRoot\00-Set-Network.ps1" -Name $Name -NoRestart -SkipRename  # ad değişikliğini Add-Computer yapar

$ou = if ($m.OU) { "$($m.OU),$RootDN" } else { "OU=$($m.Site),OU=Sunucular,$RootDN" }
$cred = Get-Credential -Message "Domain'e katma yetkisi ($($Lab.Domain.NetBIOS)\Administrator)"

Write-Step "$Name -> $($Lab.Domain.FQDN)  ($ou)"
$p = @{ DomainName = $Lab.Domain.FQDN; OUPath = $ou; Credential = $cred; Force = $true; Restart = $true }
if ($env:COMPUTERNAME -ne $Name) { $p.NewName = $Name }
Add-Computer @p
