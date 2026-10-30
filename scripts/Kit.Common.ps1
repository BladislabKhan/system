Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:KitBegin = '<!-- CODEX-KIT:BEGIN -->'
$script:KitEnd = '<!-- CODEX-KIT:END -->'

function Get-KitContext {
    $repoRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
    $profile = $env:USERPROFILE
    if ([string]::IsNullOrWhiteSpace($profile)) { throw 'USERPROFILE is not set.' }
    $codexHome = $env:CODEX_HOME
    if ([string]::IsNullOrWhiteSpace($codexHome)) { $codexHome = Join-Path $profile '.codex' }
    $localData = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($localData)) { throw 'LOCALAPPDATA is not set.' }
    [pscustomobject]@{
        RepoRoot = $repoRoot
        Profile = [System.IO.Path]::GetFullPath($profile)
        CodexHome = [System.IO.Path]::GetFullPath($codexHome)
        SkillsHome = [System.IO.Path]::GetFullPath((Join-Path $profile '.agents\skills'))
        StateRoot = [System.IO.Path]::GetFullPath((Join-Path $localData 'CodexKit'))
        ManifestPath = [System.IO.Path]::GetFullPath((Join-Path $localData 'CodexKit\install-manifest.json'))
        GlobalAgentsPath = [System.IO.Path]::GetFullPath((Join-Path $codexHome 'AGENTS.md'))
    }
}

function Get-KitCanonicalPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { throw 'A path is required.' }
    if (-not [System.IO.Path]::IsPathRooted($Path)) { throw "Path must be absolute: $Path" }
    [System.IO.Path]::GetFullPath($Path)
}

function Test-KitPathWithin([string]$Path, [string]$Root, [switch]$AllowSame) {
    $candidate = Get-KitCanonicalPath $Path
    $base = Get-KitCanonicalPath $Root
    if ([string]::Equals($candidate, $base, [System.StringComparison]::OrdinalIgnoreCase)) { return [bool]$AllowSame }
    $separator = [System.IO.Path]::DirectorySeparatorChar
    $prefix = if ($base.EndsWith($separator) -or $base.EndsWith([System.IO.Path]::AltDirectorySeparatorChar)) { $base } else { $base + $separator }
    return $candidate.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase)
}

