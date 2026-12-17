param(
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'dist')
)

$ErrorActionPreference = 'Stop'
$addonDirectory = Split-Path -Parent $PSScriptRoot
$addonName = 'ForeverQuestAdvisor'
$toc = Join-Path $addonDirectory "$addonName.toc"
$versionLine = Select-String -LiteralPath $toc -Pattern '^## Version:\s+([0-9]+\.[0-9]+\.[0-9]+(?:-[A-Za-z0-9.-]+)?)\s*$' |
    Select-Object -First 1
if (-not $versionLine) { throw 'Set a semantic version in ForeverQuestAdvisor.toc.' }
$version = $versionLine.Matches[0].Groups[1].Value
if (-not (Select-String -LiteralPath $toc -Pattern '^## Interface:\s+16001\s*$' -Quiet)) {
    throw 'Check the Forever interface number before publishing this build.'
}

$files = @("$addonName.toc", 'Localization.lua', 'WorldLandmarks.lua', 'Travel.lua', 'MapOverlays.lua', 'Map.lua', 'Minimap.lua', 'QuestDB.lua', 'LootData.lua', 'LootGuide.lua', 'Loot-LICENSE.txt', 'tools/import_loot.py', 'QuestRewards.lua', 'Farms.lua', 'Market.lua', 'Whispers.lua', 'ChatMedia.lua', 'WorldBuffs.lua', 'Damage.lua', 'Events.lua', 'Legacy.lua', 'Advisor.lua', 'Targets.lua',
    'WinterSnow.tga', 'WinterForest.tga', 'WinterTrim.tga', 'WinterGift.tga', 'XPBadge.tga', 'RouteArrow.tga', 'AtlasParchment.tga', 'AtlasPlayer.tga',
    'AtlasQuestTurnIn.tga', 'AtlasQuestAvailable.tga', 'AtlasQuestActive.tga', 'AtlasPlayerPulse.tga', 'AtlasRouteRing.tga',
    'AtlasSearchArea.tga', 'AtlasObjectiveDot.tga', 'AtlasQuestBadge.tga', 'AtlasQuestBadgeSelected.tga',
    'Recipes.lua', 'Training.lua', 'Workshop.lua', 'Roads.lua', 'RoadGuide.lua', 'Roads-LICENSE.txt', 'tools/import_roads.py',
    'README.md', 'LICENSE', 'tools/hd/generate.py', 'tools/hd/casc.py',
    'tools/hd/forever-map-files.txt', 'tools/hd/OpenMap-LICENSE.txt')
foreach ($entry in Get-Content -LiteralPath $toc) {
    if ($entry -match '\.lua$' -and $files -notcontains $entry.Trim()) {
        throw "TOC module missing from release: $entry"
    }
}
foreach ($name in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $addonDirectory $name) -PathType Leaf)) {
        throw "Missing release file: $name"
    }
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$output = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
$fileName = "$addonName-$version-forever.zip"
$filePath = Join-Path $output $fileName
$staging = Join-Path $output ("{0}.tmp" -f [Guid]::NewGuid())
try {
    $archive = [IO.Compression.ZipFile]::Open($staging, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $files) {
            $entry = $archive.CreateEntry("$addonName/$name", [IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
            $source = [IO.File]::OpenRead((Join-Path $addonDirectory $name))
            try {
                $target = $entry.Open()
                try { $source.CopyTo($target) } finally { $target.Dispose() }
            } finally {
                $source.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }

    $archive = [IO.Compression.ZipFile]::OpenRead($staging)
    try {
        $expected = $files | ForEach-Object { "$addonName/$_" }
        if (Compare-Object $expected $archive.Entries.FullName) {
            throw 'Unexpected archive contents.'
        }
        foreach ($name in $files) {
            $entry = $archive.GetEntry("$addonName/$name").Open()
            try {
                if ((Get-FileHash -InputStream $entry).Hash -ne (Get-FileHash -LiteralPath (Join-Path $addonDirectory $name)).Hash) {
                    throw "Archive verification failed: $name"
                }
            } finally {
                $entry.Dispose()
            }
        }
    } finally {
        $archive.Dispose()
    }
    Move-Item -LiteralPath $staging -Destination $filePath -Force
} finally {
    if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging }
}

$checksum = (Get-FileHash -LiteralPath $filePath -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$filePath.sha256", "$checksum  $fileName`n")
Write-Output $filePath
