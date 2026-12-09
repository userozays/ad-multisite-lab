<#
.SYNOPSIS  IST-DC01: AGDLP grup yapısı, yönetici grupları ve helpdesk yetki devri.
  GG_<FIRMA>_<SITE>_<Departman>  : departman rol grubu (Global)
  GG_<FIRMA>_Tum / GG_SITE_<SITE>_Tum : firma / lokasyon tümü
  DL_FS_<FIRMA>_<Departman>_RW   : dosya paylaşımı izni (Domain Local) <- GG'ler üye
#>
. "$PSScriptRoot\_common.ps1"
Import-Module ActiveDirectory

$resOU = "OU=Kaynak Gruplari,$RootDN"
$admGrpOU = "OU=Yonetici Gruplari,OU=Tier0,$RootDN"

function Add-Members($Group, $Members) {
    if ($Members) { Add-ADGroupMember -Identity $Group -Members $Members -ErrorAction SilentlyContinue }
}

Write-Step 'Lokasyon grupları'
foreach ($s in $Lab.Sites) {
    $g = New-LabGroup "GG_SITE_$($s.Code)_Tum" $resOU Global "$($s.Name) tüm çalışanlar"
    Add-Members $g (Get-ADUser -Filter "extensionAttribute2 -eq '$($s.Code)' -and Enabled -eq 'True'" -SearchBase $RootDN)
}

Write-Step 'Firma ve departman grupları'
$holdingAll = New-LabGroup 'DL_FS_Holding_Duyurular_RO' $resOU DomainLocal 'Holding duyurular klasörü - okuma'
foreach ($f in $Lab.Firms) {
    $grpOU = "OU=Gruplar,OU=$($f.Key),$RootDN"
    $firmOU = "OU=$($f.Key),$RootDN"
    $all = New-LabGroup "GG_$($f.Short)_Tum" $grpOU Global "$($f.Company) tüm çalışanlar"
    Add-Members $all (Get-ADUser -Filter "Enabled -eq 'True'" -SearchBase $firmOU)
    Add-Members $holdingAll $all

    $ortak = New-LabGroup "DL_FS_$($f.Short)_Ortak_RW" $resOU DomainLocal "$($f.Company) ortak klasör - yazma"
    Add-Members $ortak $all

    $deptGroups = @{}
    foreach ($code in ($f.Locations.Keys | Sort-Object)) {
        foreach ($dept in $f.Locations[$code].N) {
            $d = Get-ShortName $dept
            $g = New-LabGroup "GG_$($f.Short)_$($code)_$d" $grpOU Global "$($f.Company) - $code - $dept"
            $base = "OU=Kullanicilar,OU=$code,$firmOU"
            Add-Members $g (Get-ADUser -Filter "Department -eq '$dept'" -SearchBase $base)
            if (-not $deptGroups[$d]) { $deptGroups[$d] = @() }
            $deptGroups[$d] += $g
        }
    }
    foreach ($d in $deptGroups.Keys) {
        $dl = New-LabGroup "DL_FS_$($f.Short)_$($d)_RW" $resOU DomainLocal "$($f.Company) $d klasörü - yazma"
        Add-Members $dl $deptGroups[$d]
    }
    Write-Host "   $($f.Company): $($deptGroups.Count) departman"
}

Write-Step 'BT yönetici grupları'
$helpdesk = New-LabGroup 'GG_BT_Helpdesk' $admGrpOU Global 'Parola sıfırlama / hesap kilidi açma'
$srvAdm = New-LabGroup 'GG_BT_SunucuYoneticileri' $admGrpOU Global 'Üye sunucularda yerel yönetici'
$itUsers = Get-ADUser -Filter "Department -eq 'Bilgi Teknolojileri'" -SearchBase $RootDN -Properties Title
Add-Members $helpdesk ($itUsers | Where-Object Title -notlike '*Müdürü')

$adms = Get-ADUser -Filter "SamAccountName -like 'adm.*'" | Sort-Object SamAccountName
Add-Members 'Domain Admins' ($adms | Select-Object -First 2)
Add-Members $srvAdm ($adms | Select-Object -Skip 2)

Write-Step 'Helpdesk yetki devri (Kullanicilar OU''ları)'
$userOUs = Get-ADOrganizationalUnit -Filter "Name -eq 'Kullanicilar'" -SearchBase $RootDN
foreach ($ou in $userOUs) {
    $who = "$($Lab.Domain.NetBIOS)\GG_BT_Helpdesk"
    dsacls.exe $ou.DistinguishedName /I:S /G "${who}:CA;Reset Password;user" | Out-Null
    dsacls.exe $ou.DistinguishedName /I:S /G "${who}:RPWP;lockoutTime;user" | Out-Null
    dsacls.exe $ou.DistinguishedName /I:S /G "${who}:RPWP;pwdLastSet;user" | Out-Null
    Write-Host "   $($ou.DistinguishedName)"
}

Write-Host "`nBitti." -ForegroundColor Green
