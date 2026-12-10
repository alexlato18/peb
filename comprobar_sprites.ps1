# Ejecutar desde C:\Users\alexl\Desktop\peb (raiz Flutter).
$ErrorActionPreference = 'Stop'
$root = (Get-Location).Path
$yaml = Join-Path $root 'pubspec.yaml'
$catalog = Join-Path $root 'lib\fish\models\fish_definitions.dart'
$assets = Join-Path $root 'assets\farm\animals'
if (!(Test-Path $yaml)) { throw "No veo pubspec.yaml en $root. Abre la carpeta raiz del proyecto." }
if (!(Test-Path $catalog)) { throw "Falta el catalogo: $catalog" }
if (!(Test-Path $assets)) { throw "FALTA carpeta de sprites: $assets. Copiala desde el ZIP v5." }
$assetCount = (Get-ChildItem -Path $assets -Filter '*.png' -File).Count
Write-Host "Sprites PNG encontrados: $assetCount" -ForegroundColor Cyan
$text = Get-Content -Raw -Encoding utf8 $yaml
if ($text -notmatch '(?m)^\s*-\s*assets/farm/animals/\s*$') {
    Write-Warning "No esta registrada la linea '    - assets/farm/animals/' en pubspec.yaml"
} else { Write-Host 'Carpeta registrada en pubspec.yaml.' -ForegroundColor Green }
$catalogText = Get-Content -Raw -Encoding utf8 $catalog
$paths = [regex]::Matches($catalogText, "assetPath:\s*'([^']+)'")
$missing = @()
foreach ($m in $paths) {
  $relativePath = $m.Groups[1].Value.Replace('/', [IO.Path]::DirectorySeparatorChar)
  if (!(Test-Path (Join-Path $root $relativePath))) { $missing += $m.Groups[1].Value }
}
Write-Host "Rutas del catalogo verificadas: $($paths.Count)" -ForegroundColor Cyan
if ($missing.Count -eq 0) { Write-Host 'Todos los assets del catalogo existen.' -ForegroundColor Green }
else {
  Write-Host "FALTAN $($missing.Count) archivos del catalogo:" -ForegroundColor Red
  $missing | Select-Object -First 30 | ForEach-Object { Write-Host "  $_" -ForegroundColor Red }
}
