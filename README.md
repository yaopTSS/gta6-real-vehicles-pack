# GTA VI Real Vehicles Pack (157 Vehicles — WIP)

![Views](https://hits.sh/github.com/yaopTSS/gta6-real-vehicles-pack.svg?style=for-the-badge&label=Views&color=0e75b6)
[![Downloads](https://img.shields.io/github/downloads/yaopTSS/gta6-real-vehicles-pack/total?style=for-the-badge&logo=github&label=Downloads&color=2ea44f)](https://github.com/yaopTSS/gta6-real-vehicles-pack/releases)

![Lamborghini Huracán LP 610-4 in GTA VI](screenshots/03-huracan-mountain.jpg)

An experimental, work-in-progress **157 real-world vehicle replacement pack** for **GTA VI** running on **Vodka** via **OpenSix Lite**, with the **NS VI Mods** menu to get the cars (and custom private rims, converted lighting/glass/interiors, and the BMW M5 E60 V10 audio swap).

> **⚠️ Work-in-Progress / Known Bugs**
> This pack was built as a personal project and archived here so it isn't lost. Expect bugs and rough edges:
> - **1.1.0:** doors of `emerus`, `furia`, `vitello` and `schutzen` now open as on the game's original car (upwards for `vitello`, sideways for the other three) instead of into the body. On 25 vehicles, parts wrongly attached to the engine, a fender, the grille or a bumper are now attached to the chassis. Checked in the files, not yet in game.
> - **1.1.0:** broken windows now follow the shape of the real car instead of leaving a black panel (143 cars). Checked in the files, not yet in game. The undersized `sanchez` body is fixed.
> - **1.1.0:** panels, doors or windows vanishing or shifting when getting in or out, or after a crash: nearly every model lacked the table that ties each piece of mesh to its car part. It is now written for all cars. Checked in the files, not yet in game.
> - **1.1.0:** doors, bonnet, boot and front seats shifting when getting in, driving or after a crash: the game drives these joints to their place on its original car, but the pack had moved them. The joints are back where the game expects them; the visible bodywork is unchanged. Measured in game; the fix is checked in the files, not yet in game.
> - **1.1.0:** grille, lower bumper, wheel arches or trim vanishing when getting in: these pieces were attached to a part the game hides while the player is inside. They are now attached to the bodywork. `cypher` (BMW M3 CS G80) also gets the cabin its simplified model lacked. Fixed in the files, not yet checked in game.
> - **1.1.0:** headlight or tail light floating next to some locked cars (Audi RS7 `animus` and 13 other models): these lights were attached to the mirrors and moved with them when the game folds the mirrors. They are now fixed to the car. Two small windows attached to the wrong door (`neon`, `astron`) are fixed too. Checked in the files, not yet in game.
> - **1.1.0:** the pack's 157 vehicles no longer show crash damage (dents, scratches, detached parts, lights, wheels). Each crash damages the engine (5% for a medium hit, 12% for a big one) until it fails, handling is unchanged and dirt stays. The driver's window no longer breaks when you get out. While driving, a broken window or lost part is repaired at once; engine, tyre and dirt state are kept. Other vehicles are not affected. Needs VISE. Not yet checked in game.
> - **1.1.0:** the **NS VI Mods** menu is now required and comes with the pack (needs VISE). Its *Real vehicles* page lists all 157 cars under their real names.
> - Some vehicles still have visual, collision, LOD, or door-physics quirks in motion.
> - **Game build requirement:** Built against the **Xbox Series 1.0.2.1** base archives (`levels.rpf` / `packs.rpf`) under **Vodka 0.8.1**. The `mods\opensix_lite.dll` loader location was found and reported by Bnjah974 (issue 7). Because OpenSix Lite metadata pins the exact base archive size/header, it may not mount on a different GTA VI build.
> - Original GTA VI game files are **not** included — this only contains the OpenSix Lite overlay, loader, and NS VI menu.

---

## In-Game Screenshots

| | |
|---|---|
| ![Ferrari Portofino](screenshots/01-ferrari-portofino.jpg)<br>**Ferrari Portofino** *(Carbonizzare)* | ![Lamborghini Huracán LP 610-4](screenshots/02-lamborghini-huracan.jpg)<br>**Lamborghini Huracán LP 610-4** *(Tempesta)* |
| ![Porsche 911 GT3 (992)](screenshots/05-porsche-911-gt3-992.jpg)<br>**Porsche 911 GT3 (992)** *(Comet S2)* | ![Chevrolet Corvette C7 Stingray](screenshots/06-corvette-c7-stingray.jpg)<br>**Chevrolet Corvette C7 Stingray** *(Coquette)* |
| ![Ford Mustang Convertible (1965)](screenshots/07-mustang-1965-conv.jpg)<br>**Ford Mustang Convertible (1965)** *(Dominator Classic)* | ![Dodge Charger SRT Hellcat (2020)](screenshots/08-charger-hellcat-2020.jpg)<br>**Dodge Charger SRT Hellcat (2020)** *(Buffalo)* |
| ![BMW M3 CS G80](screenshots/09-bmw-m3-cs-g80.jpg)<br>**BMW M3 CS G80** *(Cypher)* | ![Audi RS5 Coupe (2018)](screenshots/10-audi-rs5-coupe.jpg)<br>**Audi RS5 Coupe (2018)** *(8F Drafter)* |
| ![Audi RS7 Sportback C8](screenshots/04-audi-rs7-c8.jpg)<br>**Audi RS7 Sportback C8** *(Animus)* | ![BMW M4 Competition Convertible G83](screenshots/14-bmw-m4-g83-conv.jpg)<br>**BMW M4 Competition Convertible G83** *(APOC)* |
| ![BMW M5 E60](screenshots/11-bmw-m5-e60.jpg)<br>**BMW M5 E60** *(Schafter V12)* | ![Mercedes-AMG S63 W222](screenshots/12-mercedes-s63-w222.jpg)<br>**Mercedes-AMG S63 W222** *(Schafter S)* |
| ![Ford F-150 Raptor (2018)](screenshots/15-ford-f150-raptor.jpg)<br>**Ford F-150 Raptor (2018)** *(Caracara 4x4)* | ![Mercedes-Benz G 63 AMG](screenshots/16-mercedes-g63-amg.jpg)<br>**Mercedes-Benz G 63 AMG** *(Dubsta)* |
| ![BMW X5 G05 (2024)](screenshots/13-bmw-x5-g05.jpg)<br>**BMW X5 G05 (2024)** *(Rebla GTS)* | |

---

## Included Vehicles (157)

| Category | Count |
|---|---:|
| Sedans (Original Pair: BMW M5 E60 & Mercedes-AMG S63) | 2 |
| Super | 6 |
| Sports | 11 |
| Sports Classics | 14 |
| Muscle | 15 |
| Coupes & Sedans | 44 |
| SUVs & Pickups | 42 |
| Off-Road | 10 |
| Motorcycles | 13 |
| **Total** | **157** |

👉 **[See the full list of all 157 vehicles and original mod author credits in VEHICLES.md](VEHICLES.md)**

---

## How to Install (Simple 3-Step Setup)

🇫🇷 **[Guide en français](LISEZ-MOI.md)**

### Requirements
- **GTA VI** (`1.0.2.1`) running via **[Vodka](https://github.com/skuza-oss/vodka)** 0.4.12 or newer
- **[VISE](https://github.com/letilav0/VISE)** (**required**): 1.0.1 or newer recommended (0.9.8 minimum), with `vise-menu.asi` on. Without it, `install.bat` stops and changes nothing
- **NS VI Mods** menu (**required**): it gives access to the cars. `install.bat` installs it for you
- **8 GB** of free disk space during install (~**3.7 GB** installed)
- **Close GTA VI** before running the installer (Vodka Launcher can stay open)

### Steps
1. Click the green **Code** button above → **Download ZIP**, then right-click the ZIP → **Extract All**. Do not run anything from inside the ZIP.
2. Double-click **`install.bat`**.
3. It finds your GTA VI and VODKA folders (it reads them from the Vodka launcher). Check them and press **Enter**.

You never have to copy a file into the VODKA folder yourself. If the download is cut off, run `install.bat` again: it resumes. Files you already downloaded (for example in `Downloads`) are reused.

### Spawning a car
Load your Story Mode save, press **F12** to open the NS VI menu, then **Vehicles > Spawn Vehicle > Real vehicles**: pick a category, then a car. Left and right change the variant. The search at the top of the page finds a car by its real name.

The cars also appear in traffic.

If you already have the NS VI menu, your settings, garage and favourites are kept. A newer version of the menu is kept.

### VISE
The pack no longer touches `xinput1_4.dll`, the file VISE starts from. Its loader is now `mods\opensix_lite.dll` in your VODKA folder. If an older version of this pack turned VISE off, run the new `install.bat`: it puts VISE's file back from the backup. If it finds no backup, it tells you to run `Install-VISE.cmd` once.

### Troubleshooting

| Problem | Fix |
|---|---|
| F12 does nothing | Check that VISE is installed and `vise-menu.asi` is on. With frame generation, use VISE 1.0.1 or newer and set `frame_gen_compat = safe` under `[vise]` in `vise.ini`. |
| No *Real vehicles* page | Run `install.bat` again, and check the pack is not switched off (`toggle.bat`). |
| Stock cars still appear | In the Vodka launcher, **Mods** page: turn on **Native mods** and check `opensix_lite.dll` is enabled. Then run `install.bat` again. |
| Still stock cars | `opensix-mods.log` should say `Lite: active`. `validation failed` means the game is not a clean 1.0.2.1. |
| Blurry cars, parts missing at a distance | Raise **Vehicle HD Count** to **8** in Vodka's graphics settings. |

---

## Toggling Off / Uninstalling

- **`toggle.bat`** switches between the real cars and the stock cars.
- **`uninstall.bat`** removes the pack's own files. Other mods are not touched, and the NS VI menu stays (without its *Real vehicles* page).

---

## Manual Install (Alternative)

> `install.bat` is recommended: it also syncs the `.o6meta` timestamps, without which the cars do not load.

1. From the [Releases](../../releases/latest) page, download `levels.o6tail.part1`, `levels.o6tail.part2` and `pack-extras.zip`.
2. Combine the parts:
   ```cmd
   copy /b levels.o6tail.part1 + levels.o6tail.part2 levels.o6tail
   ```
3. Extract `mods\` from `pack-extras.zip` into your GTA VI `game` folder, and put `levels.o6tail` in `game\mods\`.
4. Copy `vodka\xinput1_4.dll` from `pack-extras.zip` to the `mods` folder next to `vodka.exe` and **rename it `opensix_lite.dll`**. Do not put it next to `vodka.exe`: that breaks VISE.
5. Copy the `scripts` folder from this pack's `menu` folder next to `vodka.exe` (NS VI menu, required, needs VISE).
6. Sync the `.o6meta` timestamps in PowerShell (use your own GTA VI folder):
   ```powershell
   $g = 'C:\Games\Grand Theft Auto VI\game'; foreach ($n in 'levels','packs') { $ft = (Get-Item "$g/$n.rpf").LastWriteTimeUtc.ToFileTimeUtc(); $m = "$g/mods/$n.o6meta"; $b = [IO.File]::ReadAllBytes($m); [Array]::Copy([BitConverter]::GetBytes([int64]$ft), 0, $b, 16, 8); [IO.File]::WriteAllBytes($m, $b) }
   ```

---
## Credits & Acknowledgements

- **Original pack:** [GTA VI Real Vehicles Pack](https://github.com/Politohh/gta6-real-vehicles-pack) 1.0.0, created by **[Politohh](https://github.com/Politohh)**. Version 1.1.0 is a modified version by NS VI Mods.
- **Tools:** [OpenSix](https://github.com/OpenSix), [Vodka](https://github.com/skuza-oss/vodka), [Kerosene](https://github.com/ACDevkit/Kerosene), and [ViceHook](https://github.com/0x000NULL/vicehook).
- **NS VI Mods** menu ([ns-vi-mods.pages.dev](https://ns-vi-mods.pages.dev)). Its own credits and licences (VISE, Kerosene, gtadb.org, Noto fonts) are in [menu/CREDITS.txt](menu/CREDITS.txt).
- **Vehicle Models:** All 157 real-world vehicle models were created by talented GTA V modding community authors on GTA5-Mods.com and GTAinside.com. Individual links are listed in [VEHICLES.md](VEHICLES.md). If you are an original author and would like your model credited differently or removed, please open an issue.

---

## License

This repository is public but **not open source**. What NS VI Mods added here (its menu, and its scripts, fixes and texts for version 1.1.0) is under the [NS VI Mods licence](LICENSE.txt): free to use, but no re-upload, sale or reuse in another pack without written permission.

Politohh's original pack, the vehicle models and third-party tools are not covered: they stay with their authors, under their own terms.
