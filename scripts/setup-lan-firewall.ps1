<#
.SYNOPSIS
    Configures Windows Firewall Private-network rules for DiRT 2 + XLiveLessNess LAN multiplayer.

.DESCRIPTION
    Run as Administrator on each PC playing on the same home Wi-Fi / LAN.
    Creates scoped Private-profile inbound/outbound rules for dirt2_game.exe
    and XLLN base port 39001 (UDP/TCP), then displays your LAN IPv4 address for Direct IP.

.PARAMETER GameDir
    Path to your DiRT 2 folder containing dirt2_game.exe.

.PARAMETER Port
    XLiveLessNess base port (default: 39001).

.PARAMETER Remove
    Remove the firewall rules created by this script.

.EXAMPLE
    .\scripts\setup-lan-firewall.ps1 -GameDir "D:\Colin McRae DiRT 2"
#>
[CmdletBinding()]
param(
    [string]$GameDir = "",
    [int]$Port = 39001,
    [switch]$Remove
)

$ErrorActionPreference = "Stop"

$rulePrefix = "DiRT2-XLLN-LAN"

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p  = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

if (-not (Test-IsAdmin)) {
    Write-Host "[ERROR] Please run PowerShell as Administrator to modify Windows Firewall rules." -ForegroundColor Red
    exit 1
}

if ($Remove) {
    Get-NetFirewallRule -DisplayName "$rulePrefix*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Host "[OK] Removed all '$rulePrefix*' firewall rules." -ForegroundColor Green
    exit 0
}

if (-not $GameDir) {
    $GameDir = Read-Host "Enter your DiRT 2 folder path (containing dirt2_game.exe)"
}
$exePath = Join-Path ($GameDir.Trim('"').Trim()) "dirt2_game.exe"
if (-not (Test-Path $exePath)) {
    throw "Could not find dirt2_game.exe at '$exePath'."
}

# Clean up older rules before creating fresh ones
Get-NetFirewallRule -DisplayName "$rulePrefix*" -ErrorAction SilentlyContinue | Remove-NetFirewallRule

New-NetFirewallRule -DisplayName "$rulePrefix (Game Inbound)"  -Direction Inbound  -Action Allow -Profile Private -Program $exePath | Out-Null
New-NetFirewallRule -DisplayName "$rulePrefix (Game Outbound)" -Direction Outbound -Action Allow -Profile Private -Program $exePath | Out-Null
New-NetFirewallRule -DisplayName "$rulePrefix (UDP $Port)"     -Direction Inbound  -Action Allow -Profile Private -Protocol UDP -LocalPort $Port | Out-Null
New-NetFirewallRule -DisplayName "$rulePrefix (TCP $Port)"     -Direction Inbound  -Action Allow -Profile Private -Protocol TCP -LocalPort $Port | Out-Null

Write-Host ""
Write-Host "[OK] Private-network Windows Firewall rules configured for DiRT 2 LAN!" -ForegroundColor Green
Write-Host "     Executable : $exePath" -ForegroundColor Gray
Write-Host "     XLLN Port  : $Port (UDP + TCP, Private profile only)" -ForegroundColor Gray
Write-Host ""
Write-Host "Your Local LAN IPv4 Address(es) for XLLN Direct IP:" -ForegroundColor Yellow

Get-NetIPAddress -AddressFamily IPv4 |
    Where-Object {
        $_.IPAddress -notlike "127.*" -and
        $_.IPAddress -notlike "169.254.*" -and
        $_.InterfaceAlias -notmatch "vEthernet|WSL|Docker|Loopback"
    } |
    ForEach-Object {
        Write-Host ("  -> {0}  ({1})  -->  Direct IP: {0}:{2}" -f $_.IPAddress, $_.InterfaceAlias, $Port) -ForegroundColor Cyan
    }

Write-Host ""
Write-Host "Tip: In the XLLN window, open 'Network Adapters' and pick your Wi-Fi / Ethernet adapter" -ForegroundColor Gray
Write-Host "     (do NOT leave it on Docker/WSL/vEthernet virtual adapters)." -ForegroundColor Gray
Write-Host ""
