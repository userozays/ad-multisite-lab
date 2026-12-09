<#
.SYNOPSIS  IST-DC01 (domain admin): Site'lar, subnet'ler, site link'ler, DNS ters bölgeleri, forwarder'lar, UPN son ekleri.
#>
. "$PSScriptRoot\_common.ps1"
Import-Module ActiveDirectory, DnsServer

Write-Step 'Site''lar'
$default = Get-ADReplicationSite -Filter "Name -eq 'Default-First-Site-Name'" -ErrorAction SilentlyContinue
if ($default) { Rename-ADObject -Identity $default.DistinguishedName -NewName 'IST' }

foreach ($s in $Lab.Sites) {
    if (-not (Get-ADReplicationSite -Filter "Name -eq '$($s.Code)'" -ErrorAction SilentlyContinue)) {
        New-ADReplicationSite -Name $s.Code
    }
    Set-ADReplicationSite -Identity $s.Code -Description $s.Name
    if (-not (Get-ADReplicationSubnet -Filter "Name -eq '$($s.Subnet)'" -ErrorAction SilentlyContinue)) {
        New-ADReplicationSubnet -Name $s.Subnet -Site $s.Code -Location "TR/$($s.City)" -Description $s.Name
    }
    Write-Host "   $($s.Code)  $($s.Subnet)  $($s.Name)"
}

Write-Step 'Site link''ler'
foreach ($l in $Lab.SiteLinks) {
    if (-not (Get-ADReplicationSiteLink -Filter "Name -eq '$($l.Name)'" -ErrorAction SilentlyContinue)) {
        New-ADReplicationSiteLink -Name $l.Name -SitesIncluded $l.Sites -Cost $l.Cost -ReplicationFrequencyInMinutes $l.Interval -InterSiteTransportProtocol IP
    }
    Write-Host "   $($l.Name)  maliyet=$($l.Cost)  aralık=$($l.Interval)dk"
}
Get-ADReplicationSiteLink -Filter "Name -eq 'DEFAULTIPSITELINK'" -ErrorAction SilentlyContinue | Remove-ADReplicationSiteLink -Confirm:$false

Write-Step 'DNS'
foreach ($s in $Lab.Sites) {
    $octets = (($s.ReverseZone -split '/')[0] -split '\.')[0..2]
    [array]::Reverse($octets)
    $zone = ($octets -join '.') + '.in-addr.arpa'
    if (-not (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue)) {
        Add-DnsServerPrimaryZone -NetworkId $s.ReverseZone -ReplicationScope Forest
        Write-Host "   Ters bölge: $zone"
    }
}
Set-DnsServerForwarder -IPAddress $Lab.Domain.Forwarders
Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00 -ApplyOnAllZones
# DC'nin kendi PTR kaydı
Register-DnsClient

Write-Step 'UPN son ekleri (firma e-posta alanları)'
$suffixes = $Lab.Firms.Upn | Where-Object { $_ -ne $Lab.Domain.FQDN }
Set-ADForest -Identity $Lab.Domain.FQDN -UPNSuffixes @{ Add = $suffixes }
Write-Host "   $($suffixes -join ', ')"

Write-Step 'Geri dönüşüm kutusu'
Enable-ADOptionalFeature 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target $Lab.Domain.FQDN -Confirm:$false -ErrorAction SilentlyContinue

Write-Host "`nBitti. Kontrol: Get-ADReplicationSite -Filter * | ft Name,Description" -ForegroundColor Green
