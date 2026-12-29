# Shared by install.ps1, toggle.ps1 and uninstall.ps1.
$ErrorActionPreference = 'Stop'

# The release the installer downloads. When you publish new model files, change this tag
# AND scripts\pack-hashes.txt (copy the release's SHA256SUMS.txt into it).
$ReleaseTag = 'v1.1.0-wip'
$BaseUrl    = "https://github.com/yaopTSS/gta6-real-vehicles-pack/releases/download/$ReleaseTag"

# The loader goes in Vodka's own mods folder. It must NOT be named xinput1_4.dll next to
# vodka.exe: VISE needs that file, and replacing it turns VISE off.
$LoaderRel    = 'mods\opensix_lite.dll'
$LoaderOffRel = 'mods\opensix_lite.dll.off'
$ListName     = 'vehicles_captured.txt'
$ListOffName  = 'vehicles_captured.txt.real-vehicles-off'
$OverlayFiles = @('levels.o6tail', 'levels.o6meta', 'packs.o6tail', 'packs.o6meta', 'opensix-lite.txt', 'e60.engine')

$IsFrench = (Get-UICulture).TwoLetterISOLanguageName -eq 'fr'
function T([string]$En, [string]$Fr) { if ($IsFrench) { $Fr } else { $En } }

$PackHashes = @{}
foreach ($line in Get-Content -LiteralPath (Join-Path $PSScriptRoot 'pack-hashes.txt')) {
    if ($line -match '^([0-9A-Fa-f]{64})\s+(.+)$') { $PackHashes[$Matches[2].Trim()] = $Matches[1].ToUpper() }
}
$LoaderHash = $PackHashes['vodka/xinput1_4.dll']
$ListHash   = $PackHashes['vodka/mods/Kerosene/vehicles_captured.txt']

function Test-FileHash([string]$Path, [string]$Expected) {
    if (!$Expected -or !(Test-Path -LiteralPath $Path -PathType Leaf)) { return $false }
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -eq $Expected
}

