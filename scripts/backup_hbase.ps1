param(
    [string]$Distro = 'Ubuntu',
    [string]$HBaseBin = '/home/katri/hbase-2.5.15/bin/hbase',
    [switch]$CloneCheck
)

$ErrorActionPreference = 'Stop'
$tables = @('app_users', 'app_listings', 'app_reports', 'app_email_otps',
    'app_email_rate_limits', 'app_admin_audit', 'app_notifications')
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
$manifestDir = Join-Path $PSScriptRoot '.runtime\backups'
New-Item -ItemType Directory -Force -Path $manifestDir | Out-Null
$profileSource = Join-Path (Split-Path $PSScriptRoot -Parent) 'backend\.uploads\profiles'
$profileBackup = Join-Path $manifestDir "profiles_$stamp"
$profileFiles = @()
$snapshotNames = @{}

foreach ($table in $tables) {
    $snapshotName = "pit_${table}_${stamp}"
    $snapshotNames[$table] = $snapshotName
    $output = "snapshot '$table', '$snapshotName'" |
        wsl.exe -d $Distro -- $HBaseBin shell -n 2>&1
    if ($LASTEXITCODE -ne 0 -or ($output -join "`n") -match 'ERROR|Exception') {
        throw "Snapshot failed for $table. $($output -join ' ')"
    }
    Write-Host "Created snapshot $snapshotName"
}

$listed = 'list_snapshots' | wsl.exe -d $Distro -- $HBaseBin shell -n 2>&1
if ($LASTEXITCODE -ne 0) { throw 'Could not verify snapshots in HBase.' }
foreach ($snapshotName in $snapshotNames.Values) {
    if (($listed -join "`n") -notmatch [regex]::Escape($snapshotName)) {
        throw "HBase did not list snapshot $snapshotName"
    }
}

# Profile images live outside HBase; copy them with the matching snapshot set.
if (Test-Path -LiteralPath $profileSource) {
    New-Item -ItemType Directory -Force -Path $profileBackup | Out-Null
    foreach ($file in Get-ChildItem -LiteralPath $profileSource -File) {
        $target = Join-Path $profileBackup $file.Name
        Copy-Item -LiteralPath $file.FullName -Destination $target
        $profileFiles += [ordered]@{
            name = $file.Name
            sha256 = (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash.ToLowerInvariant()
        }
    }
}

$clone = $null
if ($CloneCheck) {
    $clone = "pit_restore_test_$stamp"
    $result = "clone_snapshot '$($snapshotNames['app_notifications'])', '$clone'" |
        wsl.exe -d $Distro -- $HBaseBin shell -n 2>&1
    if ($LASTEXITCODE -ne 0 -or ($result -join "`n") -match 'ERROR|Exception') {
        throw "Isolated clone failed. $($result -join ' ')"
    }
    $check = "exists '$clone'" | wsl.exe -d $Distro -- $HBaseBin shell -n 2>&1
    if ($LASTEXITCODE -ne 0 -or ($check -join "`n") -notmatch 'does exist') {
        throw "Isolated clone could not be verified: $clone"
    }
    Write-Host "Verified isolated restore clone $clone"
}

$manifest = [ordered]@{
    created_utc = (Get-Date).ToUniversalTime().ToString('o')
    method = 'HBase native snapshots'
    snapshots = $snapshotNames
    isolated_clone = $clone
    profile_images = [ordered]@{ directory = $profileBackup; files = $profileFiles }
    note = 'Snapshots are on the same HBase storage. Export off-host for disaster recovery.'
}
$manifestPath = Join-Path $manifestDir "snapshot_$stamp.json"
$manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $manifestPath -Encoding utf8
Write-Host "Manifest: $manifestPath"
