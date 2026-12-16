<p align="center">
  <img src="assets/hero-banner.jpg" alt="Colin McRae: DiRT 2 — Windows 10 & Windows 11 Compatibility Fix, Keyboard Patch & LAN Playbook" width="100%" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Windows_10_%26_11-Verified-B7E818?style=for-the-badge&labelColor=141518&logo=windows&logoColor=B7E818" alt="Windows 10 & 11 Verified" />
  <img src="https://img.shields.io/badge/GFWL_Replacement-XLiveLessNess_v1.6.2.1-F59E0B?style=for-the-badge&labelColor=141518" alt="XLiveLessNess v1.6.2.1" />
  <img src="https://img.shields.io/badge/Keyboard_Popup-Patched_(30B)-22C55E?style=for-the-badge&labelColor=141518" alt="Keyboard Popup Patched" />
  <img src="https://img.shields.io/badge/Multiplayer-Home_Wi--Fi_LAN-38BDF8?style=for-the-badge&labelColor=141518" alt="Home Wi-Fi LAN" />
  <img src="https://img.shields.io/badge/License-MIT-white?style=for-the-badge&labelColor=141518" alt="MIT License" />
</p>

<h1 align="center">Colin McRae: DiRT 2 — Windows 10 &amp; 11 Ultimate Fix</h1>

<p align="center">
  <b>One-command compatibility fixer, XLiveLessNess keyboard-submit patch, and 2-player Wi-Fi LAN guide to bring the 2009 rally classic back to life on modern Windows 10 &amp; Windows 11 PCs.</b>
</p>

