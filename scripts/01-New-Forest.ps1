<#
.SYNOPSIS  IST-DC01 üzerinde: AD DS + DNS kurar, atlas.lab ormanını oluşturur. Sonunda otomatik yeniden başlar.
#>
. "$PSScriptRoot\_common.ps1"
if ($env:COMPUTERNAME -ne 'IST-DC01') { throw 'Bu script sadece IST-DC01 üzerinde çalışır. Önce 00-Set-Network.ps1 -Name IST-DC01' }

Write-Step 'AD DS rolü kuruluyor'
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools | Out-Null

$dsrm = Read-LabPassword 'DSRM (dizin geri yükleme) parolası'

Write-Step "Orman oluşturuluyor: $($Lab.Domain.FQDN)"
Install-ADDSForest `
    -DomainName $Lab.Domain.FQDN `
    -DomainNetbiosName $Lab.Domain.NetBIOS `
    -ForestMode $Lab.Domain.Mode `
    -DomainMode $Lab.Domain.Mode `
    -InstallDns `
    -SafeModeAdministratorPassword $dsrm `
    -NoRebootOnCompletion:$false `
    -Force
