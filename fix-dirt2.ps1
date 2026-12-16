<#
.SYNOPSIS
    Colin McRae: DiRT 2 — Complete Windows 10 & Windows 11 Compatibility Fixer.

.DESCRIPTION
    Automates every verified fix required to run Colin McRae: DiRT 2 smoothly on
    Windows 10 and Windows 11 (including modern >8-thread CPUs, RTX/AMD GPUs,
    Intel integrated graphics, en-US locale asset repair, XLiveLessNess GFWL
    replacement, and the XShowKeyboardUI text-input submission patch).

    Does NOT include or distribute any copyrighted game files.

.PARAMETER GameDir
    Path to your DiRT 2 installation folder (containing dirt2_game.exe).
    If omitted, the script auto-detects via Windows Registry or common install paths.

.PARAMETER Preset
    Hardware configuration preset for hardware_settings_config.xml:
      - Auto       : Picks ModernDX11 for NVIDIA/AMD GPUs, LowEndDX9 for integrated GPUs.
      - ModernDX11 : 1920x1080 fullscreen, DX11, 4x MSAA, 4-core worker map, software audio.
      - LowEndDX9  : 1280x720 windowed, forced DX9, MSAA off, 4-core worker map, software audio.
      - Skip       : Do not modify hardware_settings_config.xml.

.PARAMETER FixSpeechSwap
    Use this switch if your in-game voiceover plays in Russian instead of English
    (common in certain multi-language repacks where rs.nfs holds English speech).

.PARAMETER SkipXlln
    Skip downloading/installing XLiveLessNess v1.6.2.1 (xlive.dll).

.PARAMETER SkipKeyboardPatch
    Skip patching XLiveLessNess v1.6.2.1 xlive.dll for the XShowKeyboardUI submit bug.

.PARAMETER SetRegistry
    Write HKLM:\SOFTWARE\WOW6432Node\Codemasters\DiRT2 (requires Administrator).

.PARAMETER DryRun
    Show every action that would be performed without modifying any files or registry keys.

.EXAMPLE
    .\fix-dirt2.ps1 -GameDir "D:\Colin McRae DiRT 2"

.EXAMPLE
    .\fix-dirt2.ps1 -GameDir "D:\Games\DiRT 2" -Preset ModernDX11 -FixSpeechSwap

.EXAMPLE
    .\fix-dirt2.ps1 -GameDir "D:\Colin McRae DiRT 2" -DryRun
