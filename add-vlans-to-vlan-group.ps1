Import-Module Cisco.UCSManager

Disconnect-Ucs

$Credential = New-Object PSCredential("admin", (ConvertTo-SecureString "" -AsPlainText -Force))
$UcsManager = ""

# ==========================================
# KONFIGURACJA
# ==========================================

$VlanGroupName = "ALL_vpc_100_101"


# ==========================================
# LISTA VLAN-OW
# ==========================================

$Vlans = @(
    @{ Id = 461; Name = "tst" }
)

# ==============================
# POŁĄCZENIE Z UCS MANAGER
# ==============================

try {
    Write-Host "Laczenie z UCS Manager: $UcsManager" -ForegroundColor Cyan

    Connect-Ucs -Name $UcsManager -Credential $Credential -ErrorAction Stop

    Write-Host "Polaczenie nawiazane poprawnie." -ForegroundColor Green
}
catch {
    Write-Host "Blad polaczenia: $_" -ForegroundColor Red
    return
}

# ==========================================
# POBRANIE UCS LAN CLOUD
# ==========================================

$LanCloud = Get-UcsLanCloud -ErrorAction Stop

if (-not $LanCloud) {
    throw "Nie znaleziono UCS LAN Cloud."
}

# ==========================================
# POBRANIE VLAN GROUP
# ==========================================

$VlanGroup = $LanCloud |
    Get-UcsFabricNetGroup -Name $VlanGroupName -ErrorAction Stop

if (-not $VlanGroup) {
    throw "Nie znaleziono VLAN Group: $VlanGroupName"
}

Write-Host "Znaleziono VLAN Group: $VlanGroupName" -ForegroundColor Green

# ==========================================
# POBRANIE AKTUALNYCH CZLONKOW GRUPY
# ==========================================

$ExistingMembers = @(
    $VlanGroup | Get-UcsFabricPooledVlan
)

$ExistingNames = @(
    $ExistingMembers | ForEach-Object { $_.Name }
)

# ==========================================
# DODAWANIE VLAN-OW DO GRUPY
# ==========================================

$Results = foreach ($Vlan in $Vlans) {

    # Sprawdzenie, czy VLAN istnieje w LAN Cloud
    $ExistingVlan = $LanCloud |
        Get-UcsVlan -Id $Vlan.Id -ErrorAction SilentlyContinue

    if (-not $ExistingVlan) {

        Write-Host "ERROR: VLAN $($Vlan.Id) - $($Vlan.Name) nie istnieje w LAN Cloud." -ForegroundColor Red

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "VLAN not found"
        }

        continue
    }

    # Sprawdzenie, czy VLAN jest juz w grupie
    if ($ExistingNames -contains $Vlan.Name) {

        Write-Host "SKIP: VLAN $($Vlan.Id) - $($Vlan.Name) juz nalezy do grupy." -ForegroundColor Yellow

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "Already assigned"
        }

        continue
    }

    try {

        $VlanGroup |
            Add-UcsFabricPooledVlan `
                -Name $Vlan.Name `
                -ModifyPresent `
                -ErrorAction Stop | Out-Null

        Write-Host "OK: Dodano VLAN $($Vlan.Id) - $($Vlan.Name) do grupy $VlanGroupName" -ForegroundColor Green

        $ExistingNames += $Vlan.Name

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "Added"
        }
    }
    catch {

        Write-Host "ERROR: VLAN $($Vlan.Id) - $($Vlan.Name): $_" -ForegroundColor Red

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "Error: $_"
        }
    }
}

# ==========================================
# PODSUMOWANIE
# ==========================================

Write-Host "`n========== PODSUMOWANIE ==========" -ForegroundColor Cyan

$Results | Format-Table -AutoSize

Write-Host "Dodane: $(@($Results | Where-Object Status -eq 'Added').Count)" -ForegroundColor Green
Write-Host "Juz przypisane: $(@($Results | Where-Object Status -eq 'Already assigned').Count)" -ForegroundColor Yellow
Write-Host "Brak VLAN-u: $(@($Results | Where-Object Status -eq 'VLAN not found').Count)" -ForegroundColor Red
Write-Host "Bledy: $(@($Results | Where-Object { $_.Status -like 'Error*' }).Count)" -ForegroundColor Red

# ==========================================
# WERYFIKACJA KONCOWA
# ==========================================

Write-Host "`nAktualna zawartosc VLAN Group: $VlanGroupName" -ForegroundColor Cyan

$VlanGroup | Get-UcsFabricPooledVlan |
    Select-Object Name |
    Sort-Object Name |
    Format-Table -AutoSize

Write-Host "`nZakonczono operacje." -ForegroundColor Cyan
