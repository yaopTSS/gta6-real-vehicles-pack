param([string]$GameDir, [string]$VodkaDir, [switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')

Invoke-Main {
    Assert-GameClosed
    $f = Find-Folders $GameDir $VodkaDir -Yes:$Yes
    $on  = Join-Path $f.Vodka $LoaderRel
    $off = Join-Path $f.Vodka $LoaderOffRel
    # Without this list the NS VI menu hides its "Real vehicles" page.
    $realList = Join-Path $f.Vodka $RealListRel

    if (Test-Path -LiteralPath $on) {
        # Without its loader the overlay is never read, so the game uses its stock cars.
        Move-Item -LiteralPath $on -Destination $off -Force
        if (Test-Path -LiteralPath $realList) { Move-Item -LiteralPath $realList -Destination "$realList.off" -Force }
        foreach ($dir in Get-KeroseneDirs $f.Vodka) {
            $list = Join-Path $dir $ListName
            if (Test-FileHash $list $ListHash) { Move-Item -LiteralPath $list -Destination (Join-Path $dir $ListOffName) -Force }
        }
        Write-Host (T 'Real vehicles are now OFF (stock GTA VI cars).' 'Véhicules réels DÉSACTIVÉS (voitures d''origine de GTA VI).') -ForegroundColor Yellow
    } elseif (Test-Path -LiteralPath $off) {
        Move-Item -LiteralPath $off -Destination $on
        if (Test-Path -LiteralPath "$realList.off") { Move-Item -LiteralPath "$realList.off" -Destination $realList -Force }
        foreach ($dir in Get-KeroseneDirs $f.Vodka) {
            $saved = Join-Path $dir $ListOffName
            if (Test-Path -LiteralPath $saved) { Move-Item -LiteralPath $saved -Destination (Join-Path $dir $ListName) -Force }
        }
        Write-Host (T 'Real vehicles are now ON.' 'Véhicules réels ACTIVÉS.') -ForegroundColor Green
    } else {
        throw (T 'The pack is not installed in this VODKA folder (or an old version is). Run install.bat first.' `
                 'Le pack n''est pas installé dans ce dossier VODKA (ou c''est une ancienne version). Lance d''abord install.bat.')
    }
}
