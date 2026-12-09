param(
    [string] $Python = 'python',
    [string] $OutputDirectory = (Join-Path $PSScriptRoot 'dist')
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$source = Join-Path $repo 'tools/hd'
$work = Join-Path ([IO.Path]::GetTempPath()) "fqa-hd-build-$([Guid]::NewGuid())"
New-Item -ItemType Directory -Path $work | Out-Null
$output = [IO.Directory]::CreateDirectory($OutputDirectory).FullName
$name = 'ForeverQuestAdvisor-HD-Setup'
$notices = Join-Path $output "$name-NOTICES.txt"
$collectNotices = @'
from importlib.metadata import distribution
from pathlib import Path
import sys

sections = [("OpenMap", Path(sys.argv[1]))]
base = Path(sys.base_prefix)
sections += [("Python", path) for path in base.glob("LICENSE*") if path.is_file()]
sections += [("Tcl/Tk", path) for path in (base / "tcl").glob("*/license.terms")]
for name in ("Pillow", "numpy", "PyInstaller"):
    package = distribution(name)
    for entry in package.files:
        if ".dist-info" in str(entry) and any(word in entry.name.lower() for word in ("license", "copying")):
            sections.append((name, package.locate_file(entry)))
notice = "\n\n".join(f"{name}\n{'=' * len(name)}\n{path.read_text(encoding='utf-8-sig', errors='replace')}"
                     for name, path in sections)
Path(sys.argv[2]).write_text(notice, encoding="utf-8")
'@
& $Python -c $collectNotices (Join-Path $source 'OpenMap-LICENSE.txt') $notices
if ($LASTEXITCODE) { throw 'Could not collect the bundled runtime licenses.' }

& $Python -m PyInstaller --noconfirm --clean --onefile --windowed --name $name `
    --distpath $output --workpath $work --specpath $work `
    --add-data "$(Join-Path $source 'forever-map-files.txt'):." `
    --add-data "${notices}:." `
    (Join-Path $source 'installer.py') | Out-Host
if ($LASTEXITCODE) { throw 'HD installer build failed.' }

$exe = Join-Path $output "$name.exe"
$hash = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
[IO.File]::WriteAllText("$exe.sha256", "$hash  $name.exe`n")
Write-Output $exe
