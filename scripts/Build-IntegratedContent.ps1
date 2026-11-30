param(
  [string]$OutputDirectory = "_integration"
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$outputPath = [System.IO.Path]::GetFullPath((Join-Path $repoRoot $OutputDirectory))
if (-not $outputPath.StartsWith($repoRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
  throw "OutputDirectory must be inside the repository root."
}
$pandoc = Get-Command pandoc -ErrorAction SilentlyContinue
if (-not $pandoc) { throw "Pandoc is required to build integrated content." }

if (Test-Path $outputPath) { Remove-Item -LiteralPath $outputPath -Recurse -Force }
New-Item -ItemType Directory -Path $outputPath | Out-Null

function Get-FrontMatter([string]$Text) {
  $values = @{}
  if ($Text -match '(?s)^---\s*\r?\n(.*?)\r?\n---\s*\r?\n') {
    foreach ($line in ($Matches[1] -split "`n")) {
      if ($line -match '^([A-Za-z0-9_-]+):\s*["'']?(.*?)["'']?\s*$') { $values[$Matches[1]] = $Matches[2].Trim() }
    }
  }
  return $values
}

function Convert-Page([string]$Source, [string]$RelativeOutput, [bool]$IsHome) {
  $text = [System.IO.File]::ReadAllText($Source)
  $meta = Get-FrontMatter $text
  $title = if ($meta.title) { $meta.title } else { [System.IO.Path]::GetFileNameWithoutExtension($Source) }
  $locale = if ($meta.locale) { $meta.locale } else { "en" }
  $text = [regex]::Replace($text, '(?s)^---\s*\r?\n.*?\r?\n---\s*\r?\n', "")
  $text = [regex]::Replace($text, '(?s)\{%\s*comment\s*%\}.*?\{%\s*endcomment\s*%\}', "")
  $text = [regex]::Replace($text, '(?s)\{%\s*capture\s+canonical_source\s*%\}.*$', "")
  $temp = [System.IO.Path]::GetTempFileName()
  try {
    [System.IO.File]::WriteAllText($temp, $text, [System.Text.UTF8Encoding]::new($false))
    $html = (& $pandoc.Source --from "gfm+raw_html+pipe_tables+fenced_divs" --to html5 --wrap=none $temp | Out-String)
  } finally { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
  $html = [regex]::Replace($html, '(?i)(href\s*=\s*["''][^"'']+?)\.md([?#][^"'']*)?["'']', '$1.html$2"')
  $html = [regex]::Replace($html, '(?i)(href\s*=\s*["'']/[^"'']+?)\.md([?#][^"'']*)?["'']', '$1.html$2"')
  $outFile = Join-Path $outputPath $RelativeOutput
  New-Item -ItemType Directory -Path (Split-Path $outFile) -Force | Out-Null
  $rootClass = if ($IsHome) { "home-content" } else { "document-content" }
  $page = "<main class=`"site-main $rootClass`" data-integrated-content data-page-title=`"$([System.Net.WebUtility]::HtmlEncode($title))`" data-locale=`"$locale`">`n$html`n</main>`n"
  [System.IO.File]::WriteAllText($outFile, $page, [System.Text.UTF8Encoding]::new($false))
}

Get-ChildItem -LiteralPath $repoRoot -File -Filter "index*.md" | ForEach-Object {
  $name = $_.Name -replace '\.md$', '.html'
  Convert-Page $_.FullName $name $true
}
Get-ChildItem -LiteralPath (Join-Path $repoRoot "docs") -Recurse -File -Filter "*.md" | ForEach-Object {
  $relative = [System.IO.Path]::GetRelativePath((Join-Path $repoRoot "docs"), $_.FullName)
  $relative = $relative -replace '\.md$', '.html'
  Convert-Page $_.FullName (Join-Path "docs" $relative) $false
}

# Keep the child design system inside the content fragment and let the parent theme drive dark mode.
$css = [System.IO.File]::ReadAllText((Join-Path $repoRoot "assets/css/style.scss"))
$css = [regex]::Replace($css, '(?s)^---\s*\r?\n.*?\r?\n---\s*\r?\n', "")
$css = $css.Replace(":root", ":scope").Replace('[data-theme="dark"] body', ':scope[data-theme="dark"]')
[System.IO.File]::WriteAllText((Join-Path $outputPath "content.css"), "@scope ([data-integrated-content]) {`n$css`n}`n", [System.Text.UTF8Encoding]::new($false))

$tocScript = Join-Path $repoRoot "assets/js/document-toc.js"
if (Test-Path $tocScript) { Copy-Item -LiteralPath $tocScript -Destination (Join-Path $outputPath "content.js") }
else { [System.IO.File]::WriteAllText((Join-Path $outputPath "content.js"), "", [System.Text.UTF8Encoding]::new($false)) }

# Copy only static document assets; Markdown sources and Jekyll files stay in the child build.
$docsRoot = Join-Path $repoRoot "docs"
Get-ChildItem -LiteralPath $docsRoot -Recurse -File | Where-Object { $_.Name -ne ".gitkeep" -and $_.Extension -notin @(".md", ".html", ".liquid") } | ForEach-Object {
  $relative = [System.IO.Path]::GetRelativePath($docsRoot, $_.FullName)
  $destination = Join-Path $outputPath (Join-Path "docs" $relative)
  New-Item -ItemType Directory -Path (Split-Path $destination) -Force | Out-Null
  Copy-Item -LiteralPath $_.FullName -Destination $destination
}

Write-Host "Built integrated Opportunity Equity Engine content in $outputPath"
