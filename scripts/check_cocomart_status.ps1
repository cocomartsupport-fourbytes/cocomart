$tailscale = 'C:\Program Files\Tailscale\tailscale.exe'
foreach ($port in 5000,5001,5002) {
    $code = & curl.exe --silent --output NUL --write-out '%{http_code}' --max-time 5 "http://127.0.0.1:$port/api/health/hbase"
    if ($LASTEXITCODE -eq 0 -and $code -eq '200') { Write-Host "Port ${port}: API/HBase OK" }
    else { Write-Host "Port ${port}: unavailable (HTTP $code)" }
}
$webCode = & curl.exe --silent --output NUL --write-out '%{http_code}' --max-time 5 'http://127.0.0.1:5002/'
Write-Host "Remote Web: HTTP $webCode"
if (Test-Path -LiteralPath $tailscale) {
    & $tailscale ip -4
    & $tailscale serve status
} else {
    Write-Host 'Tailscale CLI is not installed at the default Windows path.'
}
