$ErrorActionPreference = 'Stop'
$scriptPath = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\scripts\init-project.ps1'))
$tempRoot = [System.IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'CodexKit\staging'))
$testRoot = Join-Path $tempRoot ('codex-kit-init-' + [guid]::NewGuid().ToString('N'))
$baseNames = @('AGENTS.md','PROJECT.md','ARCHITECTURE.md','DECISIONS.md','TASKS.md')
$utf8 = New-Object System.Text.UTF8Encoding($false)
New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
$originalEnvironment = @{}
foreach ($key in @('USERPROFILE','CODEX_HOME','LOCALAPPDATA','TEMP','TMP')) { $originalEnvironment[$key] = [Environment]::GetEnvironmentVariable($key, 'Process') }
$fixtureKit = Join-Path $testRoot 'kit'
New-Item -ItemType Directory -Path (Join-Path $fixtureKit 'scripts/lib') -Force | Out-Null
Copy-Item -LiteralPath $scriptPath -Destination (Join-Path $fixtureKit 'scripts\init-project.ps1')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\scripts\lib\Kit.Common.ps1') -Destination (Join-Path $fixtureKit 'scripts\lib\Kit.Common.ps1')
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\scripts\lib\Manifest.Common.ps1') -Destination (Join-Path $fixtureKit 'scripts\lib\Manifest.Common.ps1')
New-Item -ItemType Directory -Path (Join-Path $fixtureKit 'templates') -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $PSScriptRoot '..\templates\project') -Destination (Join-Path $fixtureKit 'templates\project') -Recurse
$scriptPath = Join-Path $fixtureKit 'scripts\init-project.ps1'
$env:USERPROFILE = Join-Path $testRoot 'profile'
$env:CODEX_HOME = Join-Path $env:USERPROFILE '.codex'
$env:LOCALAPPDATA = Join-Path $testRoot 'local'
$env:TEMP = Join-Path $testRoot 'temp'
$env:TMP = $env:TEMP
foreach ($directory in @($env:CODEX_HOME, (Join-Path $env:USERPROFILE '.agents'), $env:TEMP)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
[IO.File]::WriteAllText((Join-Path $env:CODEX_HOME 'AGENTS.md'), 'global rules', $utf8)
$draftRoot = Join-Path $env:LOCALAPPDATA 'CodexKit\staging'
New-Item -ItemType Directory -Path $draftRoot -Force | Out-Null
$script:assertions = 0

function Get-TreeDigest([string]$Directory) {
    (@(Get-ChildItem -LiteralPath $Directory -Recurse -File | Sort-Object FullName | ForEach-Object { $_.FullName.Substring($Directory.Length) + ':' + (Get-FileHash -LiteralPath $_.FullName).Hash }) -join "`n")
}
$sourceBefore = Get-TreeDigest $fixtureKit
$profileBefore = Get-TreeDigest $env:USERPROFILE

function Write-DraftSet([string]$Directory, [string[]]$Names, [string]$Prefix) {
    New-Item -ItemType Directory -Path $Directory | Out-Null
    foreach ($name in $Names) {
        [System.IO.File]::WriteAllText((Join-Path $Directory $name), ($Prefix + $name), $utf8)
    }
}

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
    $script:assertions++
}

function Assert-Rejected([scriptblock]$Operation, [string]$Message) {
    $rejected = $false
    try { & $Operation } catch { $rejected = $true }
    Assert-True $rejected $Message
}

