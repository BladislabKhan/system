[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,
    [switch]$IncludeDesign,
    [ValidateSet('AGENTS.md','PROJECT.md','ARCHITECTURE.md','DECISIONS.md','TASKS.md','DESIGN.md')]
    [ValidateNotNullOrEmpty()][string[]]$Files,
    [string]$PreparedContentDirectory,
    [switch]$MergeAgents,
    [ValidatePattern('^[0-9a-fA-F]{64}$')][string]$ExpectedAgentsSha256,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/Kit.Common.ps1')
function Read-ProjectText([string]$Path) {
    $bytes = [System.IO.File]::ReadAllBytes($Path)
    $encoding = New-Object System.Text.UTF8Encoding($false, $true)
    $offset = 0
    if ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191) { $offset = 3 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 255 -and $bytes[1] -eq 254) { $encoding = New-Object System.Text.UnicodeEncoding($false, $true, $true); $offset = 2 }
    elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 254 -and $bytes[1] -eq 255) { $encoding = New-Object System.Text.UnicodeEncoding($true, $true, $true); $offset = 2 }
    [pscustomobject]@{ bytes = $bytes; text = $encoding.GetString($bytes, $offset, $bytes.Length - $offset); encoding = $encoding }
}
function Get-ProjectBytesHash([byte[]]$Bytes) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try { ([System.BitConverter]::ToString($sha.ComputeHash($Bytes))).Replace('-', '').ToLowerInvariant() }
    finally { $sha.Dispose() }
}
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
if ((Test-KitPathWithin $targetRoot $repoRoot -AllowSame) -or (Test-KitPathWithin $repoRoot $targetRoot -AllowSame)) { throw 'Refusing a target overlapping the Codex Kit source repository.' }
$templateRoot = Join-Path $repoRoot 'templates\project'
Assert-KitNoReparsePointPath $templateRoot
$names = if ($PSBoundParameters.ContainsKey('Files')) { @($Files | Select-Object -Unique) } else { @('AGENTS.md','PROJECT.md','ARCHITECTURE.md','DECISIONS.md','TASKS.md') }
if ($IncludeDesign -and $names -notcontains 'DESIGN.md') { $names += 'DESIGN.md' }
if ($MergeAgents -and ($names -notcontains 'AGENTS.md' -or [string]::IsNullOrWhiteSpace($PreparedContentDirectory))) { throw 'MergeAgents requires selected AGENTS.md and a reviewed PreparedContentDirectory.' }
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
$projectBegin = '<!-- CODEX-KIT-PROJECT:BEGIN -->'
$projectEnd = '<!-- CODEX-KIT-PROJECT:END -->'
foreach ($name in $names) {
    $target = Join-Path $targetRoot $name
    Assert-KitNoReparsePointPath $target
    if (Test-Path -LiteralPath $target) {
        if (-not (Test-Path -LiteralPath $target -PathType Leaf)) { throw "Context target is not a file: $target" }
        if ($name -eq 'AGENTS.md' -and $MergeAgents) {
            $source = Join-Path $preparedRoot $name
            if (-not (Test-Path -LiteralPath $source -PathType Leaf)) { throw "Reviewed AGENTS content is missing: $source" }
            $draft = Read-ProjectText $source
            if ([string]::IsNullOrWhiteSpace($draft.text) -or $draft.text.Contains($projectBegin) -or $draft.text.Contains($projectEnd)) { throw 'Reviewed AGENTS fragment must be nonempty and must not contain managed block markers.' }
            $original = Read-ProjectText $target
            $body = $draft.text.TrimEnd([char[]]@([char]13,[char]10))
            $block = $projectBegin + "`n" + ($body -replace "`r`n", "`n") + "`n" + $projectEnd
            $begins = [regex]::Matches($original.text, [regex]::Escape($projectBegin)).Count
            $ends = [regex]::Matches($original.text, [regex]::Escape($projectEnd)).Count
            if ($begins -gt 0 -or $ends -gt 0) {
                $start = $original.text.IndexOf($projectBegin, [StringComparison]::Ordinal)
                $end = $original.text.IndexOf($projectEnd, [StringComparison]::Ordinal)
                if ($begins -ne 1 -or $ends -ne 1 -or $end -lt $start) { throw 'Existing project AGENTS managed block is malformed or duplicated.' }
                $existingBlock = $original.text.Substring($start, $end + $projectEnd.Length - $start) -replace "`r`n", "`n"
                if ($existingBlock -cne $block) { throw 'Existing project AGENTS managed block differs; review and reconcile it explicitly.' }
                $actions.Add([pscustomobject]@{ state = 'EXISTS-SKIP'; source = $source; target = $target })
                continue
            }
            $beforeHash = Get-ProjectBytesHash $original.bytes
            if ([string]::IsNullOrWhiteSpace($ExpectedAgentsSha256) -or $beforeHash -ne $ExpectedAgentsSha256) { throw 'Existing AGENTS.md does not match the reviewed ExpectedAgentsSha256.' }
            [byte[]]$mergedBytes = $original.bytes + $original.encoding.GetBytes("`n`n" + $block + "`n")
            $backup = Join-Path ([System.IO.Path]::GetTempPath()) ('CodexKit\project-backups\' + [guid]::NewGuid().ToString('N') + '\AGENTS.md')
            Assert-KitNoReparsePointPath $backup
            if ((Test-KitPathWithin $backup $targetRoot -AllowSame) -or (Test-KitPathWithin $backup $repoRoot -AllowSame)) { throw 'Project instruction backup must be outside the target and Kit source.' }
            $actions.Add([pscustomobject]@{ state = 'MERGE'; source = $source; target = $target; sourceHash = Get-ProjectBytesHash $draft.bytes; beforeHash = $beforeHash; sha256 = Get-ProjectBytesHash $mergedBytes; bytes = $mergedBytes; backup = $backup })
            continue
        }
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
    Write-Host 'Preview only. Re-run with -Apply to create selected missing context files and any explicitly reviewed AGENTS merge.'
    return
}
if ($PSCmdlet.ShouldProcess($targetRoot, 'Create selected missing project context and explicitly reviewed AGENTS merge')) {
    foreach ($action in $actions | Where-Object { $_.state -ne 'EXISTS-SKIP' }) {
        Assert-KitNoReparsePointPath $action.source
        Assert-KitNoReparsePointPath $action.target
        $expectedSource = if ($action.state -eq 'MERGE') { $action.sourceHash } else { $action.sha256 }
        if ((Get-FileHashHex $action.source) -ne $expectedSource) { throw "Source changed during initialization: $($action.source)" }
        if ($action.state -eq 'CREATE' -and (Test-Path -LiteralPath $action.target)) { throw "Target appeared during initialization; no overwrite: $($action.target)" }
        if ($action.state -eq 'MERGE' -and (Get-FileHashHex $action.target) -ne $action.beforeHash) { throw 'AGENTS.md changed during initialization; merge stopped.' }
    }
    foreach ($action in $actions | Where-Object { $_.state -ne 'EXISTS-SKIP' }) {
        Assert-KitNoReparsePointPath $action.target
        $bytes = if ($action.state -eq 'MERGE') { $action.bytes } else { [System.IO.File]::ReadAllBytes($action.source) }
        $temp = $action.target + '.codex-kit-' + [guid]::NewGuid().ToString('N') + '.tmp'
        try {
            [System.IO.File]::WriteAllBytes($temp, $bytes)
            if ((Get-FileHashHex $temp) -ne $action.sha256) { throw "Staged context hash mismatch: $($action.target)" }
            if ($action.state -eq 'MERGE') {
                Assert-KitNoReparsePointPath $action.backup
                New-Item -ItemType Directory -Path (Split-Path -Parent $action.backup) -Force | Out-Null
                if ((Get-FileHashHex $action.target) -ne $action.beforeHash) { throw 'AGENTS.md changed before replacement; merge stopped.' }
                Assert-KitNoReparsePointPath $action.target
                [System.IO.File]::Replace($temp, $action.target, $action.backup)
                if ((Get-FileHashHex $action.backup) -ne $action.beforeHash) { throw 'AGENTS.md changed during replacement; original retained in backup. Review both files.' }
                Write-Host ('AGENTS backup: ' + $action.backup)
            }
            else { [System.IO.File]::Move($temp, $action.target) }
            if ((Get-FileHash -LiteralPath $action.target -Algorithm SHA256).Hash -ne $action.sha256) { throw "Template copy hash mismatch: $($action.target)" }
        }
        finally {
            if (Test-Path -LiteralPath $temp -PathType Leaf) { Remove-Item -LiteralPath $temp -Force }
        }
    }
    Write-Host 'Project context initialization complete.'
}
