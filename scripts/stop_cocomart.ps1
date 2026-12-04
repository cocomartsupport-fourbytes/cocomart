$ErrorActionPreference = 'Stop'
$stateFile = Join-Path $PSScriptRoot '.runtime\remote-server.json'
if (-not (Test-Path -LiteralPath $stateFile)) {
    Write-Host 'No CocoMart remote server started by this script was recorded.'
    exit 0
}
$saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
$process = Get-CimInstance Win32_Process -Filter "ProcessId=$($saved.pid)" -ErrorAction SilentlyContinue
if ($process) {
    if ($process.CommandLine -notmatch 'waitress-serve' -or $process.CommandLine -notmatch 'app:app' -or $process.CommandLine -notmatch '5002') {
        throw 'The recorded PID now belongs to another process. Nothing was stopped.'
    }
    Stop-Process -Id $saved.pid
    Write-Host 'Stopped the CocoMart remote server on port 5002.'
}
Remove-Item -LiteralPath $stateFile
Write-Host 'Tailscale Serve configuration was left in place. Use tailscale serve off only if you want to remove that configuration.'
