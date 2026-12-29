# -SourceDir: folder that already holds levels.o6tail.part1, .part2 and pack-extras.zip.
param([string]$GameDir, [string]$VodkaDir, [string]$SourceDir, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')

$PackRoot = Split-Path -Parent $PSScriptRoot
$Tmp      = Join-Path $PackRoot 'temp-download'

# Uses a copy the player already downloaded when its checksum is right, otherwise downloads
# (and resumes a download that was cut off).
function Get-PackFile([string]$Name) {
    $expected = $PackHashes[$Name]
    foreach ($dir in @($SourceDir, $PackRoot, (Split-Path -Parent $PackRoot), $Tmp, (Join-Path $env:USERPROFILE 'Downloads'))) {
        if (!$dir) { continue }
        $p = Join-Path $dir $Name
        if (Test-Path -LiteralPath $p -PathType Leaf) {
            Write-Host (T "Checking $p..." "Vérification de $p...") -ForegroundColor Gray
            if (Test-FileHash $p $expected) { return $p }
        }
    }
    New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
    $dst = Join-Path $Tmp $Name
    Write-Host (T "Downloading $Name..." "Téléchargement de $Name...") -ForegroundColor Yellow
    & curl.exe -L --fail --retry 5 --retry-delay 3 -C - --progress-bar -o $dst "$BaseUrl/$Name"
    $code = $LASTEXITCODE
    if (Test-FileHash $dst $expected) { return $dst }
    if ($code -eq 0 -or $code -eq 22 -or $code -eq 33) {
        # Complete but wrong, or not resumable: start clean next time.
        if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Force }
        throw (T "$Name is damaged. Run install.bat again to download it again." "$Name est abîmé. Relance install.bat pour le retélécharger.")
    }
    throw (T "Download of $Name was cut off (curl $code). Run install.bat again: it resumes where it stopped." `
             "Le téléchargement de $Name a été coupé (curl $code). Relance install.bat : il reprendra où il s'est arrêté.")
}

Invoke-Main {
    Write-Host '=============================================' -ForegroundColor Cyan
    Write-Host '  GTA VI Real Vehicles Pack (157) - Installer' -ForegroundColor Cyan
    Write-Host '=============================================' -ForegroundColor Cyan
    Assert-GameClosed
    $f = Find-Folders $GameDir $VodkaDir -Yes:$Yes
    $game = $f.Game; $vodka = $f.Vodka
    $modsDir = Join-Path $game 'mods'
    if (!(Test-Path -LiteralPath (Join-Path $PackRoot "menu\$MenuRel")) -or !(Test-Path -LiteralPath (Join-Path $PackRoot "menu\$RealListRel"))) {
        throw (T 'The "menu" folder is missing. Extract the whole ZIP, then run install.bat again.' 'Le dossier « menu » manque. Extrais tout le ZIP, puis relance install.bat.')
    }
    # The cars come with the NS VI menu, and the menu runs in VISE. Checked before any download.
    if (!(Test-Path -LiteralPath (Join-Path $vodka 'vise_core.dll'))) {
        throw (T "This pack needs the NS VI menu, and the menu needs VISE, which is not in $vodka. Install VISE (https://github.com/letilav0/VISE), then run install.bat again. Nothing was changed." `
                 "Ce pack a besoin du menu NS VI, et le menu a besoin de VISE, qui n'est pas dans $vodka. Installe VISE (https://github.com/letilav0/VISE), puis relance install.bat. Rien n'a été modifié.")
    }

    $expectedSize = 76155065056L
    $actualSize = (Get-Item -LiteralPath (Join-Path $game 'levels.rpf')).Length
    if ($actualSize -ne $expectedSize) {
        Write-Host (T "WARNING: levels.rpf is not the clean 1.0.2.1 file ($actualSize bytes, expected $expectedSize). The cars will probably not appear." `
                      "ATTENTION : levels.rpf n'est pas celui de la version 1.0.2.1 ($actualSize octets au lieu de $expectedSize). Les voitures n'apparaîtront sans doute pas.") -ForegroundColor Red
        if (!$Yes -and (Read-Host (T 'Install anyway? (y/N)' 'Installer quand même ? (o/N)')) -notmatch '^[yYoO]') {
            throw (T 'Cancelled, nothing was changed.' 'Annulé, rien n''a été modifié.')
        }
    }
    foreach ($place in @(@($game, 3.8GB), @($PackRoot, 4.0GB))) {
        $drive = [IO.Path]::GetPathRoot($place[0])
        if ($drive -match '^[A-Za-z]:') {
            $need = if ([IO.Path]::GetPathRoot($game) -eq [IO.Path]::GetPathRoot($PackRoot)) { 7.8GB } else { $place[1] }
            $free = (New-Object IO.DriveInfo $drive).AvailableFreeSpace
            if ($free -lt $need) {
                throw (T ("Not enough space on {0} {1:N1} GB free, {2:N1} GB needed." -f $drive, ($free / 1GB), ($need / 1GB)) `
                         ("Pas assez de place sur {0} {1:N1} Go libres, {2:N1} Go nécessaires." -f $drive, ($free / 1GB), ($need / 1GB)))
            }
        }
    }

    $part1 = Get-PackFile 'levels.o6tail.part1'
    $part2 = Get-PackFile 'levels.o6tail.part2'
    $zip   = Get-PackFile 'pack-extras.zip'

    # Everything is prepared and checked before the first installed file changes.
    New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
    $extras = Join-Path $Tmp 'extras'
    if (Test-Path -LiteralPath $extras) { Remove-Item -LiteralPath $extras -Recurse -Force }
    Expand-Archive -LiteralPath $zip -DestinationPath $extras -Force
    foreach ($rel in @('mods/packs.o6tail', 'mods/levels.o6meta', 'mods/packs.o6meta', 'mods/opensix-lite.txt', 'mods/e60.engine',
                       'vodka/xinput1_4.dll', 'vodka/mods/Kerosene/vehicles_captured.txt')) {
        if (!(Test-FileHash (Join-Path $extras $rel) $PackHashes[$rel])) { throw (T "Damaged file in pack-extras.zip: $rel" "Fichier abîmé dans pack-extras.zip : $rel") }
    }

    # An older version may have left the pack switched off under another folder name.
    $oldOff = Join-Path $game 'mods.real-vehicles-off'
    if ((Test-Path -LiteralPath $oldOff) -and !(Test-Path -LiteralPath $modsDir)) { Rename-Item -LiteralPath $oldOff -NewName 'mods' }
    New-Item -ItemType Directory -Force -Path $modsDir | Out-Null

    $levelsOut = Join-Path $modsDir 'levels.o6tail'
    $levelsReady = Test-FileHash $levelsOut $PackHashes['levels.o6tail']
    $levelsNew = "$levelsOut.new"
    if (!$levelsReady) {
        Write-Host (T 'Joining the two parts (3.6 GB)...' 'Assemblage des deux parties (3,6 Go)...') -ForegroundColor Yellow
        $out = [IO.File]::Create($levelsNew)
        try {
            foreach ($part in @($part1, $part2)) {
                $in = [IO.File]::OpenRead($part)
                try { $in.CopyTo($out, 4MB) } finally { $in.Dispose() }
            }
        } finally { $out.Dispose() }
        if (!(Test-FileHash $levelsNew $PackHashes['levels.o6tail'])) {
            Remove-Item -LiteralPath $levelsNew -Force
            throw (T 'The joined levels.o6tail is damaged. Run install.bat again.' 'Le fichier levels.o6tail assemblé est abîmé. Relance install.bat.')
        }
    }

    # Back up files of OTHER mods that are about to be replaced. The pack's own are not backed up.
    $backup = Join-Path $game ('mods-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
    # packs.o6tail is the same in every version of the pack: next to it, levels.o6tail is an older version of ours.
    $oldPack = Test-FileHash (Join-Path $modsDir 'packs.o6tail') $PackHashes['mods/packs.o6tail']
    $othersOverlay = !$levelsReady -and !$oldPack -and (Test-Path -LiteralPath $levelsOut)
    if ($othersOverlay) {
        $to = Join-Path $backup 'game-mods'
        New-Item -ItemType Directory -Force -Path $to | Out-Null
        foreach ($name in $OverlayFiles) {
            $p = Join-Path $modsDir $name
            if (Test-Path -LiteralPath $p) { Move-Item -LiteralPath $p -Destination $to }
        }
        Write-Host (T "Another OpenSix mod was installed. Its files were moved to $to" "Un autre mod OpenSix était installé. Ses fichiers sont dans $to") -ForegroundColor Yellow
    }

    if (!$levelsReady) { Move-Item -LiteralPath $levelsNew -Destination $levelsOut -Force }
    foreach ($name in @('packs.o6tail', 'levels.o6meta', 'packs.o6meta', 'opensix-lite.txt', 'e60.engine')) {
        Copy-Item -LiteralPath (Join-Path $extras "mods\$name") -Destination (Join-Path $modsDir $name) -Force
    }
    # OpenSix Lite only accepts an overlay whose .o6meta holds the date of this PC's .rpf (offset 0x10).
    foreach ($name in @('levels', 'packs')) {
        $ft    = (Get-Item -LiteralPath (Join-Path $game "$name.rpf")).LastWriteTimeUtc.ToFileTimeUtc()
        $meta  = Join-Path $modsDir "$name.o6meta"
        $bytes = [IO.File]::ReadAllBytes($meta)
        [Array]::Copy([BitConverter]::GetBytes([int64]$ft), 0, $bytes, 16, 8)
        [IO.File]::WriteAllBytes($meta, $bytes)
    }

    # Loader: Vodka loads every DLL in its mods folder. xinput1_4.dll stays VISE's.
    Repair-XInput $game $vodka
    New-Item -ItemType Directory -Force -Path (Join-Path $vodka 'mods') | Out-Null
    Copy-Item -LiteralPath (Join-Path $extras 'vodka\xinput1_4.dll') -Destination (Join-Path $vodka $LoaderRel) -Force
    $offLoader = Join-Path $vodka $LoaderOffRel
    if (Test-Path -LiteralPath $offLoader) { Remove-Item -LiteralPath $offLoader -Force }

    # The cars are listed in the NS VI menu only. Older versions replaced Kerosene's list: put the player's own back.
    foreach ($dir in Get-KeroseneDirs $vodka) {
        $list = Join-Path $dir $ListName
        $offList = Join-Path $dir $ListOffName
        if (Test-FileHash $offList $ListHash) { Remove-Item -LiteralPath $offList -Force }
        if (Test-FileHash $list $ListHash) {
            $parent = Split-Path -Leaf (Split-Path -Parent $dir)
            $mine = Find-Backup $game @("$parent\Kerosene\$ListName", "vodka\$parent\Kerosene\$ListName") $ListHash
            if ($mine) { Copy-Item -LiteralPath $mine -Destination $list -Force } else { Remove-Item -LiteralPath $list -Force }
        }
    }
    Install-Menu $PackRoot $vodka $backup
    Remove-Item -LiteralPath $Tmp -Recurse -Force

    Write-Host ''
    Write-Host (T 'DONE! The 157 real vehicles are installed.' 'TERMINÉ ! Les 157 véhicules réels sont installés.') -ForegroundColor Green
    Write-Host "  VODKA: $vodka"
    if (Test-Path -LiteralPath (Join-Path $vodka 'vise_core.dll')) {
        if (Test-Path -LiteralPath (Join-Path $vodka 'xinput1_4.dll')) {
            Write-Host (T '  VISE: its files were left in place.' '  VISE : ses fichiers sont restés en place.') -ForegroundColor Green
        }
    }
    if ($f.Config -and $f.Config.launch -and $f.Config.launch.disableNativeMods) {
        Write-Host (T '  IMPORTANT: turn ON "Native mods" in the Vodka launcher (Mods page), or the cars will not load.' `
                      '  IMPORTANT : active « Native mods » dans le launcher Vodka (page Mods), sinon les voitures ne se chargent pas.') -ForegroundColor Red
    }
    Write-Host ''
    Write-Host (T 'To get a car in the game:' 'Pour faire apparaître une voiture en jeu :') -ForegroundColor Cyan
    Write-Host (T '  Press F12 (NS VI menu) > Vehicles > Spawn Vehicle > Real vehicles, then pick a car.' '  Appuie sur F12 (menu NS VI) > Véhicules > Spawn Véhicule > Véhicules réels, puis choisis une voiture.')
    Write-Host (T '  The spawn ID of every car is in VEHICLES.md (example: tempesta = Lamborghini Huracan).' `
                  '  Le nom (Spawn ID) de chaque voiture est dans VEHICLES.md (exemple : tempesta = Lamborghini Huracan).')
    Write-Host (T '  Cars look low quality? Raise "High-detail vehicles" in the Vodka settings to 8.' `
                  '  Voitures de mauvaise qualité ? Monte « Vehicle HD Count » à 8 dans les réglages de Vodka.')
}
