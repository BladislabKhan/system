[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [switch]$IncludeDesign,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Kit.Common.ps1')
$repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
if (-not [System.IO.Path]::IsPathRooted($ProjectPath)) { throw 'ProjectPath must be an absolute path.' }
$targetRoot = [System.IO.Path]::GetFullPath($ProjectPath)
if (-not (Test-Path -LiteralPath $targetRoot -PathType Container)) { throw "ProjectPath must be an existing directory: $targetRoot" }
Assert-KitNoReparsePointPath $targetRoot
$profileRoot = $env:USERPROFILE
$codexRoot = $env:CODEX_HOME
if ([string]::IsNullOrWhiteSpace($codexRoot) -and -not [string]::IsNullOrWhiteSpace($profileRoot)) { $codexRoot = Join-Path $profileRoot '.codex' }
if (-not [string]::IsNullOrWhiteSpace($profileRoot) -and [string]::Equals($targetRoot, (Get-KitCanonicalPath $profileRoot), [System.StringComparison]::OrdinalIgnoreCase)) { throw 'Refusing to initialize the user profile directory.' }
foreach ($protectedRoot in @($codexRoot, (Join-Path $profileRoot '.codex'), (Join-Path $profileRoot '.agents'))) {
    if (-not [string]::IsNullOrWhiteSpace($protectedRoot) -and (Test-KitPathWithin $targetRoot $protectedRoot -AllowSame)) { throw "Refusing to initialize a Codex settings directory or descendant: $targetRoot" }
}
if ([string]::Equals($targetRoot, [System.IO.Path]::GetPathRoot($targetRoot), [System.StringComparison]::OrdinalIgnoreCase)) { throw 'Refusing to initialize a filesystem root.' }
if (Test-KitPathWithin $targetRoot $repoRoot -AllowSame) { throw 'Refusing to initialize the Codex Kit source repository.' }
$templateRoot = Join-Path $repoRoot 'templates\project'
Assert-KitNoReparsePointPath $templateRoot
$names = @('AGENTS.md','PROJECT.md','ARCHITECTURE.md','DECISIONS.md','TASKS.md')
if ($IncludeDesign) { $names += 'DESIGN.md' }
$actions = New-Object System.Collections.Generic.List[object]
foreach ($name in $names) {
    $source = Join-Path $templateRoot $name
    $target = Join-Path $targetRoot $name
    Assert-KitNoReparsePointPath $source
    Assert-KitNoReparsePointPath $target
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Required project template is missing: $source" }
    if (Test-Path -LiteralPath $target) {
        $actions.Add([pscustomobject]@{ state = 'EXISTS-SKIP'; source = $source; target = $target })
    }
    else {
        $actions.Add([pscustomobject]@{ state = 'CREATE'; source = $source; target = $target; sha256 = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash })
    }
}
foreach ($action in $actions) { Write-Host ('{0,-12} {1}' -f $action.state, $action.target) }
if (-not $Apply) {
    Write-Host 'Preview only. Re-run with -Apply to create missing context files.'
    return
}
if ($PSCmdlet.ShouldProcess($targetRoot, 'Create only missing Codex project context files')) {
    foreach ($action in $actions | Where-Object { $_.state -eq 'CREATE' }) {
        Assert-KitNoReparsePointPath $action.target
        if (Test-Path -LiteralPath $action.target) { throw "Target appeared during initialization; no overwrite: $($action.target)" }
        $bytes = [System.IO.File]::ReadAllBytes($action.source)
        $temp = $action.target + '.codex-kit-' + [guid]::NewGuid().ToString('N') + '.tmp'
        try {
            [System.IO.File]::WriteAllBytes($temp, $bytes)
            [System.IO.File]::Move($temp, $action.target)
            if ((Get-FileHash -LiteralPath $action.target -Algorithm SHA256).Hash -ne $action.sha256) { throw "Template copy hash mismatch: $($action.target)" }
        }
        finally {
            if (Test-Path -LiteralPath $temp -PathType Leaf) { Remove-Item -LiteralPath $temp -Force }
        }
    }
    Write-Host 'Project context initialization complete.'
}
