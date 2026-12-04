param([switch]$SkipServe)
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$backend = Join-Path $repo 'backend'
$runtime = Join-Path $PSScriptRoot '.runtime'
$python = Join-Path $backend '.venv\Scripts\python.exe'
$waitress = Join-Path $backend '.venv\Scripts\waitress-serve.exe'
$stateFile = Join-Path $runtime 'remote-server.json'
$tailscale = 'C:\Program Files\Tailscale\tailscale.exe'

if (-not (Test-Path -LiteralPath $waitress)) {
    throw 'Waitress is missing. Run backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt from the repository root.'
}
if (-not (Test-Path -LiteralPath (Join-Path $repo 'build\web\index.html'))) {
    throw 'Web build is missing. Run flutter build web from the repository root.'
}
function Get-HttpStatus([string]$url) {
    $code = & curl.exe --silent --show-error --output NUL --write-out '%{http_code}' --max-time 10 $url
    if ($LASTEXITCODE -ne 0) { return '000' }
    return $code
}
# WSL HBase REST is reached through HBASE_REST_URL in backend/.env.
# The Flask HBase health endpoint below checks the actual configured address.
New-Item -ItemType Directory -Path $runtime -Force | Out-Null
$existing = Get-NetTCPConnection -LocalPort 5002 -State Listen -ErrorAction SilentlyContinue
if ($existing) {
    if (-not (Test-Path -LiteralPath $stateFile)) { throw 'Port 5002 is occupied by a process this script did not start.' }
    $saved = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
    if ($existing.OwningProcess -ne $saved.pid) {
        $owner = Get-CimInstance Win32_Process -Filter "ProcessId=$($existing.OwningProcess)"
        if (-not $owner -or $owner.CommandLine -notmatch 'copramart\\backend\\.venv\\Scripts\\waitress-serve.exe' -or $owner.CommandLine -notmatch 'app:app') {
            throw 'Port 5002 is occupied by a different process.'
        }
        $saved.pid = $existing.OwningProcess
        $saved | ConvertTo-Json | Set-Content -LiteralPath $stateFile
    }
    Write-Host 'CocoMart remote server is already listening on 127.0.0.1:5002.'
} else {
    $process = Start-Process -FilePath $waitress -ArgumentList @('--host=127.0.0.1','--port=5002','app:app') -WorkingDirectory $backend -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $runtime 'server.out.log') -RedirectStandardError (Join-Path $runtime 'server.err.log')
    Start-Sleep -Seconds 2
    $listener = Get-NetTCPConnection -LocalPort 5002 -State Listen -ErrorAction SilentlyContinue
    if (-not $listener) { throw 'Waitress did not start. Check scripts/.runtime/server.err.log.' }
    @{ pid = $listener.OwningProcess; started = (Get-Date).ToString('o') } | ConvertTo-Json | Set-Content -LiteralPath $stateFile
}
try {
    if ((Get-HttpStatus 'http://127.0.0.1:5002/api/health/hbase') -ne '200') { throw 'HBase health is not OK.' }
    if ((Get-HttpStatus 'http://127.0.0.1:5002/') -ne '200') { throw 'Web build did not load.' }
    Write-Host 'CocoMart Web and API are healthy on http://127.0.0.1:5002.'
} catch {
    throw "CocoMart startup health check failed: $($_.Exception.Message)"
}
if (-not $SkipServe) {
    if (-not (Test-Path -LiteralPath $tailscale)) {
        Write-Warning 'Tailscale CLI was not found. Install/sign in to Tailscale, then run: tailscale serve --bg http://127.0.0.1:5002'
        exit 0
    }
    $status = & $tailscale serve status 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Could not read Tailscale Serve status: $status" }
    if (($status -join ' ') -match 'No serve config') {
        & $tailscale serve --bg http://127.0.0.1:5002
        if ($LASTEXITCODE -ne 0) { throw 'Tailscale Serve needs tailnet HTTPS permission or administrator action. Follow the URL printed above and rerun this script.' }
    } else {
        Write-Host 'Existing Tailscale Serve configuration was left unchanged:'
        $status | Write-Host
    }
    & $tailscale serve status
}
