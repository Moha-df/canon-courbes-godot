# Sert le dossier presentation sur http://localhost:8642 et ouvre le navigateur.
# Le jeu exporté (jeu/) ne se charge pas en ouvrant le fichier directement : il lui faut un serveur.
param([int]$Port = 8642, [string]$Page = "vulgarise.html", [switch]$SansNavigateur)

$racine = $PSScriptRoot
$types = @{
  ".html" = "text/html; charset=utf-8"; ".js" = "text/javascript"; ".css" = "text/css"
  ".wasm" = "application/wasm"; ".pck" = "application/octet-stream"; ".png" = "image/png"
  ".jpg" = "image/jpeg"; ".svg" = "image/svg+xml"; ".woff2" = "font/woff2"; ".json" = "application/json"
}

$serveur = New-Object System.Net.HttpListener
$serveur.Prefixes.Add("http://localhost:$Port/")
$serveur.Start()
Write-Host "Presentation sur http://localhost:$Port/$Page (Ctrl+C pour arreter)"
if (-not $SansNavigateur) { Start-Process "http://localhost:$Port/$Page" }

try {
  while ($serveur.IsListening) {
    $ctx = $serveur.GetContext()
    $chemin = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath.TrimStart("/"))
    if ($chemin -eq "") { $chemin = $Page }
    $fichier = [IO.Path]::GetFullPath((Join-Path $racine $chemin))
    $rep = $ctx.Response
    if ($fichier.StartsWith($racine) -and (Test-Path $fichier -PathType Leaf)) {
      $octets = [IO.File]::ReadAllBytes($fichier)
      $ext = [IO.Path]::GetExtension($fichier).ToLower()
      $rep.ContentType = if ($types.ContainsKey($ext)) { $types[$ext] } else { "application/octet-stream" }
      $rep.ContentLength64 = $octets.Length
      if ($ctx.Request.HttpMethod -ne "HEAD") {
        try { $rep.OutputStream.Write($octets, 0, $octets.Length) } catch { }  # onglet fermé pendant l'envoi
      }
    } else {
      $rep.StatusCode = 404
    }
    try { $rep.Close() } catch { }
  }
} finally {
  $serveur.Stop()
}