try {
    $ordinary = Join-Path $testRoot 'ordinary'
    $ordinaryDrafts = Join-Path $draftRoot 'ordinary-drafts'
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
    $interfaceDrafts = Join-Path $draftRoot 'interface-drafts'
    New-Item -ItemType Directory -Path $interface | Out-Null
    Write-DraftSet $interfaceDrafts ($baseNames + 'DESIGN.md') 'verified:'
    & $scriptPath -ProjectPath $interface -PreparedContentDirectory $interfaceDrafts -IncludeDesign -Apply -Confirm:$false 6>$null
    Assert-True (Test-Path -LiteralPath (Join-Path $interface 'DESIGN.md') -PathType Leaf) 'DESIGN.md was not created.'
    'interface design PASS'

    $preserve = Join-Path $testRoot 'preserve'
    $preserveDrafts = Join-Path $draftRoot 'preserve-drafts'
    New-Item -ItemType Directory -Path $preserve | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $preserve 'PROJECT.md'), 'user edit', $utf8)
    Write-DraftSet $preserveDrafts $baseNames 'generated:'
    & $scriptPath -ProjectPath $preserve -PreparedContentDirectory $preserveDrafts -Apply -Confirm:$false 6>$null
    Assert-True (([System.IO.File]::ReadAllText((Join-Path $preserve 'PROJECT.md'))).Trim() -eq 'user edit') 'Existing PROJECT.md was overwritten.'
    'existing-file preservation PASS'

    $incomplete = Join-Path $testRoot 'incomplete'
    $incompleteDrafts = Join-Path $draftRoot 'incomplete-drafts'
    New-Item -ItemType Directory -Path $incomplete | Out-Null
    Write-DraftSet $incompleteDrafts @('AGENTS.md','PROJECT.md','DECISIONS.md','TASKS.md') 'draft:'
    $blocked = $false
    try { & $scriptPath -ProjectPath $incomplete -PreparedContentDirectory $incompleteDrafts -Apply -Confirm:$false 6>$null }
    catch { $blocked = $true }
    Assert-True ($blocked -and (Get-ChildItem -LiteralPath $incomplete -File).Count -eq 0) 'Incomplete drafts did not stop before writes.'
    'incomplete draft rejection PASS'

    $selected = Join-Path $testRoot 'selected'
    New-Item -ItemType Directory -Path $selected | Out-Null
    & $scriptPath -ProjectPath $selected -Files AGENTS.md,PROJECT.md -Apply -Confirm:$false 6>$null
    Assert-True ((@(Get-ChildItem -LiteralPath $selected -Force).Name | Sort-Object) -join ',' -eq 'AGENTS.md,PROJECT.md') 'Selective transfer created unexpected files.'
    Assert-Rejected { & $scriptPath -ProjectPath $selected -Files 'install.ps1' -Apply 6>$null } 'Non-context file was accepted.'
    'selected instructions only PASS'

    $mergeDraft = Join-Path $draftRoot 'merge'
    Write-DraftSet $mergeDraft @('AGENTS.md') 'Compatible reviewed addition: '
    foreach ($encoding in @((New-Object Text.UTF8Encoding($false)), (New-Object Text.UTF8Encoding($true)), [Text.Encoding]::Unicode, [Text.Encoding]::BigEndianUnicode)) {
        $mergeRoot = Join-Path $testRoot ('merge-' + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $mergeRoot | Out-Null
        $agents = Join-Path $mergeRoot 'AGENTS.md'
        [IO.File]::WriteAllText($agents, "# User rules`r`nKeep original decisions.", $encoding)
        $beforeBytes = [IO.File]::ReadAllBytes($agents)
        $hash = (Get-FileHash -LiteralPath $agents).Hash
        Assert-Rejected { & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -Apply 6>$null } 'Merge accepted without reviewed hash.'
        Assert-Rejected { & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -ExpectedAgentsSha256 ('0' * 64) -Apply 6>$null } 'Merge accepted mismatched reviewed hash.'
        Assert-True ((Get-FileHash -LiteralPath $agents).Hash -eq $hash) 'Rejected hash changed original.'
        & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -ExpectedAgentsSha256 $hash 6>$null
        Assert-True ((Get-FileHash -LiteralPath $agents).Hash -eq $hash) 'Merge preview changed original.'
        $output = @(& $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -ExpectedAgentsSha256 $hash -Apply -Confirm:$false 6>&1 | ForEach-Object { "$_" })
        $backupLine = @($output | Where-Object { $_ -like 'AGENTS backup: *' })
        Assert-True ($backupLine.Count -eq 1) 'Merge did not report one backup.'
        $backupPath = $backupLine[0].Substring('AGENTS backup: '.Length)
        Assert-True ((Get-FileHash -LiteralPath $backupPath).Hash -eq $hash) 'Backup differs from original.'
        $mergedBytes = [IO.File]::ReadAllBytes($agents)
        Assert-True ([Convert]::ToBase64String($mergedBytes[0..($beforeBytes.Length - 1)]) -eq [Convert]::ToBase64String($beforeBytes)) 'Merge changed original bytes or encoding.'
        $mergedHash = (Get-FileHash -LiteralPath $agents).Hash
        & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -Apply -Confirm:$false 6>$null
        Assert-True ((Get-FileHash -LiteralPath $agents).Hash -eq $mergedHash) 'Idempotent merge changed AGENTS.'
        $draftPath = Join-Path $mergeDraft 'AGENTS.md'
        $reviewedDraft = [IO.File]::ReadAllText($draftPath)
        [IO.File]::WriteAllText($draftPath, 'Different managed instruction', $utf8)
        Assert-Rejected { & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -ExpectedAgentsSha256 $mergedHash -Apply 6>$null } 'Changed managed block accepted.'
        Assert-True ((Get-FileHash -LiteralPath $agents).Hash -eq $mergedHash) 'Rejected managed block changed target.'
        [IO.File]::WriteAllText($draftPath, $reviewedDraft, $utf8)
        [IO.File]::AppendAllText($agents, "`n<!-- CODEX-KIT-PROJECT:BEGIN -->", $encoding)
        Assert-Rejected { & $scriptPath -ProjectPath $mergeRoot -Files AGENTS.md -PreparedContentDirectory $mergeDraft -MergeAgents -Apply 6>$null } 'Malformed duplicate block accepted.'
    }
    'reviewed merge, backup, encodings, idempotency and malformed-block rejection PASS'

    foreach ($protected in @($fixtureKit, (Join-Path $fixtureKit 'templates'), $env:USERPROFILE, $env:CODEX_HOME, (Join-Path $env:USERPROFILE '.agents'))) {
        Assert-Rejected { & $scriptPath -ProjectPath $protected -Files AGENTS.md -Apply 6>$null } 'Protected source/profile target accepted.'
    }
    $junction = Join-Path $testRoot 'junction'
    New-Item -ItemType Junction -Path $junction -Target $selected | Out-Null
    Assert-Rejected { & $scriptPath -ProjectPath $junction -Files TASKS.md -Apply 6>$null } 'Reparse target accepted.'
    # Remove only the junction itself before recursive fixture cleanup.
    [IO.Directory]::Delete($junction)
    Assert-True ((Get-TreeDigest $fixtureKit) -ceq $sourceBefore) 'Source Kit changed during project initialization.'
    Assert-True ((Get-TreeDigest $env:USERPROFILE) -ceq $profileBefore) 'Global profile changed during project initialization.'
    "init-project PASS: $script:assertions assertions (isolated source/profile/project fixtures)."
}
finally {
    foreach ($key in $originalEnvironment.Keys) { [Environment]::SetEnvironmentVariable($key, $originalEnvironment[$key], 'Process') }
    $resolved = [System.IO.Path]::GetFullPath($testRoot)
    $prefix = $tempRoot.TrimEnd([System.IO.Path]::DirectorySeparatorChar) + [System.IO.Path]::DirectorySeparatorChar
    if (-not $resolved.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) -or $resolved -notmatch '\\codex-kit-init-[0-9a-f]{32}$') {
        throw "Refusing cleanup outside the dedicated temporary test directory: $resolved"
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
