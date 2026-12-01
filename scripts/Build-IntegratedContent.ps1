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

function Get-RelativeHref([string]$FromFile, [string]$TargetFile) {
  $fromDirectory = Split-Path $FromFile -Parent
  if ([string]::IsNullOrEmpty($fromDirectory)) { $fromDirectory = "." }
  return ([System.IO.Path]::GetRelativePath($fromDirectory, $TargetFile) -replace "\\", "/")
}

function Get-LibraryCards([string]$Locale) {
  $source = [System.IO.File]::ReadAllText((Join-Path $repoRoot "_includes/library-cards.html"))
  $sectionStart = $source.IndexOf('<section class="home-library"')
  if ($sectionStart -lt 0) { throw "Could not find the library cards template." }
  $assignments = $source.Substring(0, $sectionStart)
  $template = [regex]::Match($source.Substring($sectionStart), '(?s)^<section class="home-library".*?</section>').Value
  if (-not $template) { throw "Could not read the library cards template markup." }

  $branch = switch ($Locale) {
    "zh" { [regex]::Match($assignments, "(?s)\{% if page\.locale == 'zh' %\}(.*?)\{% elsif page\.locale == 'fr' %\}").Groups[1].Value }
    "fr" { [regex]::Match($assignments, "(?s)\{% elsif page\.locale == 'fr' %\}(.*?)\{% else %\}").Groups[1].Value }
    default { [regex]::Match($assignments, "(?s)\{% else %\}(.*?)\{% endif %\}").Groups[1].Value }
  }
  $values = @{}
  foreach ($match in [regex]::Matches($branch, "\{% assign ([A-Za-z0-9_]+) = '([^']*)' %\}")) {
    $values[$match.Groups[1].Value] = $match.Groups[2].Value
  }
  foreach ($key in $values.Keys) { $template = $template.Replace("{{ $key }}", [System.Net.WebUtility]::HtmlEncode($values[$key])) }
  if ($template -match "\{%|\{\{") { throw "The generated library cards contain unresolved Liquid variables for locale '$Locale'." }
  return $template
}

