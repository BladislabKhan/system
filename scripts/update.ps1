[CmdletBinding(SupportsShouldProcess = $true)]
param([switch]$Apply)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/Kit.Common.ps1')
$context = Get-KitContext
$plan = New-InstallPlan $context
Show-InstallPlan $plan
if ($plan.conflicts.Count -gt 0) { throw 'Update stopped because installed files conflict with local changes.' }
if (-not $Apply) {
    Write-Host 'Preview only. With -Apply this script requires a clean kit checkout, fast-forwards from its configured Git upstream, then installs.'
    return
}
$dirty = @(git -C $context.RepoRoot status --porcelain)
if ($LASTEXITCODE -ne 0) { throw 'Could not read the kit Git status.' }
if ($dirty.Count -gt 0) { throw 'Kit checkout has local changes. Commit or preserve them before updating.' }
$origin = git -C $context.RepoRoot remote get-url origin 2>$null
$originUrl = ($origin | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($originUrl)) { throw 'GitHub origin is not configured; update stopped.' }
if (-not (Test-KitExpectedOrigin $originUrl)) { throw 'Origin must be the exact HTTPS BladislabKhan/system repository; update stopped.' }
$upstream = git -C $context.RepoRoot rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>$null
$upstreamName = ($upstream | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $upstreamName -notmatch '^origin/') { throw 'Current kit branch must track an origin branch; update stopped.' }
if ($PSCmdlet.ShouldProcess($context.RepoRoot, 'git pull --ff-only, then install the updated kit')) {
    git -C $context.RepoRoot pull --ff-only
    if ($LASTEXITCODE -ne 0) { throw 'Fast-forward update failed; no global installation was attempted.' }
    & (Join-Path $PSScriptRoot 'install.ps1') -Apply -Confirm:$false
}