function Assert-GameClosed {
    if (Get-Process -Name 'vodka', 'game_scarlett_master', 'larp' -ErrorAction SilentlyContinue) {
        throw (T 'GTA VI is running. Close the game, then start again (the Vodka launcher can stay open).' `
                 'GTA VI est en cours. Ferme le jeu puis relance (le launcher Vodka peut rester ouvert).')
    }
}

function Read-Folder([string]$Question, [string]$RequiredFile) {
    while ($true) {
        $answer = Read-Host $Question
        if ([string]::IsNullOrWhiteSpace($answer)) { throw (T 'Cancelled: no folder given.' 'Annulé : aucun dossier indiqué.') }
        $answer = $answer.Trim().Trim('"')
        if (Test-Path -LiteralPath $answer -PathType Leaf) { $answer = Split-Path -Parent $answer }
        if (Test-Path -LiteralPath (Join-Path $answer $RequiredFile)) { return $answer.TrimEnd('\') }
        Write-Host (T "  $RequiredFile is not in that folder. Try again." "  $RequiredFile n'est pas dans ce dossier. Réessaie.") -ForegroundColor Red
    }
}

# The Vodka launcher records which game folder and which vodka.exe it really starts.
function Get-LauncherPaths {
    $file = Join-Path $env:APPDATA 'app.skuza.vodka\launcher-config.json'
    if (!(Test-Path -LiteralPath $file)) { return $null }
    try { return (Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json) } catch { return $null }
}

function Select-Folder([string]$Label, [string[]]$Candidates, [string]$RequiredFile, [string]$Question, [switch]$Yes) {
    $found = @()
    foreach ($c in $Candidates) {
        if (!$c) { continue }
        $c = $c.TrimEnd('\')
        if (($found -notcontains $c) -and (Test-Path -LiteralPath (Join-Path $c $RequiredFile))) { $found += $c }
    }
    if ($found.Count -eq 0) { return Read-Folder $Question $RequiredFile }
    if ($Yes) { return $found[0] }
    Write-Host ''
    Write-Host (T "$Label found:" "$Label trouvé :") -ForegroundColor Cyan
    for ($i = 0; $i -lt $found.Count; $i++) { Write-Host "  [$($i + 1)] $($found[$i])" }
    Write-Host (T '  [O] Another folder' '  [O] Un autre dossier')
    while ($true) {
        $answer = (Read-Host (T 'Press Enter for [1]' 'Appuie sur Entrée pour [1]')).Trim()
        if ($answer -eq '') { return $found[0] }
        if ($answer -eq 'O') { return Read-Folder $Question $RequiredFile }
        $n = 0
        if ([int]::TryParse($answer, [ref]$n) -and $n -ge 1 -and $n -le $found.Count) { return $found[$n - 1] }
    }
}

function Find-Folders([string]$GameDir, [string]$VodkaDir, [switch]$Yes) {
    $config = Get-LauncherPaths
    $cfgGame = $null; $cfgVodka = $null
    if ($config -and $config.paths) {
        $cfgGame = [string]$config.paths.gameDir
        if ($config.paths.larpExe) { $cfgVodka = Split-Path -Parent ([string]$config.paths.larpExe) }
    }
    if ($GameDir) {
        if (!(Test-Path -LiteralPath (Join-Path $GameDir 'levels.rpf'))) { throw "levels.rpf: $GameDir ?" }
        $game = $GameDir.TrimEnd('\')
    } else {
        $game = Select-Folder (T 'GTA VI folder' 'Dossier GTA VI') @($cfgGame, 'C:\Games\Grand Theft Auto VI\game') 'levels.rpf' `
            (T "Drag your GTA VI 'game' folder here (the one with levels.rpf) and press Enter" `
               "Glisse ici ton dossier 'game' de GTA VI (celui avec levels.rpf) puis Entrée") -Yes:$Yes
    }
    if (!(Test-Path -LiteralPath (Join-Path $game 'packs.rpf'))) { throw (T "packs.rpf is missing in $game" "packs.rpf est absent de $game") }

    if ($VodkaDir) {
        if (!(Test-Path -LiteralPath (Join-Path $VodkaDir 'vodka.exe'))) { throw "vodka.exe: $VodkaDir ?" }
        $vodka = $VodkaDir.TrimEnd('\')
    } else {
        $vodka = Select-Folder (T 'VODKA folder' 'Dossier VODKA') @($cfgVodka, (Join-Path $env:LOCALAPPDATA 'VODKA'), (Join-Path $game 'vodka')) 'vodka.exe' `
            (T 'Drag your VODKA folder here (the one with vodka.exe) and press Enter' `
               'Glisse ici ton dossier VODKA (celui avec vodka.exe) puis Entrée') -Yes:$Yes
    }
    return [pscustomobject]@{ Game = $game; Vodka = $vodka; Config = $config }
}

# VISE keeps Kerosene in plugins\, a plain ViceHook install keeps it in mods\.
function Get-KeroseneDirs([string]$Vodka) {
    foreach ($rel in @('plugins\Kerosene', 'mods\Kerosene')) {
        $dir = Join-Path $Vodka $rel
        if (Test-Path -LiteralPath $dir -PathType Container) { $dir }
    }
}

# NS VI Mods, the mod menu that comes with the pack. nsvi_reel.luau is its list of real cars.
$MenuRel     = 'scripts\ns_vi_mods.luau'
$RealListRel = 'scripts\lib\nsvi_reel.luau'
# Keeps the pack's cars free of visible damage. It does nothing while the list above is absent.
$NoDamageRel = 'scripts\real_vehicles_pack.luau'

function Get-MenuVersion([string]$Path) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    $m = [regex]::Match([IO.File]::ReadAllText($Path), '(?m)^local VERSION = "(\d+(\.\d+){1,3})"')
    if ($m.Success) { return [version]$m.Groups[1].Value }
    return [version]'0.0'
}

# Copies the menu next to vodka.exe. A newer menu is kept: it only gets the pack's own two files.
# Files that differ are backed up first. The player's settings (scripts\.data) are never touched.
function Install-Menu([string]$PackRoot, [string]$Vodka, [string]$Backup) {
    $source = Join-Path $PackRoot 'menu'
    $installed = Get-MenuVersion (Join-Path $Vodka $MenuRel)
    $newer = $installed -and $installed -gt (Get-MenuVersion (Join-Path $source $MenuRel))
    if ($newer) {
        # An early 2.3.1 is older than 2.3.0 despite its number: it does not load nsvi_touches.
        $text = [IO.File]::ReadAllText((Join-Path $Vodka $MenuRel))
        if (!$text.Contains('nsvi_touches')) { $newer = $false }
        elseif (!$text.Contains('nsvi_reel')) {
            Write-Host (T "Your NS VI menu ($installed) is newer than the pack's and was kept, but it has no 'Real vehicles' page. Use Vehicles > Spawn Vehicle." `
                          "Ton menu NS VI ($installed) est plus récent que celui du pack : il est gardé, mais il n'a pas la page « Véhicules réels ». Passe par Véhicules > Spawn Véhicule.") -ForegroundColor Yellow
        }
    }
    foreach ($file in Get-ChildItem -LiteralPath (Join-Path $source 'scripts') -Recurse -File) {
        $rel = $file.FullName.Substring($source.Length + 1)
        if ($newer -and @($RealListRel, $NoDamageRel) -notcontains $rel) { continue }
        $dst = Join-Path $Vodka $rel
        if (Test-Path -LiteralPath $dst) {
            if (Test-FileHash $dst (Get-FileHash -LiteralPath $file.FullName).Hash) { continue }
            $to = Join-Path $Backup (Split-Path -Parent $rel)
            New-Item -ItemType Directory -Force -Path $to | Out-Null
            Copy-Item -LiteralPath $dst -Destination $to
        }
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dst) | Out-Null
        Copy-Item -LiteralPath $file.FullName -Destination $dst -Force
    }
    $off = Join-Path $Vodka "$RealListRel.off"
    if (Test-Path -LiteralPath $off) { Remove-Item -LiteralPath $off -Force }
}