> [!NOTE]
> **100% Clean & Legal Repository:** This repository contains **zero** copyrighted game files, cracked binaries, or redistributed DLLs. You must supply your own installed copy of *Colin McRae: DiRT 2*. The script downloads official open-source [XLiveLessNess](https://gitlab.com/GlitchyScripts/xlivelessness) directly from GlitchyScripts and verifies SHA-256 checksums before applying any patch.

---

## What This Fixes (At a Glance)

<p align="center">
  <img src="assets/fix-pipeline.jpg" alt="5-Stage Pit-Stop Fix Pipeline" width="100%" />
</p>

| Symptom on Windows 10 / 11 | Root Cause | Automated Fix |
| :--- | :--- | :--- |
| **Splash icon flashes, then vanishes silently** | `0xc0000005` crash on `en-US` Windows looking for missing `language\language_use.lng` | Copies `language_eng.lng` → `language_use.lng` |
| **Hangs at 0% CPU after Intel intro** | Missing `en-US` frontend bundles (`b_*_use.pssg`) & `audio\speech\en.nfs` | Clones `*_eng.pssg` → `*_use.pssg` & repairs `en.nfs` |
| **Freezes forever on Codemasters copyright screen** | `StateInitialLegal` waits on missing `video\sting_us.bik` & `ego_sting.bik` (not GFWL!) | Populates all missing `_us.bik` & stub videos |
| **Instant crash on modern 12/16/24-thread CPUs** | Engine only ships worker maps up to 8 cores (`workerMap8Core.xml`) | Locks `workerMap4Core.xml` in `hardware_settings_config.xml` |
| **Silent audio / crash on startup** | Config defaults to unsupported `rapture3D` audio or unstable legacy DX11 on iGPUs | Forces `audio mixing="software"` + auto-selects DX11 (RTX/AMD) or DX9 (Intel iGPU) |
| **Menus are English, but voices are Russian** | Repack speech archive swap (`rs.nfs` = 148 MB English, `t2604t590.tmp` = 122 MB Russian) | Optional `-FixSpeechSwap` flag restores English speech |
| **GFWL dead / cannot save game** | Games for Windows – LIVE servers shut down | Installs open-source **XLiveLessNess v1.6.2.1** (`xlive.dll`) with local saves + LAN |
| **In-game keyboard popup won't submit text** | Upstream XLLN v1.6.2.1 bug (#32): `XShowKeyboardUI` doesn't set `InternalLow = ERROR_IO_PENDING` | Verified 30-byte SHA-256-checked patch (with `.orig.bak` backup) |

---

## Quick Start (2 Minutes)

### Step 1 — Make Sure Core 32-bit Runtimes Are Installed
DiRT 2 is a 32-bit DirectX 9/11 + OpenAL game. Install these official Microsoft / Creative runtimes if you haven't already (the script also checks for them automatically in Stage 6):
- [OpenAL Windows Installer (`oalinst.exe`)](https://www.openal.org/downloads/)
- [DirectX End-User Runtime (June 2010)](https://www.microsoft.com/en-us/download/details.aspx?id=8109)
- [Visual C++ Redistributable x86](https://aka.ms/vs/17/release/vc_redist.x86.exe)

### Step 2 — Run the Automated Pit-Stop Fixer
Open **PowerShell** inside this folder and run:

```powershell
# Preview everything without changing a single file (safe dry-run)
powershell -ExecutionPolicy Bypass -File .\fix-dirt2.ps1 -GameDir "D:\Colin McRae DiRT 2" -DryRun

# Apply the complete fix (auto-detects NVIDIA/AMD DX11 vs Intel iGPU DX9)
powershell -ExecutionPolicy Bypass -File .\fix-dirt2.ps1 -GameDir "D:\Colin McRae DiRT 2"
```

### Step 3 — Launch & Race!
1. Run `dirt2_game.exe` inside your game folder.
2. When the **XLiveLessNess (XLLN)** window appears:
   - Enter your **Player 1 username** (e.g., `KenBlock`).
   - Check **`Auto Login`** (and **`Live Enabled`** if playing LAN).
   - Click **Login** — the game boots straight into the DiRT Tour RV!

> [!TIP]
> **Using In-Game Keyboard Popups (Profile Name / Match Name):**
> After our keyboard patch, type your text in the XLLN popup box and **click the `Submit` button with your mouse** (do not press `Enter`).

---

## Script Options & Presets

### 1. All-in-One Fixer (`fix-dirt2.ps1`)
| Flag | Description |
| :--- | :--- |
| `-GameDir "<path>"` | Path to your DiRT 2 folder (auto-detected from Registry if omitted) |
| `-Preset Auto` | *(Default)* `ModernDX11` on NVIDIA/AMD GPUs, `LowEndDX9` on Intel integrated GPUs |
| `-Preset ModernDX11` | `1920x1080` fullscreen, DX11 (`forcedx9="false"`), `4xmsaa`, 4-core worker map, software audio |
| `-Preset LowEndDX9` | `1280x720` windowed, forced DX9 (`forcedx9="true"`), MSAA off, 4-core worker map, software audio |
| `-Preset Skip` | Keep your existing `hardware_settings_config.xml` untouched |
| `-FixSpeechSwap` | Fix Russian voiceover when menus are English (backs up `en.nfs`, copies `rs.nfs` → `en.nfs`) |
| `-SkipXlln` | Do not download/replace `xlive.dll` |
| `-SkipKeyboardPatch` | Keep unmodified XLiveLessNess `xlive.dll` |
| `-SetRegistry` | Write `HKLM:\SOFTWARE\WOW6432Node\Codemasters\DiRT2` *(requires Administrator)* |
| `-DryRun` | Print every planned action without touching disk |

### 2. Standalone Keyboard Input Patcher (`patch-xlln-keyboard.ps1`)
Already have DiRT 2 running with XLiveLessNess `v1.6.2.1` and **only** want the in-game text-input popup fix?

```powershell
# Apply verified 30-byte XShowKeyboardUI patch (saves xlive.dll.orig.bak automatically)
powershell -ExecutionPolicy Bypass -File .\patch-xlln-keyboard.ps1 -DllPath "D:\Colin McRae DiRT 2\xlive.dll"

# Check status without modifying anything
powershell -ExecutionPolicy Bypass -File .\patch-xlln-keyboard.ps1 -DllPath "D:\Colin McRae DiRT 2\xlive.dll" -VerifyOnly

# Revert cleanly to original XLiveLessNess v1.6.2.1
powershell -ExecutionPolicy Bypass -File .\patch-xlln-keyboard.ps1 -DllPath "D:\Colin McRae DiRT 2\xlive.dll" -Restore
```

---

## Local LAN Multiplayer (Win 10 ↔ Win 11 over Home Wi-Fi)

<p align="center">
  <img src="assets/lan-multiplayer.jpg" alt="DiRT 2 Local LAN Multiplayer over Home Wi-Fi" width="100%" />
</p>

Because **XLiveLessNess** emulates full GFWL LAN networking locally, two (or more!) laptops on the **same home Wi-Fi router** can race together with **zero internet servers and zero VPN/Hamachi required** — including **Windows 10 + Windows 11 cross-play**!

### Setup Checklist (Both PCs)
1. **Run the same game version & patched `xlive.dll`** on both PCs.
2. **Use different Player 1 usernames** in the XLLN window (e.g., `Player1` on Laptop A, `Player2` on Laptop B).
3. **Check `Live Enabled`** in the XLLN window on both PCs, then log in.
4. **Pick your real Wi-Fi / Ethernet adapter** in XLLN's top menu → **`Network Adapters`** *(very important if you have Docker Desktop, WSL2, or Hyper-V virtual adapters installed!)*.
5. **Allow Private-Network Firewall access** on both PCs (either click *Allow* on the Windows Defender popup, or run our helper script as Administrator):
   ```powershell
   powershell -ExecutionPolicy Bypass -File .\scripts\setup-lan-firewall.ps1 -GameDir "D:\Colin McRae DiRT 2"
   ```
   *(This also prints your exact `IPv4:39001` address in case you need Direct IP.)*

### Hosting & Joining a Race
1. **Host (PC 1):** Inside the RV → **Multiplayer** → **Local Network** → **Create Game** → pick discipline (Rally, Trailblazer, Rallycross, Landrush, Raid, Domination) & track → sit in the lobby.
2. **Guest (PC 2):** Inside the RV → **Multiplayer** → **Local Network** → **Custom Match** (or **Quick Match**) → select the host's lobby and join!
3. **Fallback — Direct IP (if router blocks Wi-Fi broadcast):**
   - On **PC 2**, `Alt+Tab` to the XLLN window, type PC 1's local IP + port into **`Direct IP Host IP:Port`** (example: `192.168.1.42:39001`), click **`Connect`**, then refresh **Custom Match** in-game.

---

## Transferring Your Working Install to Another PC (e.g. Win 10 → Win 11)

1. Copy your fixed `Colin McRae DiRT 2` folder over USB/SSD to the second PC.
2. Install **OpenAL**, **DirectX 9 (Jun 2010)**, and **VC++ 2010 x86** on the second PC.
3. Run `.\fix-dirt2.ps1 -GameDir "<new path>"` on the second PC — it will auto-detect your RTX/AMD GPU and generate a fresh `ModernDX11` `hardware_settings_config.xml` (while keeping your fixed assets and patched `xlive.dll` intact!).
4. *(Optional)* Copy `Documents\My Games\DiRT2\savegame\` if you want your career progress carried over.

---

## Technical Deep Dive

Curious how we tracked down the `0xc0000005` crash dump, decoded `system\states.bin`, and wrote the 25-byte ASLR-safe x86 stub for `XShowKeyboardUI`?

Read the full forensic breakdown in **[docs/TECHNICAL_DEEP_DIVE.md](docs/TECHNICAL_DEEP_DIVE.md)** — complete with crash offsets, PE header adjustments, SHA-256 verification hashes, and stub disassembly.

---

## Credits & Acknowledgments

- **[GlitchyScripts / XLiveLessNess](https://gitlab.com/GlitchyScripts/xlivelessness)** — Open-source Games for Windows – LIVE replacement (LGPL-2.1) that makes modern offline saves and LAN multiplayer possible.
- **[PCGamingWiki — Colin McRae: DiRT 2](https://www.pcgamingwiki.com/wiki/Colin_McRae:_DiRT_2)** — Community knowledge base for `workerMap`, OpenAL, and DirectX quirks.
- Built after a 3 AM debugging marathon across Windows 10 (Intel UHD 620) & Windows 11 (RTX 3080) — verified with real races and sibling Wi-Fi LAN sessions.

---

<p align="center">
  <b>If this brought DiRT 2 back to life on your PC, drop a ⭐ so other rally fans can find it!</b>
</p>
