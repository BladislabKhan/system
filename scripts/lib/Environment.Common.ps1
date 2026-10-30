# Read-only probes; saving the advisory cache is a separate explicit operation.
. (Join-Path $PSScriptRoot 'Profile.Common.ps1')
$componentRoot = (Get-ProfileContext).RepoRoot
Assert-ProfileNoReparsePath (Join-Path $componentRoot 'kit.manifest.json')
$components = Read-KitComponentManifest $componentRoot
$agentComponent = @($components.sources | Where-Object { $_.PSObject.Properties['install'] -and $_.install -ceq 'agents' })[0]
$skillComponent = @($components.sources | Where-Object { $_.PSObject.Properties['install'] -and $_.install -ceq 'skills' })[0]
$script:ProfilePilotAgents = @(Get-ChildItem -LiteralPath (Join-Path $componentRoot $agentComponent.path) -Filter '*.toml' -File | ForEach-Object BaseName)
$script:EnvironmentComponents = @('plugins','core','pixel-twin-lab','awesome-design-md')
$script:EnvironmentCoreSkills = @(Get-ChildItem -LiteralPath (Join-Path $componentRoot $skillComponent.path) -Directory | ForEach-Object Name)

function Get-EnvironmentIdentity($Context) {
    $machine = [Environment]::MachineName
    $os = [Environment]::OSVersion.VersionString
    if ($env:OS -eq 'Windows_NT') {
        try {
            $machine = [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid -ErrorAction Stop).MachineGuid
            $os += '|' + [string](Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name InstallDate -ErrorAction Stop).InstallDate
        } catch { throw 'Cannot bind readiness to this Windows installation; no cache is trusted.' }
    }
    Get-ProfileTextHash ($machine+'|'+$os+'|'+$Context.Profile.ToLowerInvariant()+'|'+$Context.CodexHome.ToLowerInvariant())
}

function Get-EnvironmentFingerprint($Context,[string]$Component) {
    $paths = switch ($Component) {
        'plugins' { @($Context.ConfigPath,(Join-Path $Context.CodexHome 'plugins')) }
        'core' { @($script:EnvironmentCoreSkills | ForEach-Object { Join-Path $Context.AgentsSkills ($_+'/SKILL.md') }); @($script:ProfilePilotAgents | ForEach-Object { Join-Path $Context.CodexHome ('agents/'+$_+'.toml') }) }
        'pixel-twin-lab' { @((Join-Path $Context.AgentsSkills 'pixel-twin-lab/SKILL.md'),(Join-Path $Context.AgentsSkills 'pixel-twin-lab/.venv/Scripts/python.exe'),(Join-Path $Context.CodexSkills 'pixel-twin-lab/SKILL.md'),(Join-Path $Context.CodexSkills 'pixel-twin-lab/.venv/Scripts/python.exe')) }
        'awesome-design-md' { @((Join-Path $Context.AgentsSkills 'awesome-design-md/SKILL.md'),(Join-Path $Context.CodexSkills 'awesome-design-md/SKILL.md'),(Join-Path $Context.CodexHome 'toolkits/awesome-design-md')) }
    }
    # shortcut: cheap entry metadata misses nested dependency changes; invalidate the affected component after changes/errors.
    $parts = foreach ($path in $paths) {
        Assert-ProfileNoReparsePath $path
        if (Test-Path -LiteralPath $path) { $item=Get-Item -LiteralPath $path; $path+'|'+$item.LastWriteTimeUtc.Ticks+'|'+$(if ($item.PSIsContainer) {'directory'} else {$item.Length}) }
        else { $path+'|missing' }
    }
    Get-ProfileTextHash ($parts -join "`n")
}

