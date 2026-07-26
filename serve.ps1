param(
  [int]$Port = 8080
)

$root = $PSScriptRoot
$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
$listener.Start()
Write-Host "Serving $root at http://localhost:$Port/ (Ctrl+C to stop)"

$mime = @{
  ".html" = "text/html"; ".css" = "text/css"; ".js" = "application/javascript";
  ".svg"  = "image/svg+xml"; ".jpg" = "image/jpeg"; ".jpeg" = "image/jpeg"; ".png" = "image/png";
  ".json" = "application/json"; ".xml" = "application/xml"; ".txt" = "text/plain"; ".ico" = "image/x-icon"
}

try {
  while ($listener.IsListening) {
    $context = $listener.GetContext()
    $req = $context.Request
    $res = $context.Response
    try {
      $localPath = [Uri]::UnescapeDataString($req.Url.LocalPath).TrimStart('/')
      if ([string]::IsNullOrEmpty($localPath)) { $localPath = "index.html" }

      $filePath = Join-Path $root $localPath
      $fullRoot = (Resolve-Path $root).Path
      $isInsideRoot = $false
      if (Test-Path $filePath) {
        $fullFile = (Resolve-Path $filePath).Path
        $isInsideRoot = $fullFile.StartsWith($fullRoot, [StringComparison]::OrdinalIgnoreCase)
      }

      if ($isInsideRoot -and (Test-Path $filePath) -and -not (Get-Item $filePath).PSIsContainer) {
        $ext = [System.IO.Path]::GetExtension($filePath)
        $bytes = [System.IO.File]::ReadAllBytes($filePath)
        $res.StatusCode = 200
        $res.ContentType = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { "application/octet-stream" }
      } else {
        $notFoundPath = Join-Path $root "404.html"
        $bytes = [System.IO.File]::ReadAllBytes($notFoundPath)
        $res.StatusCode = 404
        $res.ContentType = "text/html"
      }

      $res.ContentLength64 = $bytes.Length
      $res.OutputStream.Write($bytes, 0, $bytes.Length)
    } finally {
      $res.OutputStream.Close()
    }
  }
} finally {
  $listener.Stop()
}
