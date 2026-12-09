# Ortak yardımcılar. Her script bunu dot-source eder:  . "$PSScriptRoot\_common.ps1"
$ErrorActionPreference = 'Stop'

$Lab = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..\config\lab-config.psd1')
$DomainDN = $Lab.Domain.DN
$RootDN = "OU=$($Lab.Domain.RootOU),$DomainDN"

function Write-Step([string]$Text) { Write-Host "==> $Text" -ForegroundColor Cyan }

function ConvertTo-Ascii([string]$Text) {
    # .Replace() büyük/küçük harf duyarlı; hashtable anahtarları değil
    $pairs = 'ıi', 'İI', 'şs', 'ŞS', 'ğg', 'ĞG', 'üu', 'ÜU', 'öo', 'ÖO', 'çc', 'ÇC'
    foreach ($p in $pairs) { $Text = $Text.Replace($p[0], $p[1]) }
    $Text
}

# "Müşteri Destek" -> "MusteriDestek"
function Get-ShortName([string]$Text) { (ConvertTo-Ascii $Text) -replace '[^A-Za-z0-9]', '' }

function Get-SiteConfig([string]$Code) { $Lab.Sites | Where-Object Code -eq $Code }

function Get-MachineConfig([string]$Name) {
    $m = $Lab.Machines[$Name]
    if (-not $m) { throw "lab-config.psd1 içinde '$Name' tanımlı değil. Tanımlılar: $($Lab.Machines.Keys -join ', ')" }
    $m
}

function New-LabOU([string]$Name, [string]$Path, [string]$Description = '') {
    $dn = "OU=$Name,$Path"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue)) {
        New-ADOrganizationalUnit -Name $Name -Path $Path -Description $Description -ProtectedFromAccidentalDeletion $true
        Write-Host "   OU: $dn"
    }
    $dn
}

function New-LabGroup([string]$Name, [string]$Path, [ValidateSet('Global', 'DomainLocal', 'Universal')]$Scope, [string]$Description = '') {
    if (-not (Get-ADGroup -Filter "SamAccountName -eq '$Name'" -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $Name -SamAccountName $Name -GroupScope $Scope -GroupCategory Security -Path $Path -Description $Description
    }
    Get-ADGroup -Identity $Name
}

function Read-LabPassword([string]$Prompt) {
    $p1 = Read-Host -AsSecureString "$Prompt"
    $p2 = Read-Host -AsSecureString "$Prompt (tekrar)"
    $a = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p1))
    $b = [Runtime.InteropServices.Marshal]::PtrToStringBSTR([Runtime.InteropServices.Marshal]::SecureStringToBSTR($p2))
    if ($a -ne $b) { throw 'Parolalar eşleşmiyor.' }
    $p1
}