function Get-HomeHero([string]$Locale) {
  switch ($Locale) {
    "zh" { return @'
<section class="project-hero" aria-labelledby="hero-title"><div class="hero-orbit hero-orbit-one"></div><div class="hero-orbit hero-orbit-two"></div><div class="hero-orbit hero-orbit-three"></div><div class="hero-copy"><p class="hero-eyebrow">以学生为中心的机会指导</p><h1 id="hero-title">机会公平<br><span>引擎</span> 文档</h1><p class="hero-description">面向产品规划、学生指南、架构说明和实现材料，帮助把分散的机会信息转化为更清晰的路径。</p></div><div class="hero-stamp" aria-hidden="true"><span>O</span><small>OEE / 2026</small></div></section>
'@ }
    "fr" { return @'
<section class="project-hero" aria-labelledby="hero-title"><div class="hero-orbit hero-orbit-one"></div><div class="hero-orbit hero-orbit-two"></div><div class="hero-orbit hero-orbit-three"></div><div class="hero-copy"><p class="hero-eyebrow">Guidance centrée sur les élèves</p><h1 id="hero-title">Documentation du<br><span>moteur</span> d’équité</h1><p class="hero-description">Plans produit, guides pour les élèves, notes d’architecture et supports d’implémentation pour transformer l’information dispersée en un chemin plus clair.</p></div><div class="hero-stamp" aria-hidden="true"><span>O</span><small>OEE / 2026</small></div></section>
'@ }
    default { return @'
<section class="project-hero" aria-labelledby="hero-title"><div class="hero-orbit hero-orbit-one"></div><div class="hero-orbit hero-orbit-two"></div><div class="hero-orbit hero-orbit-three"></div><div class="hero-copy"><p class="hero-eyebrow">Student-centered opportunity guidance</p><h1 id="hero-title">Opportunity Equity Engine<br><span>documentation</span></h1><p class="hero-description">Practical product plans, student guides, architecture notes, and implementation materials for turning scattered opportunities into a clearer path.</p></div><div class="hero-stamp" aria-hidden="true"><span>O</span><small>OEE / 2026</small></div></section>
'@ }
  }
}

function Get-DocumentLibraryNav([string]$Locale, [string]$CurrentFile, [object[]]$Catalog) {
  $labels = if ($Locale -eq "zh") {
    @{ "00-start-here"="从这里开始"; "01-initiative"="项目倡议与愿景"; "02-architecture"="架构"; "03-student-guides"="学生指南"; "04-delivery"="交付计划"; "05-build"="构建指南"; "06-demo"="演示交付物"; "07-research-and-validation"="研究与验证"; "08-student-toolkit"="学生工具箱"; "09-showcase-and-reflection"="展示与反思"; "10-opportunity-sources"="机会资源" }
  } elseif ($Locale -eq "fr") {
    @{ "00-start-here"="Commencer ici"; "01-initiative"="Initiative et vision"; "02-architecture"="Architecture"; "03-student-guides"="Guides pour les élèves"; "04-delivery"="Plan de livraison"; "05-build"="Guide de construction"; "06-demo"="Livrables de démonstration"; "07-research-and-validation"="Recherche et validation"; "08-student-toolkit"="Boîte à outils des élèves"; "09-showcase-and-reflection"="Présentation et réflexion"; "10-opportunity-sources"="Ressources d’opportunités" }
  } else {
    @{ "00-start-here"="Start here"; "01-initiative"="Initiative and vision"; "02-architecture"="Architecture"; "03-student-guides"="Student guides"; "04-delivery"="Delivery plan"; "05-build"="Build guide"; "06-demo"="Demo deliverables"; "07-research-and-validation"="Research and validation"; "08-student-toolkit"="Student toolkit"; "09-showcase-and-reflection"="Showcase and reflection"; "10-opportunity-sources"="Opportunity resources" }
  }
  $label = if ($Locale -eq "zh") { "机会公平引擎" } elseif ($Locale -eq "fr") { "MOTEUR D’ÉQUITÉ DES OPPORTUNITÉS" } else { "OPPORTUNITY EQUITY ENGINE" }
  $html = "<aside class=`"document-library-nav`" aria-label=`"$label`"><p class=`"document-library-nav-label`">$label</p>"
  foreach ($folder in $labels.Keys | Sort-Object) {
    $html += "<section class=`"document-library-group`"><h2><span class=`"document-library-category`">$($labels[$folder])</span></h2>"
    $pages = @($Catalog | Where-Object { $_.Folder -eq $folder -and $_.Locale -eq $Locale } | Sort-Object Title)
    foreach ($page in $pages) {
      $href = Get-RelativeHref $CurrentFile $page.Output
      $active = if ($page.Output -eq $CurrentFile) { ' class="active" aria-current="page"' } else { "" }
      $html += "<a$active href=`"$href`">$([System.Net.WebUtility]::HtmlEncode($page.Title))</a>"
    }
    $html += "</section>"
  }
  return "$html</aside>"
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
  $encodedTitle = [System.Net.WebUtility]::HtmlEncode($title)
  if ($IsHome) {
    $cards = Get-LibraryCards $locale
    $hero = Get-HomeHero $locale
    $page = "<div data-integrated-content data-page-title=`"$encodedTitle`" data-locale=`"$locale`" class=`"integrated-oee-home`"><div class=`"home-page`"><main class=`"site-main`"><div class=`"content-shell`">$hero<div class=`"home-content`">$cards`n$html`n</div></div></main></div></div>"
  } else {
    $up = [regex]::Match($RelativeOutput, '[^/]+(?=/|$)').Value
    $rootHref = Get-RelativeHref $RelativeOutput "index.html"
    $nav = Get-DocumentLibraryNav $locale $RelativeOutput $script:DocumentCatalog
    $breadcrumbLabel = if ($locale -eq "zh") { "文档路径" } elseif ($locale -eq "fr") { "Fil d’Ariane de la documentation" } else { "Document breadcrumb" }
    $projectLabel = if ($locale -eq "zh") { "机会公平引擎" } elseif ($locale -eq "fr") { "Moteur d’équité des opportunités" } else { "Opportunity Equity Engine" }
    $libraryLabel = if ($locale -eq "zh") { "项目" } elseif ($locale -eq "fr") { "Projet" } else { "Project" }
    $tocLabel = if ($locale -eq "zh") { "本页内容" } elseif ($locale -eq "fr") { "SUR CETTE PAGE" } else { "ON THIS PAGE" }
    $tocAria = if ($locale -eq "zh") { "本页导航" } elseif ($locale -eq "fr") { "Navigation de la page" } else { "On this page" }
    $page = "<div data-integrated-content data-page-title=`"$encodedTitle`" data-locale=`"$locale`"><main class=`"site-main`"><div class=`"content-shell document-shell`"><div class=`"document-reader`"><aside class=`"document-toc`" data-document-toc aria-label=`"$tocAria`"><p class=`"document-toc-label`">$tocLabel</p><nav class=`"document-toc-nav`" data-toc-list></nav></aside><div class=`"document-column`"><nav class=`"document-breadcrumb`" aria-label=`"$breadcrumbLabel`"><a href=`"https://andyxuan.ca/`">$libraryLabel</a><span class=`"document-breadcrumb-separator`" aria-hidden=`"true`">/</span><a href=`"$rootHref`">$projectLabel</a><span class=`"document-breadcrumb-separator`" aria-hidden=`"true`">/</span><span class=`"document-breadcrumb-current`" aria-current=`"page`">$encodedTitle</span></nav><article class=`"document-content`">$html</article></div>$nav</div></div></main></div>"
  }
  [System.IO.File]::WriteAllText($outFile, $page, [System.Text.UTF8Encoding]::new($false))
}

$script:DocumentCatalog = @()
$markdownPages = @()
Get-ChildItem -LiteralPath (Join-Path $repoRoot "docs") -Recurse -File -Filter "*.md" | ForEach-Object {
  $relative = [System.IO.Path]::GetRelativePath($repoRoot, $_.FullName) -replace "\\", "/"
  $metadata = Get-FrontMatter ([System.IO.File]::ReadAllText($_.FullName))
  $script:DocumentCatalog += [pscustomobject]@{ Source=$_.FullName; Output=($relative -replace '\.md$', '.html'); Locale=($(if ($metadata.locale) { $metadata.locale } else { "en" })); Title=($(if ($metadata.title) { $metadata.title } else { $_.BaseName })); Folder=$_.Directory.Name }
  $markdownPages += $_
}
Get-ChildItem -LiteralPath $repoRoot -File -Filter "index*.md" | ForEach-Object {
  $name = $_.Name -replace '\.md$', '.html'
  Convert-Page $_.FullName $name $true
}
foreach ($markdownPage in $markdownPages) {
  $relative = [System.IO.Path]::GetRelativePath((Join-Path $repoRoot "docs"), $markdownPage.FullName)
  $relative = $relative -replace '\.md$', '.html'
  Convert-Page $markdownPage.FullName (Join-Path "docs" $relative) $false
}

# Keep the child design system inside the content fragment and let the parent theme drive dark mode.
$css = [System.IO.File]::ReadAllText((Join-Path $repoRoot "assets/css/style.scss"))
$css = [regex]::Replace($css, '(?ms)^---[ \t]*\r?\n.*?^---[ \t]*\r?\n', "")
$css = $css.Replace(":root", ":scope").Replace('[data-theme="dark"] body', ':scope[data-theme="dark"]')
# Embedded pages use the parent site's container (--max-width with the gutter) so every andyxuan.ca page shares one width.
# These rules are added only to the integrated output; the standalone GitHub Pages site keeps its own widths.
$css += @'

@media (min-width: 1181px) {
  .home-page .site-main > .content-shell { width: min(var(--max-width), calc(100% - var(--site-gutter))); max-width: none; }
}
.document-shell { width: min(var(--max-width), calc(100% - var(--site-gutter))); max-width: none; }
@media (max-width: 780px) {
  .document-shell { width: min(var(--max-width), calc(100% - var(--site-gutter-mobile))); }
}
'@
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
