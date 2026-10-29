$ErrorActionPreference = 'Stop'
$scriptPath = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\scripts\init-project.ps1'))
$tempRoot = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'CodexKit\staging'))
$testRoot = Join-Path $tempRoot ('codex-kit-init-' + [guid]::NewGuid().ToString('N'))
$baseNames = @('AGENTS.md','PROJECT.md','ARCHITECTURE.md','DECISIONS.md','TASKS.md')
$utf8 = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null

function Write-DraftSet([string]$Directory, [string[]]$Names, [string]$Prefix) {
    New-Item -ItemType Directory -Path $Directory | Out-Null
    foreach ($name in $Names) {
        [System.IO.File]::WriteAllText((Join-Path $Directory $name), ($Prefix + $name), $utf8)
    }
}

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
}

try {
    $ordinary = Join-Path $testRoot 'ordinary'
    $ordinaryDrafts = Join-Path $testRoot 'ordinary-drafts'
    New-Item -ItemType Directory -Path $ordinary | Out-Null
    Write-DraftSet $ordinaryDrafts $baseNames 'verified:'
    & $scriptPath -ProjectPath $ordinary -PreparedContentDirectory $ordinaryDrafts 6>$null
    Assert-True ((Get-ChildItem -LiteralPath $ordinary -File).Count -eq 0) 'Preview created files.'
    & $scriptPath -ProjectPath $ordinary -PreparedContentDirectory $ordinaryDrafts -Apply -Confirm:$false 6>$null
    foreach ($name in $baseNames) {
        $actual = [System.IO.File]::ReadAllText((Join-Path $ordinary $name)).Trim()
        Assert-True ($actual -eq ('verified:' + $name)) "Created content mismatch: $name"
    }
    $before = @{}
    foreach ($name in $baseNames) { $before[$name] = (Get-FileHash (Join-Path $ordinary $name) -Algorithm SHA256).Hash }
    & $scriptPath -ProjectPath $ordinary -PreparedContentDirectory $ordinaryDrafts -Apply -Confirm:$false 6>$null
    foreach ($name in $baseNames) {
        Assert-True ((Get-FileHash (Join-Path $ordinary $name) -Algorithm SHA256).Hash -eq $before[$name]) "Rerun changed existing file: $name"
    }
    'ordinary preview/apply/rerun PASS'

    $interface = Join-Path $testRoot 'interface'
    $interfaceDrafts = Join-Path $testRoot 'interface-drafts'
    New-Item -ItemType Directory -Path $interface | Out-Null
    Write-DraftSet $interfaceDrafts ($baseNames + 'DESIGN.md') 'verified:'
    & $scriptPath -ProjectPath $interface -PreparedContentDirectory $interfaceDrafts -IncludeDesign -Apply -Confirm:$false 6>$null
    Assert-True (Test-Path -LiteralPath (Join-Path $interface 'DESIGN.md') -PathType Leaf) 'DESIGN.md was not created.'
    'interface design PASS'

    $preserve = Join-Path $testRoot 'preserve'
    $preserveDrafts = Join-Path $testRoot 'preserve-drafts'
    New-Item -ItemType Directory -Path $preserve | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $preserve 'PROJECT.md'), 'user edit', $utf8)
    Write-DraftSet $preserveDrafts $baseNames 'generated:'
    & $scriptPath -ProjectPath $preserve -PreparedContentDirectory $preserveDrafts -Apply -Confirm:$false 6>$null
    Assert-True (([System.IO.File]::ReadAllText((Join-Path $preserve 'PROJECT.md'))).Trim() -eq 'user edit') 'Existing PROJECT.md was overwritten.'
    'existing-file preservation PASS'

    $incomplete = Join-Path $testRoot 'incomplete'
    $incompleteDrafts = Join-Path $testRoot 'incomplete-drafts'
    New-Item -ItemType Directory -Path $incomplete | Out-Null
    Write-DraftSet $incompleteDrafts @('AGENTS.md','PROJECT.md','DECISIONS.md','TASKS.md') 'draft:'
    $blocked = $false
    try { & $scriptPath -ProjectPath $incomplete -PreparedContentDirectory $incompleteDrafts -Apply -Confirm:$false 6>$null }
    catch { $blocked = $true }
    Assert-True ($blocked -and (Get-ChildItem -LiteralPath $incomplete -File).Count -eq 0) 'Incomplete drafts did not stop before writes.'
    'incomplete draft rejection PASS'
}
finally {
    $resolved = [System.IO.Path]::GetFullPath($testRoot)
    $prefix = $tempRoot.TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    if (-not $resolved.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $resolved -notmatch '\\codex-kit-init-[0-9a-f]{32}$') {
        throw "Refusing cleanup outside the dedicated temporary test directory: $resolved"
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
