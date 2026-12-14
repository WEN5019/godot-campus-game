$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$DocsDirectory = Join-Path $ProjectRoot "docs"
$HtmlPath = Join-Path $DocsDirectory "index.html"
$PckPath = Join-Path $DocsDirectory "index.pck"

if (-not (Test-Path -LiteralPath $HtmlPath) -or -not (Test-Path -LiteralPath $PckPath)) {
	throw "Godot Web export not found. Export to docs/index.html first."
}

$Html = [System.IO.File]::ReadAllText($HtmlPath)
if ($Html.Contains('"mainPack"')) {
	throw "The HTML already has a versioned mainPack. Re-export before finalizing again."
}

$BuildTag = [DateTime]::UtcNow.ToString("yyyyMMddHHmmss")
$VersionedPckName = "index-$BuildTag.pck"
$VersionedPckPath = Join-Path $DocsDirectory $VersionedPckName
Copy-Item -LiteralPath $PckPath -Destination $VersionedPckPath
$PckSize = (Get-Item -LiteralPath $VersionedPckPath).Length

$Html = [regex]::Replace(
	$Html,
	'("executable":"index")',
	('$1,"mainPack":"' + $VersionedPckName + '"'),
	1
)
$Html = [regex]::Replace(
	$Html,
	'("fileSizes":\{)',
	('$1"' + $VersionedPckName + '":' + $PckSize + ','),
	1
)

if (-not $Html.Contains('"mainPack":"' + $VersionedPckName + '"')) {
	throw "Could not set the versioned PCK path in index.html."
}

[System.IO.File]::WriteAllText($HtmlPath, $Html, [System.Text.UTF8Encoding]::new($false))
Write-Output "Web export cache-busted: $VersionedPckName ($PckSize bytes)"
