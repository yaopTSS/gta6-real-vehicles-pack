param([string]$GameDir, [string]$VodkaDir, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')

Invoke-Main {
    Assert-GameClosed
    $f = Find-Folders $GameDir $VodkaDir -Yes:$Yes

    # Only the pack's own files go. Anything else in game\mods stays.
    foreach ($folder in @('mods', 'mods.real-vehicles-off')) {
        $dir = Join-Path $f.Game $folder
        if (!(Test-Path -LiteralPath $dir)) { continue }
        foreach ($archive in @('levels', 'packs')) {
            $tail = Join-Path $dir "$archive.o6tail"
            if (Test-FileHash $tail $PackHashes[$(if ($archive -eq 'levels') { 'levels.o6tail' } else { 'mods/packs.o6tail' })]) {
                Remove-Item -LiteralPath $tail -Force
                # The .o6meta carries this PC's timestamp, so it is recognised by its tail.
                $meta = Join-Path $dir "$archive.o6meta"
                if (Test-Path -LiteralPath $meta) { Remove-Item -LiteralPath $meta -Force }
            } elseif (Test-Path -LiteralPath $tail) {
                Write-Host (T "Kept $tail (it belongs to another mod)." "Conservé : $tail (il vient d'un autre mod).") -ForegroundColor DarkYellow
            }
        }
        foreach ($name in @('opensix-lite.txt', 'e60.engine')) {
            $p = Join-Path $dir $name
            if (Test-FileHash $p $PackHashes["mods/$name"]) { Remove-Item -LiteralPath $p -Force }
        }
        if (!(Get-ChildItem -LiteralPath $dir -Force)) { Remove-Item -LiteralPath $dir -Force }
    }

    foreach ($rel in @($LoaderRel, $LoaderOffRel)) {
        $p = Join-Path $f.Vodka $rel
        if (Test-FileHash $p $LoaderHash) { Remove-Item -LiteralPath $p -Force }
    }
    Repair-XInput $f.Game $f.Vodka
    foreach ($rel in @($RealListRel, "$RealListRel.off", $NoDamageRel)) {
        $p = Join-Path $f.Vodka $rel
        if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force }
    }

    foreach ($dir in Get-KeroseneDirs $f.Vodka) {
        $parent = Split-Path -Leaf (Split-Path -Parent $dir)
        $list = Join-Path $dir $ListName
        foreach ($p in @($list, (Join-Path $dir $ListOffName))) {
            if (Test-FileHash $p $ListHash) { Remove-Item -LiteralPath $p -Force }
        }
        if (!(Test-Path -LiteralPath $list)) {
            $backup = Find-Backup $f.Game @("$parent\Kerosene\$ListName", "vodka\$parent\Kerosene\$ListName") $ListHash
            if ($backup) { Copy-Item -LiteralPath $backup -Destination $list }
        }
    }
    Write-Host (T 'Uninstall complete. Your other mods were not touched.' 'Désinstallation terminée. Tes autres mods n''ont pas été touchés.') -ForegroundColor Green
    if (Test-Path -LiteralPath (Join-Path $f.Vodka $MenuRel)) {
        Write-Host (T 'The NS VI menu was kept, without its "Real vehicles" page. To remove it, delete scripts\ns_vi_mods.luau and the nsvi_ files in scripts\lib.' `
                      'Le menu NS VI est conservé, sans sa page « Véhicules réels ». Pour l''enlever, supprime scripts\ns_vi_mods.luau et les fichiers nsvi_ de scripts\lib.')
    }
}