function Get-EnvironmentComponent($Context,[string]$Component) {
    $details = @(); $status = 'AVAILABLE'; $action = 'Use existing components; no installation needed.'
    switch ($Component) {
        'plugins' {
            try {
                $inventory = @(Get-ProfilePluginInventory -IncludeExcluded)
                $configured = if (Test-Path -LiteralPath $Context.ConfigPath -PathType Leaf) { @( (Read-ProfileCodexConfig $Context.ConfigPath -PreferencesOnly -IncludeDisabled).plugins ) } else { @() }
                $details = @(Get-ProfilePluginReconciliation $inventory $configured)
                if (@($details | Where-Object { $_.reconciliation -in @('config-only','enabled-mismatch') -and $_.configuredEnabled }).Count) { $status='PARTIAL'; $action='Review CLI/config differences; do not infer aliases or install from stale config.' }
                if (-not @($inventory | Where-Object { $_.installed -and $_.enabled }).Count) { $status='NOT INSTALLED'; $action='No installed and enabled plugins were observed. Restore only if requested.' }
            } catch { $status='NOT TESTED'; $action='Codex inventory unavailable or invalid. Check CLI/login; no installation performed.' }
        }
        'core' {
            $details = @($script:EnvironmentCoreSkills | ForEach-Object { [pscustomobject]@{ id=$_; present=(Test-Path -LiteralPath (Join-Path $Context.AgentsSkills ($_+'/SKILL.md')) -PathType Leaf); dependency='Instruction Skill; task-specific tools must be checked when used.' } })
            $details += @($script:ProfilePilotAgents | ForEach-Object { [pscustomobject]@{ id=$_; present=(Test-Path -LiteralPath (Join-Path $Context.CodexHome ('agents/'+$_+'.toml')) -PathType Leaf); dependency='Codex agent runtime; session activation NOT TESTED.' } })
            if (@($details | Where-Object { -not $_.present }).Count) { $status='NOT INSTALLED'; $action='Missing core files. Restore Kit only on an explicit environment request.' }
        }
        'pixel-twin-lab' {
            $details = foreach ($root in @($Context.AgentsSkills,$Context.CodexSkills)) {
                $skill = Join-Path $root 'pixel-twin-lab'
                if (-not (Test-Path -LiteralPath (Join-Path $skill 'SKILL.md') -PathType Leaf)) { continue }
                $python = Join-Path $skill '.venv/Scripts/python.exe'; Assert-ProfileNoReparsePath $python
                $ready=$false
                if (Test-Path -LiteralPath $python -PathType Leaf) {
                    try { $result=@(& $python -I -B -c 'import sys, PIL; assert sys.version_info >= (3,10); assert 10 <= int(PIL.__version__.split(chr(46))[0]) < 12' 2>&1); $ready=$LASTEXITCODE -eq 0 } catch { $ready=$false }
                }
                [pscustomobject]@{ id='pixel-twin-lab'; location=$(if ($root -eq $Context.AgentsSkills) {'user-agents'} else {'codex-home'}); ready=$ready; dependency='Python >=3.10, Pillow >=10,<12; recreate venv, never copy it.' }
            }
            $details=@($details)
            if (-not $details.Count) { $status='NOT INSTALLED'; $action='Optional Skill absent. Do not install for unrelated tasks.' }
            elseif (@($details | Where-Object { -not $_.ready }).Count) { $status='BLOCKED'; $action='Provide Python >=3.10, then explicitly authorize Skill bootstrap -Apply for Pillow. Optional browser capture needs separate Node/Playwright checks.' }
        }
        'awesome-design-md' {
            $skillPresent=(Test-Path -LiteralPath (Join-Path $Context.AgentsSkills 'awesome-design-md/SKILL.md') -PathType Leaf) -or (Test-Path -LiteralPath (Join-Path $Context.CodexSkills 'awesome-design-md/SKILL.md') -PathType Leaf)
            $toolkit=Join-Path $Context.CodexHome 'toolkits/awesome-design-md'; Assert-ProfileNoReparsePath $toolkit
            $ready=(Test-Path -LiteralPath (Join-Path $toolkit 'README.md') -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $toolkit 'LICENSE') -PathType Leaf)
            $details=@([pscustomobject]@{ id='awesome-design-md'; skillPresent=$skillPresent; toolkitPresent=$ready; dependency='Matching reviewed toolkit with README and license; no runtime install.' })
            if (-not $skillPresent) { $status='NOT INSTALLED'; $action='Optional Skill absent. Do not install for unrelated tasks.' }
            elseif (-not $ready) { $status='BLOCKED'; $action='Restore reviewed toolkit with the Skill on explicit request.' }
        }
    }
    [pscustomobject]@{ component=$Component; status=$status; checkedAtUtc=[DateTime]::UtcNow.ToString('o'); fingerprint=(Get-EnvironmentFingerprint $Context $Component); action=$action; details=@($details); session='NOT TESTED'; authorization='NOT TESTED' }
}

function Assert-EnvironmentCachePath($Context,[string]$Path) {
    Assert-ProfileNoReparsePath $Path
    if (Test-ProfileWithin $Path $Context.RepoRoot -AllowSame) { throw 'Readiness cache must remain outside the Kit repository.' }
    $ancestor=Split-Path -Parent $Path
    while ($ancestor) {
        if (Test-Path -LiteralPath (Join-Path $ancestor '.git')) { throw 'Readiness cache must remain outside project repositories.' }
        $parent=Split-Path -Parent $ancestor
        if ($parent -eq $ancestor) { break }; $ancestor=$parent
    }
}
