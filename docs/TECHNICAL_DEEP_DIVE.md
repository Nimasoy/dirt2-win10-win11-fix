# Technical Deep Dive — Forensic Root Causes & x86 Patch Notes

Every fix in this repository comes from real crash-dump analysis, engine state-machine inspection, and binary reverse engineering on Windows 10 (`Build 19045`) and Windows 11 (`RTX 3080`).

---

## 1. Instant Silent Crash on Launch (`0xc0000005`)

- **Symptom:** The DiRT 2 splash icon flashes for 1–2 seconds and vanishes with no error dialog and no process left in Task Manager.
- **Crash Dump Evidence (`dirt2_game.exe` v1.1.0.0):**
  - Exception: `0xc0000005` (Access Violation reading `0x00000000`)
  - Faulting address: `dirt2_game.exe+0x00d61972` (caller `dirt2_game.exe+0x364e23`)
  - Register state: `EAX` pointed to the localization key `"lng_game_title_us"`.
- **Root Cause:** On `en-US` Windows (`LCID 1033`), DiRT 2 maps its language token to `use` rather than `eng` and tries to open `language\language_use.lng`. Many European/multi-language repacks strip `language_use.lng`, leaving only `language_eng.lng` and `language_rus.lng`, causing a null-pointer dereference before the window is created.
- **Fix:** Copy `language\language_eng.lng` → `language\language_use.lng`.

---

## 2. Infinite 0% CPU Deadlock After the Intel Intro Animation

- **Symptom:** The game boots past the splash screen and Intel intro, then sits at `0%` CPU indefinitely.
- **Engine Asset Evidence:**
  - `system\render_persistent_data.xml` and `system\render_fe_non_persistent_bundle.xml` dynamically resolve:
    - `/data/frontend/b_nonpersistent_%1%.pssg`
    - `/data/frontend/b_osdPersistent_%1%.pssg`
    - `/data/frontend/b_persistent_%1%.pssg`
  - With `%1% = use` on `en-US` Windows, missing `*_use.pssg` bundles stall the async dataset loader forever.
- **Fix:** Copy all three `frontend\*_eng.pssg` files to their `*_use.pssg` equivalents.

---

## 3. Freeze on the Codemasters Legal / Copyright Screen (`StateInitialLegal`)

- **Symptom:** The game renders the black Codemasters copyright screen and freezes forever—even when GFWL is completely replaced by XLiveLessNess (ruling out GFWL!).
- **Engine State-Machine Evidence (`system\states.bin`):**
  - `StateInitialLegal` transitions to `sting_video`, which on `en-US` Windows reads the `filename_us` field (`video\sting_us.bik`), followed by `video\ego_sting.bik`, `video\attract_us.bik`, `video\first_race_us.bik`, `video\tv_attract_us.bik`, `video\tv_first_race_us.bik`, and `video\tv_memorial.bik`.
  - When `video\sting_us.bik` is missing, the state machine never receives the Bink playback-complete callback and stays pinned on the copyright screen.
- **Fix:** Clone the existing UK/EU Bink videos (`sting.bik`, `memorial.bik`, `attract.bik`, `first_race.bik`, `tv_attract.bik`, `tv_first_race.bik`) to their `_us` / stub filenames.

---

## 4. High Core-Count CPUs (>8 Threads), Unsupported Rapture3D & Legacy DX11

