[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [switch]$IncludeDesign,
    [string]$PreparedContentDirectory,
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
$preparedRoot = $null
if (-not [string]::IsNullOrWhiteSpace($PreparedContentDirectory)) {
    if (-not [System.IO.Path]::IsPathRooted($PreparedContentDirectory)) { throw 'PreparedContentDirectory must be an absolute path.' }
    $preparedRoot = [System.IO.Path]::GetFullPath($PreparedContentDirectory)
    if (-not (Test-Path -LiteralPath $preparedRoot -PathType Container)) { throw "Prepared content directory must exist: $preparedRoot" }
    Assert-KitNoReparsePointPath $preparedRoot
    if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) { throw 'LOCALAPPDATA is not set; prepared content cannot be validated.' }
    $stagingRoot = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'CodexKit\staging'))
    if (-not (Test-KitPathWithin $preparedRoot $stagingRoot)) { throw "Prepared content must be inside the Codex Kit staging directory: $stagingRoot" }
    if ((Test-KitPathWithin $preparedRoot $targetRoot -AllowSame) -or (Test-KitPathWithin $targetRoot $preparedRoot -AllowSame)) {
        throw 'Prepared content must be staged outside the project directory.'
    }
    if (@(Get-ChildItem -LiteralPath $preparedRoot -Directory -Force).Count -gt 0) { throw 'Prepared content directory must be flat and contain files only.' }
    foreach ($file in Get-ChildItem -LiteralPath $preparedRoot -File -Force) {
        Assert-KitNoReparsePointPath $file.FullName
        if ($file.Name -notin $names) { throw "Unexpected prepared context filename: $($file.Name)" }
        if ($file.Length -gt 1048576) { throw "Prepared context file exceeds 1 MiB: $($file.Name)" }
    }
}
$actions = New-Object System.Collections.Generic.List[object]
foreach ($name in $names) {
    $target = Join-Path $targetRoot $name
    Assert-KitNoReparsePointPath $target
    if (Test-Path -LiteralPath $target) {
        $source = Join-Path $templateRoot $name
        $actions.Add([pscustomobject]@{ state = 'EXISTS-SKIP'; source = $source; target = $target })
    }
    else {
        $source = if ($null -ne $preparedRoot) { Join-Path $preparedRoot $name } else { Join-Path $templateRoot $name }
        Assert-KitNoReparsePointPath $source
        if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Required context content is missing: $source" }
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
