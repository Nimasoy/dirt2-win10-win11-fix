<#
.SYNOPSIS
    Standalone XShowKeyboardUI Submit Fix for XLiveLessNess v1.6.2.1 (xlive.dll).

.DESCRIPTION
    Fixes upstream XLiveLessNess v1.6.2.1 bug (GitLab Issue #32) where in-game
    keyboard popups in Codemasters EGO Engine games (DiRT 2, F1 2010, etc.)
    fail to submit typed text because XShowKeyboardUI returns ERROR_IO_PENDING
    without setting xoverlapped->InternalLow = ERROR_IO_PENDING (0x3E5).

    Strictly verifies SHA-256 before modifying a single byte and saves an
    automatic backup (xlive.dll.orig.bak).

.PARAMETER DllPath
    Path to XLiveLessNess v1.6.2.1 xlive.dll (e.g., "D:\Colin McRae DiRT 2\xlive.dll").

.PARAMETER Restore
    Restore the original unmodified xlive.dll from xlive.dll.orig.bak.

.PARAMETER VerifyOnly
    Inspect SHA-256 and report whether xlive.dll is clean, patched, or unknown.

.EXAMPLE
    .\patch-xlln-keyboard.ps1 -DllPath "D:\Colin McRae DiRT 2\xlive.dll"

.EXAMPLE
    .\patch-xlln-keyboard.ps1 -DllPath "D:\Colin McRae DiRT 2\xlive.dll" -Restore
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$DllPath,
    [switch]$Restore,
    [switch]$VerifyOnly
)

$ErrorActionPreference = "Stop"

$ORIG_SHA256    = "99FA0003CF00DE8FCD69F4FC9B40854FE801FEDD2CB83812BABB402487B6D280"
$PATCHED_SHA256 = "6EF457076016B4BEE97ABFE4A4E28911C9FA8B374410CC1DC5BC91B2F2C7FABE"

if (-not (Test-Path $DllPath)) {
    throw "File not found: $DllPath"
}

$DllPath = (Resolve-Path $DllPath).Path
$bakPath = "$DllPath.orig.bak"

if ($Restore) {
    if (-not (Test-Path $bakPath)) {
        throw "Backup file not found: $bakPath"
    }
    Copy-Item -Path $bakPath -Destination $DllPath -Force
    $restoredHash = (Get-FileHash -Path $DllPath -Algorithm SHA256).Hash.ToUpperInvariant()
    Write-Host "[OK] Restored original xlive.dll (SHA-256: $restoredHash)" -ForegroundColor Green
    exit 0
}

$hash = (Get-FileHash -Path $DllPath -Algorithm SHA256).Hash.ToUpperInvariant()

if ($hash -eq $PATCHED_SHA256) {
    Write-Host "[OK] xlive.dll is ALREADY patched (SHA-256: $hash)." -ForegroundColor Green
    exit 0
}

if ($hash -ne $ORIG_SHA256) {
    Write-Host "[ERROR] Unexpected SHA-256: $hash" -ForegroundColor Red
    Write-Host "        Expected XLiveLessNess v1.6.2.1: $ORIG_SHA256" -ForegroundColor Yellow
    exit 1
}

if ($VerifyOnly) {
    Write-Host "[INFO] Clean unmodified XLiveLessNess v1.6.2.1 detected. Ready to patch." -ForegroundColor Cyan
    exit 0
}

if (-not (Test-Path $bakPath)) {
    Copy-Item -Path $DllPath -Destination $bakPath -Force
    Write-Host "[INFO] Backup saved -> $bakPath" -ForegroundColor Cyan
}

$bytes = [System.IO.File]::ReadAllBytes($DllPath)

# 1. Expand .text VirtualSize: 0x000AAEC6 -> 0x000AB000 (covers stub at RVA 0xABF00)
$bytes[0x178] = 0x00
$bytes[0x179] = 0xB0

# 2. Redirect call XllnWndInputBoxOpen (file 0x203DE / RVA 0x20FDE) -> call 0xABF00
$bytes[0x203DF] = 0x1D
$bytes[0x203E0] = 0xAF
$bytes[0x203E1] = 0x08

# 3. Write 25-byte ASLR-safe stub into .text 0xCC padding at file 0xAB300 (RVA 0xABF00)
[byte[]]$stub = @(
    0xC7, 0x06, 0xE5, 0x03, 0x00, 0x00,       # mov dword ptr [esi], 0x3E5 (ERROR_IO_PENDING)
    0xC7, 0x46, 0x04, 0x00, 0x00, 0x00, 0x00, # mov dword ptr [esi+4], 0   (InternalHigh = 0)
    0xC7, 0x46, 0x18, 0x00, 0x00, 0x00, 0x00, # mov dword ptr [esi+18h], 0 (dwExtendedError = 0)
    0xE9, 0xD7, 0x74, 0xF8, 0xFF              # jmp 0x333F0                (XllnWndInputBoxOpen)
)
[Array]::Copy($stub, 0, $bytes, 0xAB300, $stub.Length)
[System.IO.File]::WriteAllBytes($DllPath, $bytes)

$finalHash = (Get-FileHash -Path $DllPath -Algorithm SHA256).Hash.ToUpperInvariant()
if ($finalHash -ne $PATCHED_SHA256) {
    Copy-Item -Path $bakPath -Destination $DllPath -Force
    throw "Post-patch SHA-256 mismatch ($finalHash). Reverted to backup."
}

Write-Host "[OK] Patched successfully!" -ForegroundColor Green
Write-Host "     SHA-256: $finalHash" -ForegroundColor Gray
Write-Host "     Note: In-game, click the 'Submit' button in the XLLN popup (not the Enter key)." -ForegroundColor Cyan
