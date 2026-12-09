<#
.SYNOPSIS  IST-FS01 (domain'e katılmış, domain admin ile): firma/departman paylaşımları + NTFS izinleri (DL_FS_* grupları).
           C:\Paylasim\<Firma>\<Departman>  ->  \\IST-FS01\<Firma>$  ve  \\IST-FS01\Duyurular
#>
param([string]$Root = 'C:\Paylasim')
. "$PSScriptRoot\_common.ps1"
Install-WindowsFeature FS-FileServer, RSAT-AD-PowerShell | Out-Null
Import-Module ActiveDirectory
$nb = $Lab.Domain.NetBIOS

function Set-Acl2([string]$Path, [hashtable]$Grants) {
    icacls $Path /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' | Out-Null
    foreach ($k in $Grants.Keys) { icacls $Path /grant:r "${nb}\${k}:$($Grants[$k])" | Out-Null }
}

New-Item -ItemType Directory -Force $Root | Out-Null
$dl = Get-ADGroup -Filter "Name -like 'DL_FS_*'" | Select-Object -ExpandProperty Name

foreach ($f in $Lab.Firms) {
    $fp = Join-Path $Root $f.Key
    New-Item -ItemType Directory -Force $fp | Out-Null
    Set-Acl2 $fp @{ "GG_$($f.Short)_Tum" = '(RX)' }   # sadece klasör listesi, alt klasöre miras yok
    $depts = $f.Locations.Values | ForEach-Object { $_.N } | Sort-Object -Unique
    foreach ($d in @('Ortak') + $depts) {
        $short = Get-ShortName $d
        $grp = "DL_FS_$($f.Short)_$($short)_RW"
        if ($dl -notcontains $grp) { continue }
        $dp = Join-Path $fp $d
        New-Item -ItemType Directory -Force $dp | Out-Null
        Set-Acl2 $dp @{ $grp = '(OI)(CI)M' }
    }
    $share = "$($f.Key)$"
    if (-not (Get-SmbShare -Name $share -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $share -Path $fp -FullAccess 'Everyone' -FolderEnumerationMode AccessBased -Description $f.Company | Out-Null
    }
    Write-Host "   \\$env:COMPUTERNAME\$share"
}

$dp = Join-Path $Root 'Duyurular'
New-Item -ItemType Directory -Force $dp | Out-Null
Set-Acl2 $dp @{ 'DL_FS_Holding_Duyurular_RO' = '(OI)(CI)RX'; 'GG_HLD_IST_InsanKaynaklari' = '(OI)(CI)M' }
if (-not (Get-SmbShare -Name 'Duyurular' -ErrorAction SilentlyContinue)) {
    New-SmbShare -Name 'Duyurular' -Path $dp -FullAccess 'Everyone' -Description 'Holding duyuruları' | Out-Null
}
Write-Host "`nBitti. Paylaşım izni Everyone/Full, gerçek kısıt NTFS'te (gerçek ortamlardaki yaygın yöntem)." -ForegroundColor Green
