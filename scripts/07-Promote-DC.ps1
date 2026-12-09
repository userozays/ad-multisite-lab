<#
.SYNOPSIS  KOC-DC01 veya IZM-RODC01 üzerinde: domain'e ek DC olarak katılır.
           Adı "RODC" içeren makine salt okunur DC (RODC) olur; sadece kendi lokasyonunun parolalarını önbelleğe alır.
.EXAMPLE   .\07-Promote-DC.ps1      (önce: .\00-Set-Network.ps1 -Name KOC-DC01)
#>
. "$PSScriptRoot\_common.ps1"
$name = $env:COMPUTERNAME
$m = Get-MachineConfig $name
$isRodc = $name -like '*RODC*'

Write-Step 'AD DS rolü kuruluyor'
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools | Out-Null

$cred = Get-Credential -Message "Domain admin ($($Lab.Domain.NetBIOS)\Administrator)"
$dsrm = Read-LabPassword 'DSRM parolası'

$p = @{
    DomainName = $Lab.Domain.FQDN; SiteName = $m.Site; Credential = $cred
    SafeModeAdministratorPassword = $dsrm; InstallDns = $true; Force = $true
    ReplicationSourceDC = "IST-DC01.$($Lab.Domain.FQDN)"
}
if ($isRodc) {
    $p.ReadOnlyReplica = $true
    $p.AllowPasswordReplicationAccountName = @("$($Lab.Domain.NetBIOS)\GG_SITE_$($m.Site)_Tum")
    $p.DenyPasswordReplicationAccountName = @('BUILTIN\Administrators', 'BUILTIN\Server Operators', 'BUILTIN\Backup Operators', 'BUILTIN\Account Operators', "$($Lab.Domain.NetBIOS)\Denied RODC Password Replication Group")
    Write-Step "RODC olarak terfi: site $($m.Site)"
    Install-ADDSDomainController @p
} else {
    Write-Step "DC olarak terfi: site $($m.Site)"
    Install-ADDSDomainController @p
}
# Yeniden başladıktan sonra DNS'i kendisi + IST-DC01 yapın:
#   Set-DnsClientServerAddress -InterfaceAlias LAN-* -ServerAddresses 127.0.0.1,192.168.10.10