- **CPU Threading Bug:** `system\` only ships `workerMap.xml`, `workerMap2Core.xml`, `workerMap4Core.xml`, and `workerMap8Core.xml`. On modern 12/16/20/24-thread Windows 11 CPUs, DiRT 2's EGO Engine attempts to initialize more worker threads than any shipped map supports and crashes or stutters. Locking `workerMapFile="system/workerMap4Core.xml"` with processor affinities `0–3` makes threading rock-solid across all modern CPUs.
- **Audio Mixing Bug:** Inspecting `hardware_settings_info.xml` reveals `<unsupported type="rapture3D" voices="0" />` when Rapture3D drivers aren't installed, while default configs still request `<audio mixing="rapture3D" />`. Switching to `<audio mixing="software" />` routes cleanly through OpenAL (`voices="192"`).
- **DirectX 11 vs DirectX 9:** DiRT 2 was one of the earliest 2009 DX11 titles. Modern NVIDIA/AMD GPUs (e.g., RTX 3080) handle DX11 (`forcedx9="false"`) cleanly, whereas older Intel UHD/integrated GPUs often hang during DX11 shader init and run smoothly with `<directx forcedx9="true" />`.

---

## 5. Swapped English / Russian Speech Archives

- **Symptom:** Menus and subtitles are in English, but race engineer and festival announcer voiceovers are in Russian.
- **Root Cause:** Some repacks leave `audio\speech\en.nfs` missing or mapped to a `122 MB` temporary archive (`t2604t590.tmp`, which is Russian speech), while the `148 MB` `audio\speech\rs.nfs` actually contains the English voiceover archive.
- **Fix:** Back up `en.nfs` and copy `audio\speech\rs.nfs` → `audio\speech\en.nfs` (automated via `.\fix-dirt2.ps1 -FixSpeechSwap`).

---

## 6. XLiveLessNess v1.6.2.1 `XShowKeyboardUI` Text Input Bug (Upstream Issue #32)

- **Symptom:** Whenever DiRT 2 opens the virtual keyboard popup (e.g., entering your Driver Name or multiplayer session name), typing text and clicking **Submit** does nothing—the game ignores the text.
- **Upstream Root Cause (`xlivelessness/xlive/xshow.cpp` & `xlln/wnd-input-box.cpp` at tag `v1.6.2.1`):**
  - Export `#5216` (`XShowKeyboardUI`) invokes `XllnWndInputBoxOpen(...)` and returns `ERROR_IO_PENDING` (`0x000003E5`).
  - However, it **forgets to set `xoverlapped->InternalLow = ERROR_IO_PENDING`**.
  - On the very next frame, DiRT 2 polls `XGetOverlappedResult` / `XGetOverlappedExtendedError`, which inspects `xoverlapped->InternalLow == ERROR_IO_PENDING`. Because `InternalLow` is still `0` (`ERROR_SUCCESS`), the game immediately assumes the dialog finished with an empty string before the player even types!
- **Verified 30-Byte ASLR-Safe Binary Patch (`XLiveLessNess v1.6.2.1`):**
  - **Original `xlive.dll`:** `1,136,128 bytes` · SHA-256 `99FA0003CF00DE8FCD69F4FC9B40854FE801FEDD2CB83812BABB402487B6D280`
  - **Patched `xlive.dll`:** `1,136,128 bytes` · SHA-256 `6EF457076016B4BEE97ABFE4A4E28911C9FA8B374410CC1DC5BC91B2F2C7FABE`

  | File Offset | RVA | Change | Purpose |
  | :--- | :--- | :--- | :--- |
  | `0x00178..0x00179` | PE `.text` Header | `C6 AE` → `00 B0` | Expand `.text` `VirtualSize` from `0xAAEC6` to `0xAB000` |
  | `0x203DE..0x203E2` | `0x20FDE` | `E8 0D 24 01 00` → `E8 1D AF 08 00` | Redirect `call XllnWndInputBoxOpen` → `call 0xABF00` |
  | `0xAB300..0xAB318` | `0xABF00` | 25 bytes (replaces `0xCC` padding) | Initialize `XOVERLAPPED` fields, then tail-jump to `0x333F0` |

  **Disassembly of Stub at `RVA 0xABF00` (`esi` = `PXOVERLAPPED`):**
  ```asm
  C7 06 E5 03 00 00        mov dword ptr [esi],      0x000003E5 ; InternalLow = ERROR_IO_PENDING
  C7 46 04 00 00 00 00     mov dword ptr [esi+0x04], 0x00000000 ; InternalHigh = 0
  C7 46 18 00 00 00 00     mov dword ptr [esi+0x18], 0x00000000 ; dwExtendedError = 0
  E9 D7 74 F8 FF           jmp 0x000333F0                       ; tail-jump -> XllnWndInputBoxOpen
  ```
- **UI Note:** In `wnd-input-box.cpp`, `WM_COMMAND` handles `INPUT_BOX_BTN_BTN_SUBMIT` on button click, so always click the **Submit** button with the mouse rather than pressing `Enter`.
