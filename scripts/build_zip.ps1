# Builds a clean CurseForge-ready zip in .release/SpellFlavor-<version>.zip
# Usage: .\scripts\build_zip.ps1

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$repoRoot = Split-Path -Parent $PSScriptRoot
$addonSrc = Join-Path $repoRoot "SpellFlavor"
$tocPath  = Join-Path $addonSrc "SpellFlavor.toc"

if (-not (Test-Path $tocPath)) {
    throw "Could not find $tocPath"
}

$versionLine = Select-String -Path $tocPath -Pattern "^## Version:\s*(.+)$" | Select-Object -First 1
$version = if ($versionLine) { $versionLine.Matches[0].Groups[1].Value.Trim() } else { "dev" }

$releaseDir = Join-Path $repoRoot ".release"
$stageDir   = Join-Path $releaseDir "stage"
$stageAddon = Join-Path $stageDir "SpellFlavor"
$zipPath    = Join-Path $releaseDir ("SpellFlavor-" + $version + ".zip")

if (Test-Path $stageDir) { Remove-Item -Recurse -Force $stageDir }
if (Test-Path $zipPath)  { Remove-Item -Force $zipPath }

New-Item -ItemType Directory -Path $stageAddon -Force | Out-Null

# Copy addon files
Copy-Item -Path (Join-Path $addonSrc "*") -Destination $stageAddon -Recurse -Force

# Include license & docs inside the packaged addon folder
foreach ($doc in @("LICENSE", "README.md", "CHANGELOG.md")) {
    $docPath = Join-Path $repoRoot $doc
    if (Test-Path $docPath) {
        Copy-Item -Path $docPath -Destination $stageAddon -Force
    }
}

Compress-Archive -Path $stageAddon -DestinationPath $zipPath -CompressionLevel Optimal
Remove-Item -Recurse -Force $stageDir

Write-Output "Built CurseForge package: $zipPath"