function Assert-KitNoReparsePointPath([string]$Path) {
    $fullPath = Get-KitCanonicalPath $Path
    $root = [System.IO.Path]::GetPathRoot($fullPath)
    if ([string]::IsNullOrWhiteSpace($root)) { throw "Cannot determine path root: $fullPath" }
    $current = $root
    $attributes = [System.IO.File]::GetAttributes($current)
    if (($attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Refusing a path with a reparse point: $current" }
    $segments = $fullPath.Substring($root.Length).Split([char[]]@('\','/'), [System.StringSplitOptions]::RemoveEmptyEntries)
    foreach ($segment in $segments) {
        $current = Join-Path $current $segment
        try { $attributes = [System.IO.File]::GetAttributes($current) }
        catch {
            $cause = $_.Exception
            $missing = $false
            while ($null -ne $cause) {
                if ($cause -is [System.IO.FileNotFoundException] -or $cause -is [System.IO.DirectoryNotFoundException]) { $missing = $true; break }
                $cause = $cause.InnerException
            }
            if ($missing) { break }
            throw "Could not safely inspect path component: $current"
        }
        if (($attributes -band [System.IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Refusing a path with a reparse point: $current" }
    }
}

function Test-KitExpectedOrigin([string]$Origin) {
    if ([string]::IsNullOrWhiteSpace($Origin)) { return $false }
    $uri = $null
    if (-not [System.Uri]::TryCreate($Origin, [System.UriKind]::Absolute, [ref]$uri)) { return $false }
    if (-not [string]::Equals($uri.Scheme, 'https', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    if (-not [string]::Equals($uri.Host, 'github.com', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
    if (-not [string]::IsNullOrEmpty($uri.UserInfo) -or -not [string]::IsNullOrEmpty($uri.Query) -or -not [string]::IsNullOrEmpty($uri.Fragment)) { return $false }
    return $Origin -cmatch '^https://github\.com/BladislabKhan/codex-kit(?:\.git)?$'
}

function Get-FileHashHex([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-TextHashHex([string]$Text) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Text)
        ([System.BitConverter]::ToString($sha.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    }
    finally { $sha.Dispose() }
}

function Read-TextOrEmpty([string]$Path) {
    if (Test-Path -LiteralPath $Path -PathType Leaf) { return [System.IO.File]::ReadAllText($Path) }
    return ''
}

function Write-AtomicUtf8([string]$Path, [string]$Text) {
    Assert-KitNoReparsePointPath $Path
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Assert-KitNoReparsePointPath $Path
    $temp = $Path + '.tmp-' + [guid]::NewGuid().ToString('N')
    Assert-KitNoReparsePointPath $temp
    $encoding = New-Object System.Text.UTF8Encoding($false)
    try {
        [System.IO.File]::WriteAllText($temp, $Text, $encoding)
        if (Test-Path -LiteralPath $Path -PathType Leaf) {
            $oldCopy = $Path + '.old-' + [guid]::NewGuid().ToString('N')
            [System.IO.File]::Replace($temp, $Path, $oldCopy)
            if (Test-Path -LiteralPath $oldCopy -PathType Leaf) { Remove-Item -LiteralPath $oldCopy -Force }
        }
        else {
            [System.IO.File]::Move($temp, $Path)
        }
    }
    finally {
        if (Test-Path -LiteralPath $temp -PathType Leaf) { Remove-Item -LiteralPath $temp -Force }
    }
}

function Read-KitManifest($Context) {
    if (-not (Test-Path -LiteralPath $Context.ManifestPath -PathType Leaf)) {
        return [pscustomobject]@{ schemaVersion = 1; files = @() }
    }
    $manifest = Get-Content -LiteralPath $Context.ManifestPath -Raw | ConvertFrom-Json
    if ($manifest.schemaVersion -ne 1 -or $null -eq $manifest.files) { throw 'Unsupported or invalid install manifest.' }
    return $manifest
}

function Get-PreviousEntry($Manifest, [string]$Target, [string]$Kind) {
    $found = @($Manifest.files | Where-Object { $_.kind -eq $Kind -and [string]::Equals([string]$_.target, $Target, [System.StringComparison]::OrdinalIgnoreCase) })
    if ($found.Count -gt 1) { throw "Manifest contains duplicate entries for $Target" }
    if ($found.Count -eq 1) { return $found[0] }
    return $null
}

function Get-KitSources($Context) {
    $entries = New-Object System.Collections.Generic.List[object]
    $skillsRoot = Join-Path $Context.RepoRoot '.agents\skills'
    $agentsRoot = Join-Path $Context.RepoRoot '.codex\agents'
    $hooksRoot = Join-Path $Context.RepoRoot '.codex\hooks'
    $blockPath = Join-Path $Context.RepoRoot 'core\global-agents-block.md'
    $personalPath = Join-Path $Context.RepoRoot 'core\personal-agents.md'
    foreach ($required in @($skillsRoot, $agentsRoot, $hooksRoot, $blockPath, $personalPath)) {
        Assert-KitNoReparsePointPath $required
        if (-not (Test-Path -LiteralPath $required)) { throw "Required kit source is missing: $required" }
    }
    foreach ($file in Get-ChildItem -LiteralPath $skillsRoot -File -Force -Recurse) {
        Assert-KitNoReparsePointPath $file.FullName
        $relative = $file.FullName.Substring($skillsRoot.Length).TrimStart('\')
        $target = [System.IO.Path]::GetFullPath((Join-Path $Context.SkillsHome $relative))
        $entries.Add([pscustomobject]@{ kind = 'file'; source = $file.FullName; sourceRel = '.agents/skills/' + ($relative -replace '\\','/'); target = $target; sha256 = Get-FileHashHex $file.FullName })
    }
    foreach ($file in Get-ChildItem -LiteralPath $agentsRoot -File -Force -Recurse) {
        Assert-KitNoReparsePointPath $file.FullName
        $relative = $file.FullName.Substring($agentsRoot.Length).TrimStart('\')
        $target = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $Context.CodexHome 'agents') $relative))
        $entries.Add([pscustomobject]@{ kind = 'file'; source = $file.FullName; sourceRel = '.codex/agents/' + ($relative -replace '\\','/'); target = $target; sha256 = Get-FileHashHex $file.FullName })
    }
    foreach ($file in Get-ChildItem -LiteralPath $hooksRoot -File -Force -Recurse) {
        Assert-KitNoReparsePointPath $file.FullName
        $relative = $file.FullName.Substring($hooksRoot.Length).TrimStart('\')
        $target = [System.IO.Path]::GetFullPath((Join-Path (Join-Path $Context.CodexHome 'hooks') $relative))
        $entries.Add([pscustomobject]@{ kind = 'file'; source = $file.FullName; sourceRel = '.codex/hooks/' + ($relative -replace '\\','/'); target = $target; sha256 = Get-FileHashHex $file.FullName })
    }
    $rawBody = [System.IO.File]::ReadAllText($personalPath).TrimEnd() + [Environment]::NewLine + [Environment]::NewLine + [System.IO.File]::ReadAllText($blockPath)
    if ($rawBody.Contains($script:KitBegin) -or $rawBody.Contains($script:KitEnd)) { throw 'Global AGENTS source must not contain CODEX-KIT markers.' }
    $body = [regex]::Replace($rawBody, '\r?\n', [System.Environment]::NewLine).TrimEnd([char[]]@([char]13,[char]10))
    $nl = [System.Environment]::NewLine
    $block = $script:KitBegin + $nl + $body + $nl + $script:KitEnd
    $entries.Add([pscustomobject]@{ kind = 'block'; source = $blockPath; sourceRel = 'core/global-agents-block.md'; target = $Context.GlobalAgentsPath; sha256 = Get-TextHashHex $block; content = $block })
    return $entries.ToArray()
}

function Get-ManagedBlock([string]$Text) {
    $beginCount = [regex]::Matches($Text, [regex]::Escape($script:KitBegin)).Count
    $endCount = [regex]::Matches($Text, [regex]::Escape($script:KitEnd)).Count
    if ($beginCount -eq 0 -and $endCount -eq 0) { return [pscustomobject]@{ exists = $false; text = ''; start = -1; end = -1 } }
    if ($beginCount -ne 1 -or $endCount -ne 1) { throw 'Global AGENTS markers are malformed or duplicated.' }
    $start = $Text.IndexOf($script:KitBegin, [System.StringComparison]::Ordinal)
    $endMarker = $Text.IndexOf($script:KitEnd, $start, [System.StringComparison]::Ordinal)
    if ($endMarker -lt $start) { throw 'Global AGENTS markers are out of order.' }
    $end = $endMarker + $script:KitEnd.Length
    [pscustomobject]@{ exists = $true; text = $Text.Substring($start, $end - $start); start = $start; end = $end }
}

function New-InstallPlan($Context) {
    foreach ($protectedPath in @($Context.RepoRoot, (Join-Path $Context.RepoRoot '.git'), $Context.StateRoot, $Context.ManifestPath)) { Assert-KitNoReparsePointPath $protectedPath }
    $manifest = Read-KitManifest $Context
    $sources = @(Get-KitSources $Context)
    $actions = New-Object System.Collections.Generic.List[object]
    $conflicts = New-Object System.Collections.Generic.List[object]
    $newFiles = New-Object System.Collections.Generic.List[object]
    foreach ($source in $sources) { Assert-KitNoReparsePointPath $source.target }
    foreach ($previousEntry in @($manifest.files)) {
        if ([string]::IsNullOrWhiteSpace([string]$previousEntry.source) -or [string]::IsNullOrWhiteSpace([string]$previousEntry.kind) -or [string]::IsNullOrWhiteSpace([string]$previousEntry.target)) {
            $conflicts.Add([pscustomobject]@{ target = [string]$previousEntry.target; reason = 'Install manifest entry is incomplete; refusing to orphan a managed target.' })
            continue
        }
        $matchingSources = @($sources | Where-Object {
            [string]::Equals([string]$_.kind, [string]$previousEntry.kind, [System.StringComparison]::OrdinalIgnoreCase) -and
            [string]::Equals([string]$_.sourceRel, [string]$previousEntry.source, [System.StringComparison]::OrdinalIgnoreCase)
        })
        if ($matchingSources.Count -eq 0) {
            $conflicts.Add([pscustomobject]@{ target = [string]$previousEntry.target; reason = "Previously managed source is missing from the current Kit: $($previousEntry.source)" })
            continue
        }
        if ($matchingSources.Count -gt 1) {
            $conflicts.Add([pscustomobject]@{ target = [string]$previousEntry.target; reason = "Current Kit contains duplicate source entries: $($previousEntry.source)" })
            continue
        }
        try { $previousTarget = Get-KitCanonicalPath ([string]$previousEntry.target) }
        catch {
            $conflicts.Add([pscustomobject]@{ target = [string]$previousEntry.target; reason = 'Previously managed target path is invalid; refusing to orphan it.' })
            continue
        }
        if (-not [string]::Equals($previousTarget, [string]$matchingSources[0].target, [System.StringComparison]::OrdinalIgnoreCase)) {
            $conflicts.Add([pscustomobject]@{ target = $previousTarget; reason = "Managed source target changed; refusing to orphan the previous target: $($previousEntry.source)" })
        }
    }
    foreach ($source in $sources) {
        $previous = Get-PreviousEntry $manifest $source.target $source.kind
        if ($source.kind -eq 'file') {
            $exists = Test-Path -LiteralPath $source.target -PathType Leaf
            $currentHash = if ($exists) { Get-FileHashHex $source.target } else { $null }
            if ($exists -and $null -eq $previous) {
                if ($currentHash -eq $source.sha256) {
                    $state = 'adopt'
                }
                else {
                    $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'Existing file is not managed and differs from kit source.' })
                    $state = 'conflict'
                }
            }
            elseif (-not $exists -and $null -ne $previous) {
                $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'Previously managed file is missing.' })
                $state = 'conflict'
            }
            elseif (-not $exists) { $state = 'create' }
            elseif ($currentHash -eq $source.sha256) { $state = 'keep' }
            elseif ($currentHash -eq [string]$previous.sha256) { $state = 'replace' }
            else {
                $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'Managed file changed since the last install.' })
                $state = 'conflict'
            }
            $actions.Add([pscustomobject]@{ state = $state; source = $source.source; sourceRel = $source.sourceRel; target = $source.target; kind = 'file'; sha256 = $source.sha256; currentHash = $currentHash; previous = $previous })
            $newFiles.Add([pscustomobject]@{ kind = 'file'; source = $source.sourceRel; target = $source.target; sha256 = $source.sha256 })
        }
        else {
            $currentText = Read-TextOrEmpty $source.target
            $blockInfo = Get-ManagedBlock $currentText
            $currentHash = if ($blockInfo.exists) { Get-TextHashHex $blockInfo.text } else { $null }
            if ($null -eq $previous) {
                if (-not $blockInfo.exists) { $state = 'append' }
                elseif ($currentHash -eq $source.sha256) { $state = 'adopt' }
                else {
                    $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'A different CODEX-KIT block already exists.' })
                    $state = 'conflict'
                }
            }
            elseif (-not $blockInfo.exists) {
                $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'Previously managed AGENTS block is missing.' })
                $state = 'conflict'
            }
            elseif ($currentHash -eq $source.sha256) { $state = 'keep' }
            elseif ($currentHash -eq [string]$previous.sha256) { $state = 'replace' }
            else {
                $conflicts.Add([pscustomobject]@{ target = $source.target; reason = 'Managed AGENTS block changed since the last install.' })
                $state = 'conflict'
            }
            $actions.Add([pscustomobject]@{ state = $state; source = $source.source; sourceRel = $source.sourceRel; target = $source.target; kind = 'block'; sha256 = $source.sha256; currentHash = $currentHash; block = $source.content; currentText = $currentText; blockInfo = $blockInfo; previous = $previous })
            $newFiles.Add([pscustomobject]@{ kind = 'block'; source = $source.sourceRel; target = $source.target; sha256 = $source.sha256 })
        }
    }
    $newManifest = [pscustomobject]@{ schemaVersion = 1; installedAtUtc = [DateTime]::UtcNow.ToString('o'); files = $newFiles.ToArray() }
    [pscustomobject]@{ context = $Context; actions = $actions.ToArray(); conflicts = $conflicts.ToArray(); manifest = $newManifest; oldManifest = $manifest }
}

function Show-InstallPlan($Plan) {
    foreach ($action in $Plan.actions) { Write-Host ('{0,-8} {1}' -f $action.state.ToUpperInvariant(), $action.target) }
    foreach ($conflict in $Plan.conflicts) { Write-Warning ('CONFLICT {0} :: {1}' -f $conflict.target, $conflict.reason) }
}

function Get-BlockUpdatedText($Action) {
    $current = [string]$Action.currentText
    $info = $Action.blockInfo
    if ($info.exists) { return $current.Substring(0, $info.start) + $Action.block + $current.Substring($info.end) }
    if ([string]::IsNullOrWhiteSpace($current)) { return $Action.block + [System.Environment]::NewLine }
    $separator = if ($current.EndsWith([System.Environment]::NewLine)) { [System.Environment]::NewLine } else { [System.Environment]::NewLine + [System.Environment]::NewLine }
    return $current + $separator + $Action.block + [System.Environment]::NewLine
}

function Save-InstallBackup($Plan, [string]$BackupId) {
    $backupDir = Join-Path (Join-Path $Plan.context.StateRoot 'backups') $BackupId
    foreach ($protectedPath in @($Plan.context.StateRoot, $backupDir, $Plan.context.ManifestPath)) { Assert-KitNoReparsePointPath $protectedPath }
    foreach ($action in $Plan.actions) { Assert-KitNoReparsePointPath $action.target }
    if (Test-Path -LiteralPath $backupDir) { throw "Backup ID already exists: $BackupId" }
    New-Item -ItemType Directory -Path (Join-Path $backupDir 'files') -Force | Out-Null
    $ops = New-Object System.Collections.Generic.List[object]
    $i = 0
    foreach ($action in $Plan.actions | Where-Object { $_.state -in @('create','replace','append') }) {
        Assert-KitNoReparsePointPath $action.target
        $exists = Test-Path -LiteralPath $action.target -PathType Leaf
        $beforeHash = if ($exists) { Get-FileHashHex $action.target } else { $null }
        $backupRel = $null
        $beforeBlock = $null
        $beforeFileExists = $exists
        if ($exists) {
            $backupRel = 'files\' + $i.ToString('D3') + '-' + [System.IO.Path]::GetFileName($action.target)
            $backupPath = Join-Path $backupDir $backupRel
            Assert-KitNoReparsePointPath $backupPath
            Copy-Item -LiteralPath $action.target -Destination $backupPath -Force
            if ((Get-FileHashHex $backupPath) -ne $beforeHash) { throw "Backup hash mismatch: $($action.target)" }
        }
        if ($action.kind -eq 'block' -and $action.blockInfo.exists) { $beforeBlock = [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($action.blockInfo.text)) }
        $ops.Add([pscustomobject]@{
            kind = $action.kind
            target = $action.target
            beforeExists = $exists
            beforeHash = $beforeHash
            backupRel = $backupRel
            afterHash = $action.sha256
            beforeBlockBase64 = $beforeBlock
            beforeFileExists = $beforeFileExists
        })
        $i++
    }
    $manifestBefore = if (Test-Path -LiteralPath $Plan.context.ManifestPath -PathType Leaf) { [Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes([System.IO.File]::ReadAllText($Plan.context.ManifestPath))) } else { $null }
    $manifestText = $Plan.manifest | ConvertTo-Json -Depth 8
    $snapshot = [pscustomobject]@{
        schemaVersion = 1
        backupId = $BackupId
        createdAtUtc = [DateTime]::UtcNow.ToString('o')
        operations = $ops.ToArray()
        manifestBeforeBase64 = $manifestBefore
        manifestBeforeExists = ($null -ne $manifestBefore)
        manifestBeforeHash = if ($null -ne $manifestBefore) { Get-TextHashHex ([System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($manifestBefore))) } else { $null }
        manifestAfterHash = Get-TextHashHex $manifestText
    }
    $snapshotPath = Join-Path $backupDir 'snapshot.json'
    Assert-KitNoReparsePointPath $snapshotPath
    $snapshot | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $snapshotPath -Encoding UTF8
    [pscustomobject]@{ dir = $backupDir; path = $snapshotPath; snapshot = $snapshot; manifestText = $manifestText }
}

function Remove-ManagedBlock([string]$Text, $Info) {
    if (-not $Info.exists) { return $Text }
    $out = $Text.Substring(0, $Info.start) + $Text.Substring($Info.end)
    return $out
}

function Assert-KitSnapshotSafe($Context, $Snapshot) {
    if ($null -eq $Snapshot -or $Snapshot.schemaVersion -ne 1 -or $Snapshot.backupId -notmatch '^\d{8}-\d{9}$' -or $null -eq $Snapshot.operations) { throw 'Backup snapshot is invalid.' }
    if ($null -eq $Snapshot.manifestAfterHash -or [string]$Snapshot.manifestAfterHash -notmatch '^[0-9a-fA-F]{64}$') { throw 'Backup snapshot manifest hash is invalid.' }
    $backupRoot = Get-KitCanonicalPath (Join-Path $Context.StateRoot 'backups')
    $backupDir = Get-KitCanonicalPath (Join-Path $backupRoot ([string]$Snapshot.backupId))
    if (-not (Test-KitPathWithin $backupDir $backupRoot)) { throw 'Backup snapshot directory is outside the managed backup root.' }
    foreach ($protectedPath in @($Context.StateRoot, $backupRoot, $backupDir, $Context.ManifestPath)) { Assert-KitNoReparsePointPath $protectedPath }

    $allowedFileRoots = @(
        (Get-KitCanonicalPath $Context.SkillsHome),
        (Get-KitCanonicalPath (Join-Path $Context.CodexHome 'agents')),
        (Get-KitCanonicalPath (Join-Path $Context.CodexHome 'hooks'))
    )
    foreach ($op in @($Snapshot.operations)) {
        if ($null -eq $op -or [string]::IsNullOrWhiteSpace([string]$op.target)) { throw 'Backup operation has no target.' }
        $target = Get-KitCanonicalPath ([string]$op.target)
        Assert-KitNoReparsePointPath $target
        if ($op.kind -eq 'file') {
            $allowed = $false
            foreach ($root in $allowedFileRoots) { if (Test-KitPathWithin $target $root) { $allowed = $true; break } }
            if (-not $allowed) { throw "Backup file target is outside managed roots: $target" }
            if ([string]$op.afterHash -notmatch '^[0-9a-fA-F]{64}$') { throw "Backup operation has an invalid after hash: $target" }
        }
        elseif ($op.kind -eq 'block') {
            if (-not [string]::Equals($target, $Context.GlobalAgentsPath, [System.StringComparison]::OrdinalIgnoreCase)) { throw "Backup block target is not the managed global AGENTS.md: $target" }
            if ([string]$op.afterHash -notmatch '^[0-9a-fA-F]{64}$') { throw "Backup operation has an invalid after hash: $target" }
            if ($null -ne $op.beforeBlockBase64) {
                try { [void][Convert]::FromBase64String([string]$op.beforeBlockBase64) }
                catch { throw "Backup operation has invalid prior block data: $target" }
            }
        }
        else { throw "Backup operation kind is invalid: $($op.kind)" }
        $op.target = $target

        if ($op.beforeExists) {
            if ([string]$op.beforeHash -notmatch '^[0-9a-fA-F]{64}$') { throw "Backup operation has an invalid before hash: $target" }
            $relative = [string]$op.backupRel
            if ([string]::IsNullOrWhiteSpace($relative) -or [System.IO.Path]::IsPathRooted($relative)) { throw "Backup file path is invalid: $target" }
            if (@($relative -split '[\\/]+' | Where-Object { $_ -eq '.' -or $_ -eq '..' }).Count -gt 0) { throw "Backup file path contains traversal: $target" }
            $backupPath = Get-KitCanonicalPath (Join-Path $backupDir $relative)
            if (-not (Test-KitPathWithin $backupPath $backupDir)) { throw "Backup file is outside its BackupId directory: $target" }
            Assert-KitNoReparsePointPath $backupPath
        }
        elseif (-not [string]::IsNullOrEmpty([string]$op.backupRel)) { throw "Unexpected backup file path for a target with no prior file: $target" }
    }

    if ($Snapshot.manifestBeforeExists) {
        if ([string]::IsNullOrWhiteSpace([string]$Snapshot.manifestBeforeBase64) -or [string]$Snapshot.manifestBeforeHash -notmatch '^[0-9a-fA-F]{64}$') { throw 'Backup snapshot prior manifest is invalid.' }
        try { $manifestBefore = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$Snapshot.manifestBeforeBase64)) }
        catch { throw 'Backup snapshot prior manifest is not valid base64.' }
        if ((Get-TextHashHex $manifestBefore) -ne [string]$Snapshot.manifestBeforeHash) { throw 'Backup snapshot prior manifest hash does not match.' }
    }
    elseif (-not [string]::IsNullOrEmpty([string]$Snapshot.manifestBeforeBase64) -or -not [string]::IsNullOrEmpty([string]$Snapshot.manifestBeforeHash)) { throw 'Backup snapshot has unexpected prior manifest data.' }
}