#>
[CmdletBinding()]
param(
    [string]$GameDir = "",
    [ValidateSet("Auto", "ModernDX11", "LowEndDX9", "Skip")]
    [string]$Preset = "Auto",
    [switch]$FixSpeechSwap,
    [switch]$SkipXlln,
    [switch]$SkipKeyboardPatch,
    [switch]$SetRegistry,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

# --- Constants ---
$XLLN_VERSION     = "1.6.2.1"
$XLLN_URL         = "https://dl.glitchyscripts.com/xlivelessness/XLiveLessNess-v1.6.2.1-Release.zip"
$XLLN_ORIG_SHA256 = "99FA0003CF00DE8FCD69F4FC9B40854FE801FEDD2CB83812BABB402487B6D280"
$XLLN_PAT_SHA256  = "6EF457076016B4BEE97ABFE4A4E28911C9FA8B374410CC1DC5BC91B2F2C7FABE"

function Write-Banner {
    Write-Host ""
    Write-Host "  ================================================================" -ForegroundColor DarkYellow
    Write-Host "   COLIN McRAE: DiRT 2  //  WIN 10 & WIN 11 PIT-STOP FIXER       " -ForegroundColor Green
    Write-Host "   en-US Assets | Hardware XML | XLiveLessNess | Keyboard Patch  " -ForegroundColor Gray
    Write-Host "  ================================================================" -ForegroundColor DarkYellow
    if ($DryRun) {
        Write-Host "   [DRY-RUN MODE] No files or registry keys will be modified." -ForegroundColor Cyan
    }
    Write-Host ""
}

function Write-Stage([string]$Number, [string]$Title) {
    Write-Host ""
    Write-Host "  [STAGE $Number] $Title" -ForegroundColor Yellow
    Write-Host "  ----------------------------------------------------------------" -ForegroundColor DarkGray
}

function Write-Ok([string]$Msg)   { Write-Host "    [OK]   $Msg" -ForegroundColor Green }
function Write-Info([string]$Msg) { Write-Host "    [INFO] $Msg" -ForegroundColor Cyan }
function Write-Warn([string]$Msg) { Write-Host "    [WARN] $Msg" -ForegroundColor DarkYellow }
function Write-Skip([string]$Msg) { Write-Host "    [SKIP] $Msg" -ForegroundColor DarkGray }

function Test-IsAdmin {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Resolve-GameDirectory([string]$InputDir) {
    if ($InputDir -and (Test-Path (Join-Path $InputDir "dirt2_game.exe"))) {
        return (Resolve-Path $InputDir).Path
    }

    # Check Registry
    $regPaths = @(
        "HKLM:\SOFTWARE\WOW6432Node\Codemasters\DiRT2",
        "HKLM:\SOFTWARE\Codemasters\DiRT2"
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp) {
            $val = (Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue).PATH_APPLICATION
            if ($val -and (Test-Path (Join-Path $val "dirt2_game.exe"))) {
                return (Resolve-Path $val).Path
            }
        }
    }

    # Check common directories
    $candidates = @(
        "D:\Colin McRae DiRT 2",
        "C:\Program Files (x86)\Codemasters\DiRT2",
        "C:\Program Files (x86)\Steam\steamapps\common\DiRT 2",
        "D:\Games\DiRT 2",
        "C:\Games\DiRT 2"
    )
    foreach ($c in $candidates) {
        if (Test-Path (Join-Path $c "dirt2_game.exe")) {
            return (Resolve-Path $c).Path
        }
    }

    if ($InputDir) {
        throw "Could not find dirt2_game.exe inside '$InputDir'. Please pass the exact DiRT 2 folder via -GameDir."
    }

    # Interactive fallback
    $promptPath = Read-Host "  Enter your DiRT 2 install folder path (containing dirt2_game.exe)"
    $promptPath = $promptPath.Trim('"').Trim()
    if (-not $promptPath -or -not (Test-Path (Join-Path $promptPath "dirt2_game.exe"))) {
        throw "Could not find dirt2_game.exe in '$promptPath'."
    }
    return (Resolve-Path $promptPath).Path
}

function Copy-IfMissing([string]$BaseDir, [string]$SrcRel, [string]$DstRel) {
    $src = Join-Path $BaseDir $SrcRel
    $dst = Join-Path $BaseDir $DstRel

    if (Test-Path $dst) {
        Write-Skip "$DstRel already exists."
        return
    }
    if (-not (Test-Path $src)) {
        Write-Warn "Source missing: $SrcRel (cannot create $DstRel)"
        return
    }

    if ($DryRun) {
        Write-Info "[DryRun] Would copy $SrcRel -> $DstRel"
    } else {
        Copy-Item -Path $src -Destination $dst -Force
        Write-Ok "Created $DstRel (from $SrcRel)"
    }
}

function Detect-BestPreset {
    try {
        $gpus = Get-CimInstance Win32_VideoController -ErrorAction Stop | Select-Object -ExpandProperty Name
        $gpuText = ($gpus -join "; ")
        Write-Info "Detected GPU(s): $gpuText"
        if ($gpuText -match "NVIDIA|GeForce|RTX|GTX|Radeon|AMD") {
            return "ModernDX11"
        }
    } catch {
        Write-Warn "Could not query GPU via CIM; defaulting to LowEndDX9 safe preset."
    }
    return "LowEndDX9"
}

function Update-HardwareConfig([string]$ChosenPreset) {
    $docsPath = [Environment]::GetFolderPath("MyDocuments")
    $cfgDir   = Join-Path $docsPath "My Games\DiRT2\hardwaresettings"
    $cfgPath  = Join-Path $cfgDir "hardware_settings_config.xml"

    $isModern = ($ChosenPreset -eq "ModernDX11")
    $width    = if ($isModern) { "1920" } else { "1280" }
    $height   = if ($isModern) { "1080" } else { "720" }
    $fullscr  = if ($isModern) { "true" } else { "false" }
    $msaa     = if ($isModern) { "4xmsaa" } else { "off" }
    $forceDx9 = if ($isModern) { "false" } else { "true" }

    Write-Info "Applying hardware preset: $ChosenPreset (${width}x${height}, fullscreen=$fullscr, forcedx9=$forceDx9, msaa=$msaa, software audio, workerMap4Core.xml)"

    if (-not (Test-Path $cfgPath)) {
        $freshXml = @"
<?xml version="1.0" encoding="UTF-8" ?>
<hardware_settings_config version="46">
	<cpu>
		<threadStrategy parallelUpdateRender="true" workerMapFile="system/workerMap4Core.xml" forceFeedbackProcessor="3" dvdStorageProcessor="3" dataSetMonitorProcessor="1" renderProcessor="0" updateProcessor="2" fileStreamProcessor="3" />
	</cpu>
	<audio_card>
		<audio mixing="software" />
	</audio_card>
	<graphics_card>
		<directx forcedx9="$forceDx9" />
		<resolution width="$width" height="$height" aspect="normal" fullscreen="$fullscr" vsync="0" multisampling="$msaa">
			<refreshRate rate="60" />
		</resolution>
		<gamma level="1.0" />
	</graphics_card>
	<motion enabled="false" ip="dbox" port="20777" delay="1" extradata="0" />
</hardware_settings_config>
"@
        if ($DryRun) {
            Write-Info "[DryRun] Would create fresh $cfgPath"
            return
        }
        New-Item -ItemType Directory -Path $cfgDir -Force | Out-Null
        Set-Content -Path $cfgPath -Value $freshXml -Encoding UTF8
        Write-Ok "Created $cfgPath"
        return
    }

    if ($DryRun) {
        Write-Info "[DryRun] Would back up and update $cfgPath"
        return
    }

    $bakPath = "$cfgPath.bak"
    if (-not (Test-Path $bakPath)) {
        Copy-Item -Path $cfgPath -Destination $bakPath -Force
        Write-Info "Backed up original config to hardware_settings_config.xml.bak"
    }

    [xml]$doc = Get-Content -Path $cfgPath -Raw
    $root = $doc.hardware_settings_config

    if ($root.cpu.threadStrategy) {
        $ts = $root.cpu.threadStrategy
        $ts.SetAttribute("parallelUpdateRender", "true")
        $ts.SetAttribute("workerMapFile", "system/workerMap4Core.xml")
        $ts.SetAttribute("forceFeedbackProcessor", "3")
        $ts.SetAttribute("dvdStorageProcessor", "3")
        $ts.SetAttribute("dataSetMonitorProcessor", "1")
        $ts.SetAttribute("renderProcessor", "0")
        $ts.SetAttribute("updateProcessor", "2")
        $ts.SetAttribute("fileStreamProcessor", "3")
    }

    if ($root.audio_card.audio) {
        $root.audio_card.audio.SetAttribute("mixing", "software")
    }

    if ($root.graphics_card.directx) {
        $root.graphics_card.directx.SetAttribute("forcedx9", $forceDx9)
    }

    if ($root.graphics_card.resolution) {
        $res = $root.graphics_card.resolution
        $res.SetAttribute("width", $width)
        $res.SetAttribute("height", $height)
        $res.SetAttribute("fullscreen", $fullscr)
        $res.SetAttribute("vsync", "0")
        $res.SetAttribute("multisampling", $msaa)
    }

    if ($root.motion) {
        $root.motion.SetAttribute("enabled", "false")
    }

    $doc.Save($cfgPath)
    Write-Ok "Updated $cfgPath"
}

function Apply-XllnKeyboardPatch([string]$DllPath) {
    if (-not (Test-Path $DllPath)) {
        Write-Warn "xlive.dll not found at $DllPath; cannot apply keyboard patch."
        return
    }

    $hash = (Get-FileHash -Path $DllPath -Algorithm SHA256).Hash.ToUpperInvariant()

    if ($hash -eq $XLLN_PAT_SHA256) {
        Write-Skip "xlive.dll already has the XShowKeyboardUI submit patch applied."
        return
    }

    if ($hash -ne $XLLN_ORIG_SHA256) {
        Write-Warn "xlive.dll SHA-256 ($hash) does not match XLiveLessNess v$XLLN_VERSION. Skipping binary patch for safety."
        return
    }

    if ($DryRun) {
        Write-Info "[DryRun] Would back up xlive.dll -> xlive.dll.orig.bak and apply 30-byte XShowKeyboardUI patch."
        return
    }

    $bak = "$DllPath.orig.bak"
    if (-not (Test-Path $bak)) {
        Copy-Item -Path $DllPath -Destination $bak -Force
        Write-Info "Saved clean original XLLN binary to xlive.dll.orig.bak"
    }

    $bytes = [System.IO.File]::ReadAllBytes($DllPath)

    # 1. Expand .text VirtualSize from 0x000AAEC6 -> 0x000AB000 so stub at RVA 0xABF00 is inside .text
    $bytes[0x178] = 0x00
    $bytes[0x179] = 0xB0

    # 2. Redirect call XllnWndInputBoxOpen (RVA 0x20FDE, file 0x203DE) -> call 0xABF00
    $bytes[0x203DF] = 0x1D
    $bytes[0x203E0] = 0xAF
    $bytes[0x203E1] = 0x08

    # 3. Write 25-byte ASLR-safe stub into .text 0xCC padding at file offset 0xAB300 (RVA 0xABF00):
    #    mov dword ptr [esi],      0x3E5   ; xoverlapped->InternalLow     = ERROR_IO_PENDING
    #    mov dword ptr [esi+0x04], 0       ; xoverlapped->InternalHigh    = 0
    #    mov dword ptr [esi+0x18], 0       ; xoverlapped->dwExtendedError = 0
    #    jmp 0x333F0                       ; tail-jump to XllnWndInputBoxOpen
    [byte[]]$stub = @(
        0xC7, 0x06, 0xE5, 0x03, 0x00, 0x00,
        0xC7, 0x46, 0x04, 0x00, 0x00, 0x00, 0x00,
        0xC7, 0x46, 0x18, 0x00, 0x00, 0x00, 0x00,
        0xE9, 0xD7, 0x74, 0xF8, 0xFF
    )
    [Array]::Copy($stub, 0, $bytes, 0xAB300, $stub.Length)
    [System.IO.File]::WriteAllBytes($DllPath, $bytes)

    $newHash = (Get-FileHash -Path $DllPath -Algorithm SHA256).Hash.ToUpperInvariant()
    if ($newHash -ne $XLLN_PAT_SHA256) {
        Copy-Item -Path $bak -Destination $DllPath -Force
        throw "Patched SHA-256 verification failed ($newHash). Original xlive.dll was restored."
    }

    Write-Ok "Applied verified XShowKeyboardUI submit patch (SHA-256: $($newHash.Substring(0,16))...)"
}

function Install-XLiveLessNess([string]$TargetDir) {
    $dllPath = Join-Path $TargetDir "xlive.dll"

    if (Test-Path $dllPath) {
        $existingHash = (Get-FileHash -Path $dllPath -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($existingHash -eq $XLLN_ORIG_SHA256 -or $existingHash -eq $XLLN_PAT_SHA256) {
            Write-Skip "Official XLiveLessNess v$XLLN_VERSION xlive.dll is already installed."
            return
        }
        if (-not $DryRun) {
            Copy-Item -Path $dllPath -Destination "$dllPath.pre-xlln.bak" -Force
            Write-Info "Backed up existing xlive.dll to xlive.dll.pre-xlln.bak"
        }
    }

    if ($DryRun) {
        Write-Info "[DryRun] Would download XLiveLessNess v$XLLN_VERSION from $XLLN_URL and extract xlive.dll to $dllPath"
        return
    }

    $tmpDir = Join-Path $env:TEMP ("dirt2-xlln-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
    $zipPath = Join-Path $tmpDir "XLiveLessNess.zip"
    New-Item -ItemType Directory -Path $tmpDir -Force | Out-Null

    try {
        Write-Info "Downloading XLiveLessNess v$XLLN_VERSION from GlitchyScripts..."
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $XLLN_URL -OutFile $zipPath -UseBasicParsing

        Expand-Archive -Path $zipPath -DestinationPath $tmpDir -Force
        $foundDll = Get-ChildItem -Path $tmpDir -Filter "xlive.dll" -Recurse | Select-Object -First 1
        if (-not $foundDll) {
            throw "xlive.dll was not found inside the downloaded archive."
        }

        $dlHash = (Get-FileHash -Path $foundDll.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($dlHash -ne $XLLN_ORIG_SHA256) {
            Write-Warn "Downloaded xlive.dll SHA-256 ($dlHash) differs from expected v$XLLN_VERSION hash."
        }

        Copy-Item -Path $foundDll.FullName -Destination $dllPath -Force
        Write-Ok "Installed XLiveLessNess v$XLLN_VERSION -> $dllPath"
    } finally {
        Remove-Item -Path $tmpDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================
Write-Banner

$resolvedGameDir = Resolve-GameDirectory -InputDir $GameDir
Write-Ok "Game directory: $resolvedGameDir"

# --- STAGE 1: en-US Localization & Video Assets ---
Write-Stage "1/6" "Repairing Missing en-US Localization, Frontend & Video Assets"

$assetCopies = @(
    @{ Src = "language\language_eng.lng";            Dst = "language\language_use.lng" },
    @{ Src = "frontend\b_nonpersistent_eng.pssg";    Dst = "frontend\b_nonpersistent_use.pssg" },
    @{ Src = "frontend\b_osdPersistent_eng.pssg";    Dst = "frontend\b_osdPersistent_use.pssg" },
    @{ Src = "frontend\b_persistent_eng.pssg";       Dst = "frontend\b_persistent_use.pssg" },
    @{ Src = "video\sting.bik";                      Dst = "video\sting_us.bik" },
    @{ Src = "video\memorial.bik";                   Dst = "video\ego_sting.bik" },
    @{ Src = "video\memorial.bik";                   Dst = "video\tv_memorial.bik" },
    @{ Src = "video\attract.bik";                    Dst = "video\attract_us.bik" },
    @{ Src = "video\first_race.bik";                 Dst = "video\first_race_us.bik" },
    @{ Src = "video\tv_attract.bik";                 Dst = "video\tv_attract_us.bik" },
    @{ Src = "video\tv_first_race.bik";              Dst = "video\tv_first_race_us.bik" }
)

foreach ($item in $assetCopies) {
    Copy-IfMissing -BaseDir $resolvedGameDir -SrcRel $item.Src -DstRel $item.Dst
}

# Speech archive check (audio\speech\en.nfs)
$speechDir = Join-Path $resolvedGameDir "audio\speech"
$enNfs     = Join-Path $speechDir "en.nfs"
$rsNfs     = Join-Path $speechDir "rs.nfs"
$tmpNfs    = Join-Path $speechDir "t2604t590.tmp"

if ($FixSpeechSwap) {
    if (Test-Path $rsNfs) {
        if ($DryRun) {
            Write-Info "[DryRun] Would back up audio\speech\en.nfs and copy rs.nfs -> en.nfs for English speech."
        } else {
            if ((Test-Path $enNfs) -and (-not (Test-Path "$enNfs.bak"))) {
                Copy-Item -Path $enNfs -Destination "$enNfs.bak" -Force
            }
            Copy-Item -Path $rsNfs -Destination $enNfs -Force
            Write-Ok "Copied audio\speech\rs.nfs -> audio\speech\en.nfs (English voiceover swap)"
        }
    } else {
        Write-Warn "-FixSpeechSwap requested, but audio\speech\rs.nfs was not found."
    }
} elseif (-not (Test-Path $enNfs)) {
    # Prefer ~148 MB rs.nfs if repack left en.nfs missing alongside t2604t590.tmp (~122 MB Russian)
    if ((Test-Path $rsNfs) -and (Test-Path $tmpNfs) -and ((Get-Item $rsNfs).Length -gt 140MB)) {
        Copy-IfMissing -BaseDir $resolvedGameDir -SrcRel "audio\speech\rs.nfs" -DstRel "audio\speech\en.nfs"
        Write-Info "Detected known multi-language repack swap (rs.nfs = English 148 MB)."
    } elseif (Test-Path $rsNfs) {
        Copy-IfMissing -BaseDir $resolvedGameDir -SrcRel "audio\speech\rs.nfs" -DstRel "audio\speech\en.nfs"
    } elseif (Test-Path $tmpNfs) {
        Copy-IfMissing -BaseDir $resolvedGameDir -SrcRel "audio\speech\t2604t590.tmp" -DstRel "audio\speech\en.nfs"
    } else {
        Write-Warn "audio\speech\en.nfs is missing and no fallback speech archive was found."
    }
} else {
    Write-Skip "audio\speech\en.nfs already exists. (If voices are in Russian, re-run with -FixSpeechSwap.)"
}

# --- STAGE 2: Hardware Settings XML ---
Write-Stage "2/6" "Configuring hardware_settings_config.xml (4-Core, Software Audio, DX)"

if ($Preset -eq "Skip") {
    Write-Skip "Skipped hardware_settings_config.xml (-Preset Skip)."
} else {
    $effectivePreset = if ($Preset -eq "Auto") { Detect-BestPreset } else { $Preset }
    Update-HardwareConfig -ChosenPreset $effectivePreset
}

# --- STAGE 3: XLiveLessNess ---
Write-Stage "3/6" "Installing XLiveLessNess v$XLLN_VERSION (GFWL Replacement + LAN)"

if ($SkipXlln) {
    Write-Skip "Skipped XLiveLessNess installation (-SkipXlln)."
} else {
    Install-XLiveLessNess -TargetDir $resolvedGameDir
}

# --- STAGE 4: XShowKeyboardUI Patch ---
Write-Stage "4/6" "Patching XLiveLessNess Keyboard Input Popup (XShowKeyboardUI)"

if ($SkipKeyboardPatch) {
    Write-Skip "Skipped XShowKeyboardUI keyboard patch (-SkipKeyboardPatch)."
} else {
    Apply-XllnKeyboardPatch -DllPath (Join-Path $resolvedGameDir "xlive.dll")
}

# --- STAGE 5: Registry Key ---
Write-Stage "5/6" "Checking Windows Registry Entry"

$regKey = "HKLM:\SOFTWARE\WOW6432Node\Codemasters\DiRT2"
$existingReg = if (Test-Path $regKey) { (Get-ItemProperty -Path $regKey -ErrorAction SilentlyContinue).PATH_APPLICATION } else { $null }

if ($existingReg -eq $resolvedGameDir) {
    Write-Skip "Registry key already points to '$resolvedGameDir'."
} elseif ($SetRegistry -or (Test-IsAdmin)) {
    if (-not (Test-IsAdmin)) {
        Write-Warn "-SetRegistry requires an Administrator PowerShell prompt. Skipping registry write."
    } elseif ($DryRun) {
        Write-Info "[DryRun] Would set $regKey PATH_APPLICATION = '$resolvedGameDir', LANGUAGE = 'eng'"
    } else {
        New-Item -Path $regKey -Force | Out-Null
        Set-ItemProperty -Path $regKey -Name "PATH_APPLICATION" -Value $resolvedGameDir
        Set-ItemProperty -Path $regKey -Name "LANGUAGE" -Value "eng"
        Write-Ok "Updated registry key $regKey"
    }
} else {
    Write-Info "Registry key not set (optional for portable copies). Run PowerShell as Admin with -SetRegistry to register."
}

# --- STAGE 6: System Runtimes Check ---
Write-Stage "6/6" "Verifying Required 32-bit (SysWOW64) Runtimes"

$sysWow64 = Join-Path $env:WINDIR "SysWOW64"
$runtimeChecks = @(
    @{ Name = "OpenAL (32-bit)";            File = "OpenAL32.dll"; Url = "https://www.openal.org/downloads/" },
    @{ Name = "DirectX 9 Runtime (Jun 2010)"; File = "d3dx9_42.dll"; Url = "https://www.microsoft.com/en-us/download/details.aspx?id=8109" },
    @{ Name = "XInput 1.3 (DirectX 9)";     File = "xinput1_3.dll"; Url = "https://www.microsoft.com/en-us/download/details.aspx?id=8109" },
    @{ Name = "Visual C++ 2010 x86";        File = "msvcr100.dll"; Url = "https://aka.ms/vs/17/release/vc_redist.x86.exe" }
)

$missingRuntimes = @()
foreach ($rt in $runtimeChecks) {
    $full = Join-Path $sysWow64 $rt.File
    if (Test-Path $full) {
        Write-Ok "$($rt.Name) found ($($rt.File))"
    } else {
        Write-Warn "$($rt.Name) MISSING ($($rt.File)) -> $($rt.Url)"
        $missingRuntimes += $rt
    }
}

Write-Host ""
Write-Host "  ================================================================" -ForegroundColor DarkYellow
if ($missingRuntimes.Count -eq 0) {
    Write-Host "   PIT-STOP COMPLETE! Launch dirt2_game.exe and hit the dirt!     " -ForegroundColor Green
} else {
    Write-Host "   ALMOST READY! Install the missing runtime(s) listed above.     " -ForegroundColor Yellow
}
Write-Host "   Tip: In XLLN keyboard popups, click 'Submit' (not Enter).      " -ForegroundColor Cyan
Write-Host "  ================================================================" -ForegroundColor DarkYellow
Write-Host ""
