Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.IO.Compression
. (Join-Path $PSScriptRoot 'Manifest.Common.ps1')
$script:ProfileBuiltinMarketplaces = @('openai-bundled','openai-primary-runtime','openai-curated','openai-cloudflare')

function Get-ProfileContext {
    $profile = $env:USERPROFILE
    if ([string]::IsNullOrWhiteSpace($profile)) { throw 'USERPROFILE is not set.' }
    $codex = $env:CODEX_HOME
    if ([string]::IsNullOrWhiteSpace($codex)) { $codex = Join-Path $profile '.codex' }
    $local = $env:LOCALAPPDATA
    if ([string]::IsNullOrWhiteSpace($local)) { throw 'LOCALAPPDATA is not set.' }
    [pscustomobject]@{
        RepoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
        Profile = [IO.Path]::GetFullPath($profile)
        CodexHome = [IO.Path]::GetFullPath($codex)
        AgentsSkills = [IO.Path]::GetFullPath((Join-Path $profile '.agents\skills'))
        CodexSkills = [IO.Path]::GetFullPath((Join-Path $codex 'skills'))
        ConfigPath = [IO.Path]::GetFullPath((Join-Path $codex 'config.toml'))
        StateRoot = [IO.Path]::GetFullPath((Join-Path $local 'CodexKit'))
    }
}

function Get-ProfileFullPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or -not [IO.Path]::IsPathRooted($Path)) { throw 'An absolute path is required.' }
    [IO.Path]::GetFullPath($Path)
}

function Test-ProfileWithin([string]$Path, [string]$Root, [switch]$AllowSame) {
    $p = Get-ProfileFullPath $Path
    $r = Get-ProfileFullPath $Root
    if ([string]::Equals($p,$r,[StringComparison]::OrdinalIgnoreCase)) { return [bool]$AllowSame }
    $prefix = $r.TrimEnd([IO.Path]::DirectorySeparatorChar,[IO.Path]::AltDirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    return $p.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)
}

