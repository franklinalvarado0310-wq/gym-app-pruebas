<#
  subir-a-pruebas.ps1 — copia la app de verdad (Proyectos\Gym\app) a la app de
  PRUEBAS, le hace los cambios de la versión de pruebas y la sube a GitHub
  (https://franklinalvarado0310-wq.github.io/gym-app-pruebas/).

  Uso (desde esta carpeta):
    powershell -ExecutionPolicy Bypass -File subir-a-pruebas.ps1 -Mensaje "Paso 25"
    powershell -ExecutionPolicy Bypass -File subir-a-pruebas.ps1 -SinSubir   (solo prepara la copia)

  Cambios de la versión de pruebas (si alguno no encuentra exactamente lo que
  busca, se para y no sube nada):
  - Claves propias de datos, ajustes y fotos: la app de pruebas y la de verdad
    están en la misma web (franklinalvarado0310-wq.github.io) y el móvil guarda
    los datos por web, no por carpeta.
  - Copia sin internet con otro nombre ("fibra-pruebas-"): el service worker de
    la app de verdad borra las copias que empiezan por "mis-entrenos-".
  - Franja "VERSIÓN DE PRUEBAS - no usar" con la fecha de la subida, nombre
    "PRUEBAS" en la ficha de instalación y la pestaña, copias de seguridad
    "PRUEBAS-fibra-a-fibra-…" y aviso para que los buscadores no la muestren.
  - Vídeos de prueba ($videos): se copian de app\media\ (allí no se suben a
    GitHub) y se ponen en la lista VIDEOS de js/guide.js, solo en pruebas.
#>
param(
  [switch]$SinSubir,
  [string]$Mensaje = ''
)
$ErrorActionPreference = 'Stop'

$Origen = 'C:\Users\Franklin\Documents\Proyectos\Gym\app'
$Destino = $PSScriptRoot
$utf8 = New-Object System.Text.UTF8Encoding($false)
$ahora = Get-Date
$sello = $ahora.ToString('yyyyMMddHHmm')
$selloTexto = $ahora.ToString('d MMM yyyy HH:mm', [Globalization.CultureInfo]'es-ES')
$selloCorto = $ahora.ToString('d MMM HH:mm', [Globalization.CultureInfo]'es-ES')

function Read-Text($path) { [IO.File]::ReadAllText($path, $utf8) }
function Write-Text($path, $text) { [IO.File]::WriteAllText($path, $text, $utf8) }

# Cambia un texto que tiene que estar exactamente $Times veces; si no, para todo.
function Set-Exact($File, $Old, $New, $Times = 1) {
  $path = Join-Path $Destino $File
  $text = Read-Text $path
  $count = ([regex]::Matches($text, [regex]::Escape($Old))).Count
  if ($count -ne $Times) { throw "En $File se esperaba encontrar $Times vez/veces «$Old» y está $count. No se sube nada." }
  Write-Text $path $text.Replace($Old, $New)
}

# Igual, con un patrón (expresión regular).
function Set-Pattern($File, $Pattern, $New) {
  $path = Join-Path $Destino $File
  $text = Read-Text $path
  $count = ([regex]::Matches($text, $Pattern)).Count
  if ($count -ne 1) { throw "En $File se esperaba encontrar 1 vez el patrón «$Pattern» y está $count. No se sube nada." }
  Write-Text $path ([regex]::Replace($text, $Pattern, $New))
}

# 1. Archivos de la app: los de APP_FILES en sw.js, más el propio sw.js.
$sw = Read-Text (Join-Path $Origen 'sw.js')
$list = [regex]::Match($sw, 'const APP_FILES = \[(.*?)\];', 'Singleline')
if (-not $list.Success) { throw 'No encuentro APP_FILES en sw.js. No se sube nada.' }
$files = @([regex]::Matches($list.Groups[1].Value, "'\./([^']+)'") | ForEach-Object { $_.Groups[1].Value }) + 'sw.js'

# Vídeos de prueba (nombre del ejercicio en Recomendados = archivo). No están
# en APP_FILES: cada uno se descarga al abrir su ficha.
$videos = [ordered]@{
  'Press banca con barra' = 'media/prueba-press-banca-barra.mp4'
  'Curl con mancuernas'   = 'media/prueba-curl-mancuernas.mp4'
  'Sentadilla con barra'  = 'media/prueba-sentadilla-barra.mp4'
  'Jalón al pecho'        = 'media/prueba-jalon-al-pecho.mp4'
  'Elevaciones laterales con mancuernas' = 'media/prueba-elevacion-lateral.mp4'
  'Prensa de piernas'     = 'media/prueba-prensa-de-piernas-2.mp4'
}
$files += @($videos.Values)
# Imagen pequeña de cada vídeo (mismo nombre, .jpg), para la tarjeta.
$files += @($videos.Values | ForEach-Object { $_ -replace '\.mp4$', '.jpg' })

# 2. Copiar la app (sobrescribe la copia anterior). Los archivos que ya no son
#    de la app se quitan; si no se pueden quitar, se avisa (no para la subida).
#    Los archivos con el mismo contenido (hash) no se vuelven a copiar: el
#    antivirus (Avast, protección contra ransomware) bloquea que se sobrescriban
#    imágenes y .txt. Los cambios de pruebas (punto 3) se hacen siempre después,
#    también en los archivos que no se han copiado.
$iguales = 0
$keep = @('subir-a-pruebas.ps1', 'LEEME.md')
foreach ($file in $files) {
  $src = Join-Path $Origen $file
  if (-not (Test-Path $src)) { throw "Falta el archivo $file en la app de verdad. No se sube nada." }
  $dst = Join-Path $Destino ($file -replace '/', '\')
  New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
  if ((Test-Path -LiteralPath $dst) -and
      (Get-FileHash -LiteralPath $src -Algorithm SHA256).Hash -eq (Get-FileHash -LiteralPath $dst -Algorithm SHA256).Hash) {
    $iguales++
    continue
  }
  try { Copy-Item $src $dst -Force }
  catch { throw "No se ha podido copiar $file (puede que lo bloquee el antivirus). No se sube nada. Error: $($_.Exception.Message)" }
}
Write-Host "Archivos idénticos que no se han vuelto a copiar: $iguales."
$wanted = @($files | ForEach-Object { (Join-Path $Destino ($_ -replace '/', '\')).ToLower() })
Get-ChildItem $Destino -Recurse -File -Force |
  Where-Object { $_.FullName -notmatch '\\\.git\\' -and $keep -notcontains $_.Name -and $wanted -notcontains $_.FullName.ToLower() } |
  ForEach-Object {
    $old = $_.FullName
    try { [IO.File]::Delete($old); Write-Host "Quitado (ya no es de la app): $old" }
    catch { Write-Warning "No se ha podido quitar $old (ya no es de la app): bórralo a mano." }
  }

# 3. Cambios de la versión de pruebas.
# Datos aparte (misma web que la app de verdad).
Set-Exact 'js/storage.js' "const STORAGE_KEY = 'gymapp:data';" "const STORAGE_KEY = 'gymapp-pruebas:data';"
Set-Exact 'js/storage.js' "const DEVICE_KEY = 'gymapp:device';" "const DEVICE_KEY = 'gymapp-pruebas:device';"
Set-Exact 'js/storage.js' "const PHOTO_DB = 'gymapp-photos';" "const PHOTO_DB = 'gymapp-pruebas-photos';"
# Copia sin internet con otro nombre, y número nuevo en cada subida.
Set-Exact 'sw.js' "const CACHE_NAME = 'mis-entrenos-' + CACHE_VERSION;" "const CACHE_NAME = 'fibra-pruebas-' + CACHE_VERSION;"
Set-Exact 'sw.js' "name.startsWith('mis-entrenos-')" "name.startsWith('fibra-pruebas-')"
Set-Pattern 'sw.js' "const CACHE_VERSION = '(v\d+)';" "const CACHE_VERSION = '`$1-p$sello';"
# Vídeos de prueba en la ficha "Ver ejercicio".
$lista = ($videos.Keys | ForEach-Object { "'$_': '$($videos[$_])'" }) -join ', '
Set-Exact 'js/guide.js' 'const VIDEOS = {};' "const VIDEOS = { $lista };"
# Copias de seguridad con otro nombre de archivo.
Set-Exact 'js/backup.js' "'fibra-a-fibra-' + W.todayISO()" "'PRUEBAS-fibra-a-fibra-' + W.todayISO()"
# Nombre en la ficha de instalación y en la pestaña.
Set-Exact 'manifest.json' '"name": "Fibra a Fibra · Gym"' '"name": "PRUEBAS · Fibra a Fibra"'
Set-Exact 'manifest.json' '"short_name": "Fibra a Fibra"' '"short_name": "PRUEBAS"'
Set-Exact 'index.html' '<title>Fibra a Fibra</title>' '<title>PRUEBAS · Fibra a Fibra</title>'
Set-Exact 'index.html' '<meta name="apple-mobile-web-app-title" content="Fibra a Fibra">' '<meta name="apple-mobile-web-app-title" content="PRUEBAS">'
Set-Exact 'index.html' '<meta charset="UTF-8">' "<meta charset=`"UTF-8`">`n  <meta name=`"robots`" content=`"noindex, nofollow`">"
# Franja naranja dentro de la barra de arriba (que se queda fija al bajar).
$banner = '<div class="test-banner" role="note" style="margin:-12px -20px 10px;padding:5px 8px;' +
  'background:#ff9800;color:#000;text-align:center;font-weight:700;font-size:13px;line-height:1.3">' +
  "VERSIÓN DE PRUEBAS - no usar · $selloCorto</div>"
Set-Exact 'index.html' '<header class="topbar">' "<header class=`"topbar`">`n    $banner"

Write-Host "Copia de pruebas preparada ($selloTexto): $($files.Count) archivos."
if ($SinSubir) { Write-Host 'No se sube (se ha pedido -SinSubir).'; exit 0 }

# 4. Commit y subida (la conexión de este PC falla a menudo: se reintenta).
Set-Location $Destino
git add -A
$texto = if ($Mensaje) { "Pruebas: $Mensaje ($selloTexto)" } else { "Pruebas ($selloTexto)" }
git commit -q -m $texto
if ($LASTEXITCODE -ne 0) { throw 'No se ha podido hacer el commit.' }
for ($i = 1; $i -le 10; $i++) {
  git push -u origin main
  if ($LASTEXITCODE -eq 0) { Write-Host 'Subida a la app de pruebas.'; exit 0 }
  Write-Host "Reintento $i…"
}
throw 'No se ha podido subir a GitHub tras 10 intentos.'
