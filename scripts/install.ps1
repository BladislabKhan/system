[CmdletBinding(SupportsShouldProcess = $true)]
param([switch]$Apply)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/Kit.Common.ps1')
$context = Get-KitContext
$plan = New-InstallPlan $context
Show-InstallPlan $plan
if ($plan.conflicts.Count -gt 0) {
    if ($Apply) { throw 'Install stopped because managed-file conflicts were found.' }
    Write-Host 'Preview found conflicts. No files changed.'
    return
}
if (-not $Apply) {
    Write-Host 'Preview only. Re-run with -Apply to install.'
    return
}
if ($PSCmdlet.ShouldProcess('Codex Kit user settings', 'Install managed skills, agents, hooks scripts, and AGENTS block')) {
    Invoke-KitInstall $plan | Out-Null
}
