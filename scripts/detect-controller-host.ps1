param(
    [string]$EnvFile = (Join-Path $PSScriptRoot "..\.env")
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Get-EnvValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Key
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $null
    }

    foreach ($line in Get-Content -LiteralPath $Path) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith("#")) {
            continue
        }

        $parts = $trimmed -split "=", 2
        if ($parts.Count -ne 2) {
            continue
        }

        if ($parts[0].Trim() -ne $Key) {
            continue
        }

        $value = $parts[1].Trim()
        if (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'"))) {
            $value = $value.Substring(1, $value.Length - 2)
        }

        return $value
    }

    return $null
}

function Test-VirtualAlias {
    param(
        [string]$Alias
    )

    if ([string]::IsNullOrWhiteSpace($Alias)) {
        return $true
    }

    return $Alias -match '(?i)(loopback|docker|wsl|hyper-v|vethernet|virtualbox|vmware|zerotier|tailscale|wireguard|bluetooth|npcap)'
}

try {
    $configuredHost = Get-EnvValue -Path $EnvFile -Key "CONTROLLER_HOST"
    if (-not [string]::IsNullOrWhiteSpace($configuredHost)) {
        [Console]::Out.WriteLine($configuredHost)
        exit 0
    }

    $routes = @(
        Get-NetRoute -AddressFamily IPv4 -DestinationPrefix "0.0.0.0/0" |
            Where-Object {
                $_.State -ne "Unreachable" -and
                $_.State -ne "Invalid" -and
                $_.NextHop -ne "0.0.0.0"
            } |
            ForEach-Object {
                $ipInterface = Get-NetIPInterface -AddressFamily IPv4 -InterfaceIndex $_.InterfaceIndex -ErrorAction SilentlyContinue |
                    Sort-Object InterfaceMetric |
                    Select-Object -First 1

                $interfaceMetric = if ($null -ne $ipInterface) { [int]$ipInterface.InterfaceMetric } else { 0 }

                [pscustomobject]@{
                    InterfaceIndex  = $_.InterfaceIndex
                    InterfaceAlias  = $_.InterfaceAlias
                    RouteMetric     = [int]$_.RouteMetric
                    InterfaceMetric = $interfaceMetric
                    TotalMetric     = [int]$_.RouteMetric + $interfaceMetric
                    VirtualPenalty  = if (Test-VirtualAlias -Alias $_.InterfaceAlias) { 1 } else { 0 }
                }
            } |
            Sort-Object VirtualPenalty, TotalMetric, RouteMetric, InterfaceMetric, InterfaceIndex
    )

    if ($routes.Count -eq 0) {
        throw "Unable to detect a LAN controller host. Set CONTROLLER_HOST in .env."
    }

    $bestPenalty = $routes[0].VirtualPenalty
    $bestMetric = $routes[0].TotalMetric
    $bestInterfaceIndexes = @(
        $routes |
            Where-Object { $_.VirtualPenalty -eq $bestPenalty -and $_.TotalMetric -eq $bestMetric } |
            Select-Object -ExpandProperty InterfaceIndex -Unique
    )

    if ($bestInterfaceIndexes.Count -ne 1) {
        throw "Multiple default-route interfaces matched. Set CONTROLLER_HOST in .env."
    }

    $interfaceIndex = [int]$bestInterfaceIndexes[0]
    $interfaceAlias = ($routes | Where-Object InterfaceIndex -eq $interfaceIndex | Select-Object -First 1).InterfaceAlias
    $addresses = @(
        Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $interfaceIndex -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -ne "127.0.0.1" -and
                $_.IPAddress -notlike "169.254.*" -and
                $_.SkipAsSource -ne $true
            } |
            Select-Object -ExpandProperty IPAddress -Unique
    )

    if ($addresses.Count -eq 0) {
        throw "No usable IPv4 address was found on interface '$interfaceAlias'. Set CONTROLLER_HOST in .env."
    }

    if ($addresses.Count -gt 1) {
        throw "Multiple IPv4 addresses were found on interface '$interfaceAlias'. Set CONTROLLER_HOST in .env."
    }

    [Console]::Out.WriteLine($addresses[0])
    exit 0
}
catch {
    [Console]::Error.WriteLine($_.Exception.Message)
    exit 1
}
