<#
.SYNOPSIS  KOC-DC01 veya IZM-RODC01 üzerinde: domain'e ek DC olarak katılır.
           Adı "RODC" içeren makine salt okunur DC (RODC) olur; sadece kendi lokasyonunun parolalarını önbelleğe alır.
.EXAMPLE   .\07-Promote-DC.ps1      (önce: .\00-Set-Network.ps1 -Name KOC-DC01)
#>
. "$PSScriptRoot\_common.ps1"
$name = $env:COMPUTERNAME
$m = Get-MachineConfig $name
$isRodc = $name -like '*RODC*'
$fqdn = $Lab.Domain.FQDN

# ---- Terfi öncesi kontroller ----
# Sorun varsa hiçbir şeyi değiştirmeden durur. Ağ ayarını kendisi düzeltmez:
# bir DC'nin IP'si habersizce değişirse istemciler ve DNS kayıtları bozulur.
Write-Step 'Terfi öncesi kontroller'
$problems = @()
$nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Sort-Object ifIndex | Select-Object -First 1
if (-not $nic) {
    $problems += 'Bağlı ağ kartı yok.'
} else {
    $ipIf = Get-NetIPInterface -InterfaceIndex $nic.ifIndex -AddressFamily IPv4
    $ips = @(Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).IPAddress
    if ($ipIf.Dhcp -eq 'Enabled') {
        $problems += "IP adresi DHCP'den alınıyor ($($ips -join ', ')); statik $($m.IP) olmalı."
    } elseif ($ips -notcontains $m.IP) {
        $problems += "IP adresi $($ips -join ', '); beklenen $($m.IP)."
    }
    $dns = @((Get-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4).ServerAddresses)
    if ($dns[0] -ne $m.Dns[0]) {
        $current = if ($dns) { $dns -join ', ' } else { 'yok' }
        $problems += "DNS sunucusu $current; ilk sırada merkez DC $($m.Dns[0]) olmalı."
    }
}
if (-not $problems) {
    # IP ve DNS adresi doğru olsa bile DNS servisi cevap vermeyebilir: domainin DC kaydını sor
    $srv = "_ldap._tcp.dc._msdcs.$fqdn"
    if (-not (Resolve-DnsName $srv -Type SRV -DnsOnly -ErrorAction SilentlyContinue)) {
        $problems += "DNS, $fqdn domaininin DC kaydını bulamadı ($srv). $($m.Dns[0]) açık mı, ağ yolu çalışıyor mu?"
    }
}
if ($problems) {
    foreach ($p in $problems) { Write-Host "  [X] $p" -ForegroundColor Red }
    Write-Host "`nHiçbir şey değiştirilmedi. Önce .\00-Set-Network.ps1 çalıştırın, sonra 07'yi tekrar deneyin." -ForegroundColor Yellow
    exit 1
}
Write-Host '  [OK] IP, DNS ve domain kaydı doğru' -ForegroundColor Green

Write-Step 'AD DS rolü kuruluyor'
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools | Out-Null

$cred = Get-Credential -Message "Domain admin ($($Lab.Domain.NetBIOS)\Administrator)"
$min = $Lab.Domain.MinPasswordLength
do {
    # Windows da kontrol eder ama ancak terfinin ortasında; burada baştan yakalanır
    $dsrm = Read-LabPassword "DSRM parolası (en az $min karakter)"
    $ok = $dsrm.Length -ge $min
    if (-not $ok) { Write-Host "  [X] DSRM parolası en az $min karakter olmalı (domain parola politikası)." -ForegroundColor Red }
} until ($ok)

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
# Yeniden başladıktan sonra DNS: önce merkez DC, sonra kendisi (örnek KOC):
#   Set-DnsClientServerAddress -InterfaceAlias LAN-KOC -ServerAddresses 192.168.10.10,127.0.0.1
