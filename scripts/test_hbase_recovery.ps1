param(
    [string]$Distro = 'Ubuntu',
    [string]$HBaseBin = '/home/katri/hbase-2.5.15/bin/hbase'
)

$ErrorActionPreference = 'Stop'
$stamp = (Get-Date).ToUniversalTime().ToString('yyyyMMddHHmmss')
$source = "pit_recovery_source_$stamp"
$snapshot = "pit_recovery_snapshot_$stamp"
$clone = "pit_recovery_clone_$stamp"
$marker = "marker_$stamp"
$commands = @(
    "create '$source', 'data'",
    "put '$source', 'sample', 'data:proof', '$marker'",
    "snapshot '$source', '$snapshot'",
    "clone_snapshot '$snapshot', '$clone'",
    "get '$clone', 'sample'"
)
$result = $commands | wsl.exe -d $Distro -- $HBaseBin shell -n 2>&1
if ($LASTEXITCODE -ne 0 -or ($result -join "`n") -match 'ERROR|Exception' -or
        ($result -join "`n") -notmatch [regex]::Escape($marker)) {
    throw "Recovery marker verification failed. Test tables: $source, $clone. Output: $($result -join ' ')"
}
Write-Host "PASS: $clone contains the expected sample marker $marker."
Write-Host "Source: $source; Snapshot: $snapshot; Clone: $clone"
Write-Host 'Test tables are retained for inspection. Live app tables were not modified.'
