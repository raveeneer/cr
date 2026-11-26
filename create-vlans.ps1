Import-Module Cisco.UCSManager

Disconnect-Ucs

$Credential = New-Object PSCredential("admin", (ConvertTo-SecureString "" -AsPlainText -Force))
$UcsManager = ""

# ==============================
# LISTA VLAN-ÓW
# ==============================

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

# ==============================
# TWORZENIE VLANÓW
# ==============================

# Pobranie kontenera LAN Cloud
$LanCloud = Get-UcsLanCloud -ErrorAction Stop

if (-not $LanCloud) {
    throw "Nie znaleziono obiektu LAN Cloud w UCS Manager."
}

# Tworzenie VLAN-ów
$Results = foreach ($Vlan in $Vlans) {

    $ExistingVlan = Get-UcsVlan -Id $Vlan.Id -ErrorAction SilentlyContinue

    if ($ExistingVlan) {

        Write-Host "SKIP: VLAN $($Vlan.Id) - $($Vlan.Name) juz istnieje." -ForegroundColor Yellow

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "Already exists"
        }

        continue
    }

    try {

        Add-UcsVlan `
            -Name $Vlan.Name `
            -Id $Vlan.Id `
            -LanCloud $LanCloud `
            -Sharing none `
            -ErrorAction Stop | Out-Null

        Write-Host "OK: Utworzono VLAN $($Vlan.Id) - $($Vlan.Name)" -ForegroundColor Green

        [PSCustomObject]@{
            VLAN   = $Vlan.Id
            Name   = $Vlan.Name
            Status = "Created"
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

# ==============================
# PODSUMOWANIE
# ==============================

Write-Host "`n========== PODSUMOWANIE ==========" -ForegroundColor Cyan

$Results | Format-Table -AutoSize

Write-Host "Utworzone: $(@($Results | Where-Object Status -eq 'Created').Count)"
Write-Host "Istniejace: $(@($Results | Where-Object Status -eq 'Already exists').Count)"
Write-Host "Bledy: $(@($Results | Where-Object { $_.Status -like 'Error*' }).Count)"

# ==============================
# ROZŁĄCZENIE
# ==============================

Disconnect-Ucs

Write-Host "`nZakonczono operacje." -ForegroundColor Cyan