function Restore-KitSnapshot($Context, $Snapshot, [switch]$AllowNotApplied) {
    Assert-KitSnapshotSafe $Context $Snapshot
    $conflicts = New-Object System.Collections.Generic.List[string]
    foreach ($op in $Snapshot.operations) {
        Assert-KitNoReparsePointPath $op.target
        if ($op.kind -eq 'file') {
            $exists = Test-Path -LiteralPath $op.target -PathType Leaf
            $hash = if ($exists) { Get-FileHashHex $op.target } else { $null }
            $after = [string]$op.afterHash
            $before = [string]$op.beforeHash
            $alreadyBefore = if ($op.beforeExists) { $exists -and $hash -eq $before } else { -not $exists }
            $isAfter = $exists -and $hash -eq $after
            if (-not $isAfter -and -not ($AllowNotApplied -and $alreadyBefore)) { $conflicts.Add($op.target) }
            if ($op.beforeExists) {
                $backupPath = Join-Path (Join-Path $Context.StateRoot 'backups') (Join-Path $Snapshot.backupId $op.backupRel)
                Assert-KitNoReparsePointPath $backupPath
                if (-not (Test-Path -LiteralPath $backupPath -PathType Leaf) -or (Get-FileHashHex $backupPath) -ne [string]$op.beforeHash) { $conflicts.Add($backupPath) }
            }
        }
        else {
            $currentText = Read-TextOrEmpty $op.target
            $info = Get-ManagedBlock $currentText
            $hash = if ($info.exists) { Get-TextHashHex $info.text } else { $null }
            $beforeText = if ($null -ne $op.beforeBlockBase64) { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($op.beforeBlockBase64)) } else { $null }
            $beforeBlockHash = if ($null -ne $beforeText) { Get-TextHashHex $beforeText } else { $null }
            $alreadyBefore = if ($null -ne $beforeText) { $info.exists -and $hash -eq $beforeBlockHash } else { -not $info.exists }
            $isAfter = $info.exists -and $hash -eq [string]$op.afterHash
            if (-not $isAfter -and -not ($AllowNotApplied -and $alreadyBefore)) { $conflicts.Add($op.target) }
            if ($op.beforeExists) {
                $backupPath = Join-Path (Join-Path $Context.StateRoot 'backups') (Join-Path $Snapshot.backupId $op.backupRel)
                Assert-KitNoReparsePointPath $backupPath
                if (-not (Test-Path -LiteralPath $backupPath -PathType Leaf) -or (Get-FileHashHex $backupPath) -ne [string]$op.beforeHash) { $conflicts.Add($backupPath) }
            }
        }
    }
    $manifestExists = Test-Path -LiteralPath $Context.ManifestPath -PathType Leaf
    $manifestHash = if ($manifestExists) { Get-FileHashHex $Context.ManifestPath } else { $null }
    $manifestIsAfter = $manifestExists -and $manifestHash -eq [string]$Snapshot.manifestAfterHash
    $manifestBeforeHash = [string]$Snapshot.manifestBeforeHash
    $manifestAlreadyBefore = if ($Snapshot.manifestBeforeExists) { $manifestExists -and $manifestHash -eq $manifestBeforeHash } else { -not $manifestExists }
    if (-not $manifestIsAfter -and -not ($AllowNotApplied -and $manifestAlreadyBefore)) { $conflicts.Add($Context.ManifestPath) }
    if ($conflicts.Count -gt 0) { throw ('Rollback conflict; no files changed: ' + ($conflicts -join ', ')) }

    $restoreOps = @($Snapshot.operations)
    [array]::Reverse($restoreOps)
    foreach ($op in $restoreOps) {
        Assert-KitNoReparsePointPath $op.target
        if ($op.kind -eq 'file') {
            $exists = Test-Path -LiteralPath $op.target -PathType Leaf
            $hash = if ($exists) { Get-FileHashHex $op.target } else { $null }
            $before = [string]$op.beforeHash
            $alreadyBefore = if ($op.beforeExists) { $exists -and $hash -eq $before } else { -not $exists }
            if ($alreadyBefore) { continue }
            if ($op.beforeExists) {
                $backup = Join-Path (Join-Path $Context.StateRoot 'backups') (Join-Path $Snapshot.backupId $op.backupRel)
                Assert-KitNoReparsePointPath $backup
                if (-not (Test-Path -LiteralPath $backup -PathType Leaf)) { throw "Rollback backup missing: $backup" }
                New-Item -ItemType Directory -Path (Split-Path -Parent $op.target) -Force | Out-Null
                Assert-KitNoReparsePointPath $op.target
                Copy-Item -LiteralPath $backup -Destination $op.target -Force
                if ((Get-FileHashHex $op.target) -ne [string]$op.beforeHash) { throw "Restored file hash mismatch: $($op.target)" }
            }
            elseif ($exists) { Assert-KitNoReparsePointPath $op.target; Remove-Item -LiteralPath $op.target -Force }
        }
        else {
            $currentText = Read-TextOrEmpty $op.target
            $info = Get-ManagedBlock $currentText
            $currentHash = if ($info.exists) { Get-TextHashHex $info.text } else { $null }
            $beforeText = if ($null -ne $op.beforeBlockBase64) { [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($op.beforeBlockBase64)) } else { $null }
            $beforeHash = if ($null -ne $beforeText) { Get-TextHashHex $beforeText } else { $null }
            $alreadyBefore = if ($null -ne $beforeText) { $info.exists -and $currentHash -eq $beforeHash } else { -not $info.exists }
            if ($alreadyBefore) { continue }
            if ($null -ne $beforeText) { $newText = $currentText.Substring(0, $info.start) + $beforeText + $currentText.Substring($info.end) }
            else { $newText = Remove-ManagedBlock $currentText $info }
            if (-not $op.beforeFileExists -and [string]::IsNullOrWhiteSpace($newText)) {
                if (Test-Path -LiteralPath $op.target -PathType Leaf) { Assert-KitNoReparsePointPath $op.target; Remove-Item -LiteralPath $op.target -Force }
            }
            else { Write-AtomicUtf8 $op.target $newText }
        }
    }
    if ($Snapshot.manifestBeforeExists) {
        $priorManifest = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($Snapshot.manifestBeforeBase64))
        Write-AtomicUtf8 $Context.ManifestPath $priorManifest
    }
    elseif (Test-Path -LiteralPath $Context.ManifestPath -PathType Leaf) { Assert-KitNoReparsePointPath $Context.ManifestPath; Remove-Item -LiteralPath $Context.ManifestPath -Force }
}