function Assert-ProfileNoReparsePath([string]$Path) {
    $full = Get-ProfileFullPath $Path
    $root = [IO.Path]::GetPathRoot($full)
    $current = $root
    $parts = $full.Substring($root.Length).Split([char[]]@('\','/'),[StringSplitOptions]::RemoveEmptyEntries)
    foreach ($part in @('') + $parts) {
        if ($part -ne '') { $current = Join-Path $current $part }
        try { $attrs = [IO.File]::GetAttributes($current) }
        catch {
            $e = $_.Exception
            $missing = $false
            while ($null -ne $e) {
                if ($e -is [IO.FileNotFoundException] -or $e -is [IO.DirectoryNotFoundException]) { $missing = $true; break }
                $e = $e.InnerException
            }
            if ($missing) { return }
            throw "Cannot safely inspect path component: $current"
        }
        if (($attrs -band [IO.FileAttributes]::ReparsePoint) -ne 0) { throw "Refusing a reparse-point path component: $current" }
    }
}

function Get-ProfileHash([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-ProfileTextHash([string]$Text) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { ([BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-','').ToLowerInvariant() }
    finally { $sha.Dispose() }
}

function Write-ProfileJson([string]$Path,$Value) {
    Assert-ProfileNoReparsePath $Path
    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    Assert-ProfileNoReparsePath $Path
    $temp = $Path + '.tmp-' + [guid]::NewGuid().ToString('N')
    Assert-ProfileNoReparsePath $temp
    $json = $Value | ConvertTo-Json -Depth 20
    [IO.File]::WriteAllText($temp,$json,(New-Object Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        $old = $Path + '.old'
        [IO.File]::Replace($temp,$Path,$old)
        if (Test-Path -LiteralPath $old -PathType Leaf) { Remove-Item -LiteralPath $old -Force }
    }
    else { [IO.File]::Move($temp,$Path) }
}

function Test-ProfileExcluded([string]$RelativePath,[string]$Name) {
    $parts = @($RelativePath -split '[\\/]')
    $bad = @('.git','.venv','venv','node_modules','__pycache__','.pytest_cache','.mypy_cache','.ruff_cache','.cache','cache','caches','memories','memory','history','histories','auth','tokens','cookies','credentials','secrets','backups','staging','profile-restores')
    foreach ($part in $parts) { if ($bad -contains $part.ToLowerInvariant()) { return $true } }
    if ($Name -match '(?i)^(auth|credentials?|cookies?|tokens?|secrets?|history|memories)([._-]|$)') { return $true }
    if ($Name -match '(?i)\.(log|sqlite|db|bak|tmp|cache)$') { return $true }
    return $false
}

function ConvertTo-ProfilePortableText([string]$Text) {
    $out = [regex]::Replace($Text,'(?i)([?&](?:access[_-]?token|sealed[_-]?token|api[_-]?key|apikey|client[_-]?secret|auth[_-]?token|token|secret|signature|sig|key)=)[^&#\s"''<>]+', '${1}[REDACTED]')
    $out = [regex]::Replace($out,'(?i)[A-Z]:[\\/]+Users[\\/]+[^\\/\s"''<>]+', '$$env:USERPROFILE')
    $out = [regex]::Replace($out,'(?i)%USERPROFILE%','$$env:USERPROFILE')
    return ($out -replace "`r`n", "`n")
}

function Get-ProfileSecretType([string]$Text) {
    foreach ($match in [regex]::Matches($Text,'(?im)^\s*(?:api[_-]?key|access[_-]?token|client[_-]?secret|password|secret)\s*[:=]\s*["'']([^"'']{8,})["'']')) {
        if ($match.Groups[1].Value -notmatch '(?i)^(?:your(?:[-_ ].*)?|example(?:[-_ ].*)?|replace(?:[-_ ].*)?|placeholder|change[-_ ]?me|insert(?:[-_ ].*)?|dummy|fake|<[^>]+>|x{4,}|\.{3,})$') { return 'credential-assignment' }
    }
    $patterns = @(
        @{ type='private-key'; pattern='-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----' },
        @{ type='github-token'; pattern='(?i)\bgh[pousr]_[A-Za-z0-9]{20,}\b' },
        @{ type='openai-key'; pattern='(?i)\bsk-(?:proj-|live-|svcacct-)?[A-Za-z0-9_-]{24,}\b' },
        @{ type='aws-access-key'; pattern='\bAKIA[0-9A-Z]{16}\b' },
        @{ type='slack-token'; pattern='xox[baprs]-[A-Za-z0-9-]{20,}' }
    )
    foreach ($item in $patterns) { if ([regex]::IsMatch($Text,$item.pattern)) { return $item.type } }
    return $null
}

function Test-ProfileMarketplaceUrl([string]$Value) {
    if ([string]::IsNullOrWhiteSpace($Value)) { return $false }
    $uri = $null
    if (-not [Uri]::TryCreate($Value,[UriKind]::Absolute,[ref]$uri)) { return $false }
    if ($uri.Scheme -cne 'https' -or $uri.Host -cne 'github.com' -or $uri.UserInfo -ne '' -or $uri.Query -ne '' -or $uri.Fragment -ne '' -or $uri.Port -ne 443) { return $false }
    return $Value -cmatch '^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(?:\.git)?/?$'
}

function ConvertFrom-ProfileTomlScalar([string]$Value) {
    $v = $Value.Trim()
    if ($v -match '^"((?:[^"\\]|\\.)*)"$') { return [regex]::Replace($Matches[1],'\\(["\\])','$1') }
    if ($v -match "^'([^']*)'$") { return $Matches[1] }
    if ($v -match '^(true|false)$') { return [bool]::Parse($v) }
    return $null
}

function Read-ProfileCodexConfig([string]$Path, [switch]$PreferencesOnly, [switch]$IncludeDisabled) {
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw 'Codex config.toml is missing.' }
    Assert-ProfileNoReparsePath $Path
    $lines = [IO.File]::ReadAllLines($Path)
    $plugins = New-Object System.Collections.Generic.List[object]
    $markets = @{}
    $preferences = New-Object System.Collections.Generic.List[object]
    $section = ''
    $pluginSection = $null
    $pluginMarketplace = $null
    foreach ($line in $lines) {
        if ($line -match '^\s*\[([^\]]+)\]\s*(?:#.*)?$') {
            $section = $Matches[1].Trim()
            $pluginSection = $null
            $pluginMarketplace = $null
            if ($section -match '^plugins\.(?:"([^"]+)"|''([^'']+)''|([^.\s]+))$') {
                $name = if ($Matches[1]) { $Matches[1] } elseif ($Matches[2]) { $Matches[2] } else { $Matches[3] }
                $pluginSection = $name
            }
            continue
        }
        if ($section -match '^marketplaces\.(?:"([^"]+)"|''([^'']+)''|([^.\s]+))$') {
            $market = if ($Matches[1]) { $Matches[1] } elseif ($Matches[2]) { $Matches[2] } else { $Matches[3] }
            if (-not $markets.ContainsKey($market)) { $markets[$market] = [pscustomobject]@{ type=$null; source=$null } }
            if ($line -match '^\s*marketplaceSource\s*=\s*\{[^}]*source\s*=\s*("[^"]+"|''[^'']+'')') {
                $markets[$market] = [pscustomobject]@{ type='git'; source=(ConvertFrom-ProfileTomlScalar $Matches[1]) }
            }
            elseif ($line -match '^\s*marketplaceSource\.source\s*=\s*("[^"]+"|''[^'']+'')') {
                $markets[$market] = [pscustomobject]@{ type='git'; source=(ConvertFrom-ProfileTomlScalar $Matches[1]) }
            }
            elseif ($line -match '^\s*source_type\s*=\s*("[^"]+"|''[^'']+'')') {
                $markets[$market].type = ConvertFrom-ProfileTomlScalar $Matches[1]
            }
            elseif ($line -match '^\s*source\s*=\s*("[^"]+"|''[^'']+'')') {
                $markets[$market].source = ConvertFrom-ProfileTomlScalar $Matches[1]
            }
        }
        if ($null -ne $pluginSection -and $line -match '^\s*enabled\s*=\s*(true|false)\s*(?:#.*)?$' -and ($IncludeDisabled -or $Matches[1] -eq 'true')) {
            $enabled = $Matches[1] -eq 'true'
            $parts = $pluginSection -split '@',2
            if ($parts.Count -eq 2) { $plugins.Add([pscustomobject]@{ id=$parts[0]; marketplace=$parts[1]; enabled=$enabled }) }
            else { $plugins.Add([pscustomobject]@{ id=$pluginSection; marketplace=[string]$pluginMarketplace; enabled=$enabled }) }
        }
        if ($null -ne $pluginSection -and $line -match '^\s*marketplace\s*=\s*("[^"]+"|''[^'']+'')') {
            $pluginMarketplace = ConvertFrom-ProfileTomlScalar $Matches[1]
            foreach ($plugin in @($plugins | Where-Object { $_.id -ceq $pluginSection })) { $plugin.marketplace = [string]$pluginMarketplace }
        }
        if ($section -in @('tui','ui') -and $line -match '^\s*locale_override\s*=\s*("[^"]+"|''[^'']+'')') {
            $locale = ConvertFrom-ProfileTomlScalar $Matches[1]
            if ($null -ne $locale) { $preferences.Add([pscustomobject]@{ section='tui'; key='locale_override'; type='string'; value=$locale }) }
        }
        if ($section -eq 'features' -and $line -match '^\s*memories\s*=\s*(true|false)\s*(?:#.*)?$') {
            $preferences.Add([pscustomobject]@{ section='features'; key='memories'; type='bool'; value=($Matches[1] -eq 'true') })
        }
    }
    $selectedMarkets = New-Object System.Collections.Generic.List[object]
    foreach ($market in @($plugins | ForEach-Object marketplace | Where-Object { $_ -and -not $PreferencesOnly } | Select-Object -Unique)) {
        if ($script:ProfileBuiltinMarketplaces -ccontains $market) { $selectedMarkets.Add([pscustomobject]@{ name=$market; type='builtin'; source=$null }) }
        elseif (-not $markets.ContainsKey($market)) { throw "MISSING marketplace source for enabled plugin market: $market" }
        elseif ($markets[$market].type -ne 'git' -or -not (Test-ProfileMarketplaceUrl ([string]$markets[$market].source))) { throw "CONFLICT unsafe marketplace source for enabled plugin market: $market" }
        else { $selectedMarkets.Add([pscustomobject]@{ name=$market; type='git'; source=[string]$markets[$market].source }) }
    }
    [pscustomobject]@{
        plugins=@($plugins | Sort-Object marketplace,id -Unique)
        marketplaces=$selectedMarkets.ToArray()
        preferences=@($preferences | Sort-Object section,key -Unique)
    }
}

function Get-ProfilePluginInventory([switch]$IncludeExcluded) {
    $cmd = Get-Command codex -ErrorAction SilentlyContinue
    if ($null -eq $cmd) { throw 'Codex CLI is missing; plugin inventory cannot be verified.' }
    try { $output = @(& $cmd.Source plugin list --json 2>&1) }
    catch { throw 'Plugin inventory could not be read; sign in to Codex and retry. Raw output withheld.' }
    if ($LASTEXITCODE -ne 0) { throw 'Plugin inventory could not be read; sign in to Codex and retry. Raw output withheld.' }
    try { $data = ($output -join [Environment]::NewLine) | ConvertFrom-Json }
    catch { throw 'Codex plugin list returned invalid JSON.' }
    if ($null -eq $data -or -not $data.PSObject.Properties['installed']) { throw 'Codex plugin inventory has no installed list.' }
    foreach ($plugin in @($data.installed)) {
        foreach ($key in @('name','marketplaceName','installed','enabled')) {
            if (-not $plugin.PSObject.Properties[$key]) { throw 'Codex plugin inventory entry is incomplete.' }
        }
        if ($plugin.installed -isnot [bool] -or $plugin.enabled -isnot [bool]) { throw 'Codex plugin inventory flags are invalid.' }
        if ($IncludeExcluded -or ($plugin.installed -and $plugin.enabled)) { $plugin }
    }
}

function ConvertTo-ProfilePluginManifest([object[]]$Inventory) {
    $plugins = New-Object System.Collections.Generic.List[object]
    $markets = @{}
    foreach ($plugin in $Inventory) {
        $id = [string]$plugin.name; $market = [string]$plugin.marketplaceName
        if ($id -notmatch '^[A-Za-z0-9._-]+$' -or $market -notmatch '^[A-Za-z0-9._-]+$') { throw 'Codex plugin identifier is not portable.' }
        $policy = if ($plugin.PSObject.Properties['installPolicy']) { [string]$plugin.installPolicy } else { 'AVAILABLE' }
        if ($policy -notin @('AVAILABLE','INSTALLED_BY_DEFAULT')) { throw "Unsupported plugin install policy: $id" }
        $source = if ($plugin.PSObject.Properties['marketplaceSource']) { $plugin.marketplaceSource } else { $null }
        if ($market -ceq 'openai-cloudflare') {
            $record = [pscustomobject]@{ name=$market; type='kit'; source='marketplaces/openai-cloudflare' }
        } elseif ($script:ProfileBuiltinMarketplaces -ccontains $market) {
            $record = [pscustomobject]@{ name=$market; type='builtin'; source=$null }
        } elseif ($market -ceq 'openai-curated-remote') {
            $record = [pscustomobject]@{ name=$market; type='remote'; source=$null }
        } elseif ($null -ne $source -and $source.PSObject.Properties['sourceType'] -and $source.sourceType -eq 'git' -and $source.PSObject.Properties['source'] -and (Test-ProfileMarketplaceUrl ([string]$source.source))) {
            $record = [pscustomobject]@{ name=$market; type='git'; source=[string]$source.source }
        } else { throw "MISSING portable marketplace source for installed plugin: $id@$market" }
        if ($markets.ContainsKey($market) -and (($markets[$market].type -ne $record.type) -or ($markets[$market].source -cne $record.source))) { throw "CONFLICT marketplace sources: $market" }
        $markets[$market] = $record
        $plugins.Add([pscustomobject]@{ id=$id; marketplace=$market; installPolicy=$policy; restoreMethod=$(if ($policy -eq 'INSTALLED_BY_DEFAULT' -or $record.type -eq 'builtin') { 'account' } else { 'install' }) })
    }
    [pscustomobject]@{ plugins=@($plugins | Sort-Object marketplace,id -Unique); marketplaces=@($markets.Values | Sort-Object name) }
}

function Get-ProfilePluginReconciliation([object[]]$Inventory,[object[]]$Configured) {
    if ($null -eq $Inventory) { $Inventory=@() }
    if ($null -eq $Configured) { $Configured=@() }
    $rows = New-Object System.Collections.Generic.List[object]
    foreach ($p in $Inventory) {
        $id = [string]$p.name+'@'+[string]$p.marketplaceName
        if ($id -cnotmatch '^[A-Za-z0-9._-]+@[A-Za-z0-9._-]+$') { throw 'Invalid CLI plugin identity.' }
        $matches = @($Configured | Where-Object { ([string]$_.id+'@'+[string]$_.marketplace) -ceq $id })
        $configEnabled = if ($matches.Count) { [bool]$matches[0].enabled } else { $null }
        $kind = if ($p.marketplaceName -in @('openai-bundled','openai-primary-runtime','openai-curated')) { 'builtin' } elseif ($p.PSObject.Properties['installPolicy'] -and $p.installPolicy -eq 'INSTALLED_BY_DEFAULT') { 'account' } else { 'installable' }
        $included = $p.installed -and $p.enabled
        $rows.Add([pscustomobject]@{ id=$id; kind=$kind; installed=[bool]$p.installed; enabled=[bool]$p.enabled; configuredEnabled=$configEnabled; reconciliation=$(if (-not $matches.Count) {'cli-only'} elseif ($configEnabled -ne $p.enabled) {'enabled-mismatch'} else {'matched'}); selection=$(if ($included) {'included'} else {'excluded'}); session='NOT TESTED'; authorization='NOT TESTED'; action=$(if ($included) {'Use when available in session; verify service login when needed.'} elseif ($kind -in @('builtin','account')) {'Sign in/enable in Codex; do not force-install.'} else {'Excluded; install/enable only with explicit authorization.'}) })
    }
    foreach ($p in $Configured) {
        $id = [string]$p.id+'@'+[string]$p.marketplace
        if ($id -cnotmatch '^[A-Za-z0-9._-]+@(?:[A-Za-z0-9._-]+)?$') { throw 'Invalid config plugin identity.' }
        if (@($rows | Where-Object { $_.id -ceq $id }).Count) { continue }
        $rows.Add([pscustomobject]@{ id=$id; kind='unresolved'; installed=$null; enabled=$null; configuredEnabled=[bool]$p.enabled; reconciliation='config-only'; selection='excluded'; session='NOT TESTED'; authorization='NOT TESTED'; action='Resolve exact CLI identifier; no alias or installation inferred from config.' })
    }
    @($rows | Sort-Object id)
}

function Get-ProfileSafeFiles([string]$Root,[string]$RelativePrefix) {
    $items = New-Object System.Collections.Generic.List[object]
    if (-not (Test-Path -LiteralPath $Root -PathType Container)) { return @() }
    Assert-ProfileNoReparsePath $Root
    $pending = New-Object System.Collections.Generic.Stack[string]
    $pending.Push([IO.Path]::GetFullPath($Root))
    while ($pending.Count -gt 0) {
        $directory = $pending.Pop()
        Assert-ProfileNoReparsePath $directory
        foreach ($file in Get-ChildItem -LiteralPath $directory -File -Force) {
            Assert-ProfileNoReparsePath $file.FullName
            $rel = $file.FullName.Substring($Root.TrimEnd('\').Length).TrimStart('\')
            if (Test-ProfileExcluded $rel $file.Name) { continue }
            $items.Add([pscustomobject]@{ source=$file.FullName; relative=$RelativePrefix + ($rel -replace '\\','/') })
        }
        foreach ($child in Get-ChildItem -LiteralPath $directory -Directory -Force) {
            Assert-ProfileNoReparsePath $child.FullName
            $childRel = $child.FullName.Substring($Root.TrimEnd('\').Length).TrimStart('\')
            if (Test-ProfileExcluded $childRel $child.Name) { continue }
            $pending.Push($child.FullName)
        }
    }
    return $items.ToArray()
}

function Assert-ProfileArchivePath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path.StartsWith('/') -or $Path -match '^[A-Za-z]:' -or $Path.Contains('\')) { throw "Unsafe archive path: $Path" }
    $parts = @($Path -split '/')
    if (@($parts | Where-Object { $_ -eq '' -or $_ -eq '.' -or $_ -eq '..' -or $_ -match ':' }).Count -gt 0) { throw "Unsafe archive path: $Path" }
}

function Assert-ProfileAllowedArchivePath([string]$Path,$Sources=$null) {
    if ($null -eq $Sources) { $Sources = (Read-KitComponentManifest (Get-ProfileContext).RepoRoot).sources }
    foreach ($source in $Sources) {
        $prefix = 'kit/'+$source.path
        if (($source.type -eq 'file' -and $Path -ceq $prefix) -or ($source.type -eq 'directory' -and $Path.StartsWith($prefix+'/',[StringComparison]::Ordinal))) { return }
    }
    # Preserve recognition of old ZIPs; application still requires a matching trusted checkout.
    if ($Path -in @('manifest.json','profile/profile.json','kit/AGENTS.md','kit/CONTEXT.md','kit/NOT_DONE.md','kit/README.md','kit/kit.manifest.json','kit/.gitignore','kit/.editorconfig')) { return }
    if ($Path -match '^profile/skills/(?:user-agents|codex-home)/[^/]+/.+$') { return }
    if ($Path -match '^profile/toolkits/awesome-design-md/.+$') { return }
    foreach ($prefix in @('kit/.github/','kit/integrations/','kit/examples/','kit/.agents/skills/','kit/.codex/agents/','kit/.codex/hooks/','kit/agents/','kit/core/','kit/docs/','kit/hooks/','kit/scripts/','kit/templates/','kit/tests/','kit/profile-overrides/','kit/marketplaces/')) {
        if ($Path.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase)) { return }
    }
    throw "Archive path is outside the Kit allowlist: $Path"
}

function Assert-ProfileArchiveManifest([string]$Archive) {
    $sources = (Read-KitComponentManifest (Get-ProfileContext).RepoRoot).sources
    $entries = @{}
    $stream = [IO.File]::OpenRead($Archive)
    try {
        $zip = New-Object IO.Compression.ZipArchive($stream,[IO.Compression.ZipArchiveMode]::Read,$false)
        try {
            if ($zip.Entries.Count -gt 10000) { throw 'Archive exceeds the 10000-file limit.' }
            $totalLength = [int64]0
            foreach ($entry in $zip.Entries) {
                if ($entry.FullName.EndsWith('/')) { continue }
                Assert-ProfileArchivePath $entry.FullName
                Assert-ProfileAllowedArchivePath $entry.FullName $sources
                if ([int64]$entry.Length -gt 67108864) { throw "Archive entry exceeds the 64 MiB limit: $($entry.FullName)" }
                if ($entry.FullName -in @('manifest.json','profile/profile.json') -and [int64]$entry.Length -gt 4194304) { throw "Archive metadata exceeds the 4 MiB limit: $($entry.FullName)" }
                $totalLength += [int64]$entry.Length
                if ($totalLength -gt 536870912) { throw 'Archive exceeds the 512 MiB uncompressed-size limit.' }
                if ($entries.ContainsKey($entry.FullName)) { throw "Duplicate archive entry: $($entry.FullName)" }
                if (($entry.ExternalAttributes -band 0xA0000000) -ne 0) { throw "Archive contains a link entry: $($entry.FullName)" }
                $entries[$entry.FullName] = $entry
            }
            if (-not $entries.ContainsKey('manifest.json')) { throw 'Archive manifest is missing.' }
            $reader = New-Object IO.StreamReader($entries['manifest.json'].Open(),[Text.Encoding]::UTF8)
            try { $manifest = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
            if ($manifest.schemaVersion -ne 1) { throw 'Archive manifest version is unsupported.' }
            $listed = @{}
            foreach ($item in @($manifest.files)) {
                Assert-ProfileArchivePath ([string]$item.path)
                if ($listed.ContainsKey([string]$item.path) -or -not $entries.ContainsKey([string]$item.path)) { throw "Invalid or duplicate manifest file: $($item.path)" }
                $listed[[string]$item.path] = $item
            }
            foreach ($name in $entries.Keys) { if ($name -ne 'manifest.json' -and -not $listed.ContainsKey($name)) { throw "Unlisted archive file: $name" } }
            foreach ($name in $listed.Keys) {
                $entry = $entries[$name]
                if ([int64]$entry.Length -ne [int64]$listed[$name].length) { throw "Archive length mismatch: $name" }
                $sha = [Security.Cryptography.SHA256]::Create()
                try {
                    $input = $entry.Open()
                    $buffer = New-Object byte[] 65536
                    $actualLength = [int64]0
                    while (($read = $input.Read($buffer,0,$buffer.Length)) -gt 0) {
                        $actualLength += $read
                        if ($actualLength -gt [int64]$entry.Length) { throw "Archive entry expands beyond its declared length: $name" }
                        [void]$sha.TransformBlock($buffer,0,$read,$buffer,0)
                    }
                    [void]$sha.TransformFinalBlock([byte[]]@(),0,0)
                    $input.Dispose()
                    if ($actualLength -ne [int64]$entry.Length) { throw "Archive entry length mismatch: $name" }
                    $hash = [BitConverter]::ToString($sha.Hash).Replace('-','').ToLowerInvariant()
                } finally { $sha.Dispose() }
                if ($hash -ne [string]$listed[$name].sha256) { throw "Archive hash mismatch: $name" }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    return $manifest
}

function Expand-ProfileArchiveSafe([string]$Archive,[string]$Destination,$Manifest) {
    Assert-ProfileNoReparsePath $Destination
    if (-not (Test-Path -LiteralPath $Destination -PathType Container)) { New-Item -ItemType Directory -Path $Destination -Force | Out-Null }
    $stream = [IO.File]::OpenRead($Archive)
    try {
        $zip = New-Object IO.Compression.ZipArchive($stream,[IO.Compression.ZipArchiveMode]::Read,$false)
        try {
            foreach ($item in @($Manifest.files)) {
                $entry = $zip.GetEntry([string]$item.path)
                $relative = [string]$item.path -replace '/', [IO.Path]::DirectorySeparatorChar
                $target = [IO.Path]::GetFullPath((Join-Path $Destination $relative))
                if (-not (Test-ProfileWithin $target $Destination)) { throw 'Archive path escapes extraction directory.' }
                Assert-ProfileNoReparsePath $target
                $parent = Split-Path -Parent $target
                if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
                Assert-ProfileNoReparsePath $target
                $input = $entry.Open()
                try {
                    $output = [IO.File]::Open($target,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
                    try { $input.CopyTo($output) } finally { $output.Dispose() }
                } finally { $input.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
}

function Get-ProfileTextContent([string]$Path) {
    try {
        $bytes = [IO.File]::ReadAllBytes($Path)
        if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { return (New-Object Text.UTF8Encoding($false,$true)).GetString($bytes,3,$bytes.Length-3) }
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { return [Text.Encoding]::Unicode.GetString($bytes,2,$bytes.Length-2) }
        if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) { return [Text.Encoding]::BigEndianUnicode.GetString($bytes,2,$bytes.Length-2) }
        if ($bytes -contains [byte]0) {
            if ($bytes.Length % 2 -eq 0) {
                $decoded = [Text.Encoding]::Unicode.GetString($bytes)
                if ($decoded -notmatch '[\x00-\x08\x0B\x0C\x0E-\x1F]') { return $decoded }
            }
            return $null
        }
        return (New-Object Text.UTF8Encoding($false,$true)).GetString($bytes)
    } catch { return $null }
}

function New-ProfilePackage([object[]]$Files,$ProfileData,[string]$OutputPath,[string]$StageRoot) {
    $packageRoot = Join-Path $StageRoot 'package'
    if (Test-Path -LiteralPath $packageRoot) { throw 'Export staging directory already exists.' }
    New-Item -ItemType Directory -Path $packageRoot -Force | Out-Null
    $records = New-Object System.Collections.Generic.List[object]
    foreach ($file in $Files) {
        Assert-ProfileArchivePath ([string]$file.relative)
        $target = Join-Path $packageRoot ([string]$file.relative -replace '/', [IO.Path]::DirectorySeparatorChar)
        $parent = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $parent -PathType Container)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
        $text = Get-ProfileTextContent ([string]$file.source)
        if ($null -ne $text) {
            $text = ConvertTo-ProfilePortableText $text
            $secret = Get-ProfileSecretType $text
            if ($secret) { throw "PROFILE_SECRET|$($file.relative)|$secret" }
            [IO.File]::WriteAllText($target,$text,(New-Object Text.UTF8Encoding($false)))
        } else {
            Copy-Item -LiteralPath $file.source -Destination $target
        }
    }
    $profilePath = Join-Path $packageRoot 'profile/profile.json'
    New-Item -ItemType Directory -Path (Split-Path -Parent $profilePath) -Force | Out-Null
    $profileJson = $ProfileData | ConvertTo-Json -Depth 20
    $secret = Get-ProfileSecretType $profileJson
    if ($secret) { throw "PROFILE_SECRET|profile/profile.json|$secret" }
    [IO.File]::WriteAllText($profilePath,$profileJson,(New-Object Text.UTF8Encoding($false)))
    foreach ($file in Get-ChildItem -LiteralPath $packageRoot -File -Recurse) {
        $relative = $file.FullName.Substring($packageRoot.Length).TrimStart('\') -replace '\\','/'
        if ($relative -eq 'manifest.json') { continue }
        $records.Add([pscustomobject]@{ path=$relative; length=[int64]$file.Length; sha256=(Get-ProfileHash $file.FullName) })
    }
    $manifest = [pscustomobject]@{ schemaVersion=1; createdAtUtc=[DateTime]::UtcNow.ToString('o'); files=$records.ToArray() }
    [IO.File]::WriteAllText((Join-Path $packageRoot 'manifest.json'),($manifest | ConvertTo-Json -Depth 8),(New-Object Text.UTF8Encoding($false)))
    $out = Get-ProfileFullPath $OutputPath
    Assert-ProfileNoReparsePath $out
    $outParent = Split-Path -Parent $out
    if (-not (Test-Path -LiteralPath $outParent -PathType Container)) { New-Item -ItemType Directory -Path $outParent -Force | Out-Null }
    Assert-ProfileNoReparsePath $out
    if (Test-Path -LiteralPath $out) { throw 'Output archive already exists; refusing to overwrite it.' }
    $archiveStream = $null
    $created = $false
    $completed = $false
    try {
        $archiveStream = [IO.File]::Open($out,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        $created = $true
        $zip = New-Object IO.Compression.ZipArchive($archiveStream,[IO.Compression.ZipArchiveMode]::Create,$false)
        try {
            foreach ($file in Get-ChildItem -LiteralPath $packageRoot -File -Recurse) {
                Assert-ProfileNoReparsePath $file.FullName
                $relative = $file.FullName.Substring($packageRoot.Length).TrimStart('\') -replace '\\','/'
                $entry = $zip.CreateEntry($relative,[IO.Compression.CompressionLevel]::Optimal)
                $input = [IO.File]::OpenRead($file.FullName)
                try {
                    $output = $entry.Open()
                    try { $input.CopyTo($output) } finally { $output.Dispose() }
                } finally { $input.Dispose() }
            }
        } finally { $zip.Dispose() }
        $completed = $true
    } finally {
        if ($null -ne $archiveStream) { $archiveStream.Dispose() }
        if ($created -and -not $completed -and (Test-Path -LiteralPath $out -PathType Leaf)) {
            Assert-ProfileNoReparsePath $out
            Remove-Item -LiteralPath $out -Force
        }
    }
}
