[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^\d{8}-\d{9}$')]
    [string]$BackupId,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/Kit.Common.ps1')
$context = Get-KitContext
$backupDir = Join-Path (Join-Path $context.StateRoot 'backups') $BackupId
$snapshotPath = Join-Path $backupDir 'snapshot.json'
foreach ($protectedPath in @($context.StateRoot, $context.ManifestPath, $backupDir, $snapshotPath)) { Assert-KitNoReparsePointPath $protectedPath }
if (-not (Test-Path -LiteralPath $snapshotPath -PathType Leaf)) { throw "Backup not found: $BackupId" }
$snapshot = Get-Content -LiteralPath $snapshotPath -Raw | ConvertFrom-Json
if ($snapshot.schemaVersion -ne 1 -or $snapshot.backupId -ne $BackupId) { throw 'Backup snapshot is invalid.' }
Assert-KitSnapshotSafe $context $snapshot
foreach ($op in $snapshot.operations) { Write-Host ('RESTORE {0} {1}' -f $op.kind.ToUpperInvariant(), $op.target) }
if (-not $Apply) {
    Write-Host 'Preview only. Re-run with -Apply to rollback.'
    return
}
if ($PSCmdlet.ShouldProcess("Codex Kit backup $BackupId", 'Restore only files unchanged since this installation')) {
    Restore-KitSnapshot $context $snapshot
    Write-Host "Rollback complete. Backup retained: $BackupId"
}