function Invoke-KitInstall($Plan) {
    if ($Plan.conflicts.Count -gt 0) { throw ('Install conflicts found: ' + (($Plan.conflicts | ForEach-Object { $_.target }) -join ', ')) }
    $backupId = [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmssfff')
    $saved = Save-InstallBackup $Plan $backupId
    try {
        foreach ($action in $Plan.actions) {
            if ($action.kind -eq 'file' -and $action.state -in @('create','replace')) {
                Assert-KitNoReparsePointPath $action.target
                New-Item -ItemType Directory -Path (Split-Path -Parent $action.target) -Force | Out-Null
                Assert-KitNoReparsePointPath $action.target
                Copy-Item -LiteralPath $action.source -Destination $action.target -Force
                if ((Get-FileHashHex $action.target) -ne $action.sha256) { throw "Installed file hash mismatch: $($action.target)" }
            }
            elseif ($action.state -in @('append','replace') -and $action.kind -eq 'block') {
                $newText = Get-BlockUpdatedText $action
                Write-AtomicUtf8 $action.target $newText
                $installedBlock = Get-ManagedBlock (Read-TextOrEmpty $action.target)
                if (-not $installedBlock.exists -or (Get-TextHashHex $installedBlock.text) -ne $action.sha256) { throw 'Installed global AGENTS block hash mismatch.' }
            }
        }
        Write-AtomicUtf8 $Plan.context.ManifestPath $saved.manifestText
        if ((Get-FileHashHex $Plan.context.ManifestPath) -ne $saved.snapshot.manifestAfterHash) { throw 'Install manifest hash mismatch.' }
        Write-Host "Install complete. Backup ID: $backupId"
        return $backupId
    }
    catch {
        try { Restore-KitSnapshot $Plan.context $saved.snapshot -AllowNotApplied }
        catch { Write-Error ('Automatic rollback also failed: ' + $_.Exception.Message) }
        throw
    }
}