function Get-Backups([string]$Game) {
    @(Get-ChildItem -LiteralPath $Game -Directory -Filter 'mods-backup-*' -ErrorAction SilentlyContinue | Sort-Object Name -Descending)
}

# Newest backed-up copy of a file that is not one of the pack's own files.
function Find-Backup([string]$Game, [string[]]$Rels, [string]$PackHash) {
    foreach ($b in Get-Backups $Game) {
        foreach ($rel in $Rels) {
            $p = Join-Path $b.FullName $rel
            if ((Test-Path -LiteralPath $p -PathType Leaf) -and !(Test-FileHash $p $PackHash)) { return $p }
        }
    }
    return $null
}

# Installer versions before 1.1 put the loader over xinput1_4.dll, which switched VISE off.
# Undo that. Any xinput1_4.dll that is not the pack's own is left alone.
function Repair-XInput([string]$Game, [string]$Vodka) {
    $chained = Join-Path $Vodka 'xinput1_4_orig.dll'
    if (Test-FileHash $chained $LoaderHash) { Remove-Item -LiteralPath $chained -Force }

    $xinput = Join-Path $Vodka 'xinput1_4.dll'
    if (!(Test-FileHash $xinput $LoaderHash)) { return }
    $backup = Find-Backup $Game @('xinput1_4.dll', 'vodka\xinput1_4.dll') $LoaderHash
    if ($backup) {
        Copy-Item -LiteralPath $backup -Destination $xinput -Force
        Write-Host (T 'Repaired: your original xinput1_4.dll (VISE / ViceHook) is back.' `
                      'Réparé : ton xinput1_4.dll d''origine (VISE / ViceHook) est remis en place.') -ForegroundColor Green
    } else {
        Remove-Item -LiteralPath $xinput -Force
        if (Test-Path -LiteralPath (Join-Path $Vodka 'vise_core.dll')) {
            Write-Host (T 'An older version of this pack had replaced VISE''s xinput1_4.dll and no backup was found. Run Install-VISE.cmd once to turn VISE back on.' `
                          'Une ancienne version du pack avait remplacé le xinput1_4.dll de VISE, sans sauvegarde. Relance Install-VISE.cmd une fois pour réactiver VISE.') -ForegroundColor Yellow
        }
    }
}

# One place to show errors, so players never see a red PowerShell stack trace.
function Invoke-Main([scriptblock]$Body) {
    try { & $Body; exit 0 }
    catch {
        Write-Host ''
        Write-Host (T "STOPPED: $($_.Exception.Message)" "ARRÊT : $($_.Exception.Message)") -ForegroundColor Red
        exit 1
    }
}
