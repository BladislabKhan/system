[CmdletBinding()]
param(
    [Parameter(Mandatory=$true)][string]$OutputPath,
    [string]$ReleaseTag,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Profile.Common.ps1')
$ctx = Get-ProfileContext
$repo = $ctx.RepoRoot
if ([string]::IsNullOrWhiteSpace($ReleaseTag)) { $ReleaseTag = 'profile-' + (Get-Date -Format 'yyyyMMdd') }
if ($ReleaseTag -cnotmatch '^profile-\d{8}(?:-v[1-9]\d*)?$') { throw 'ReleaseTag must use profile-YYYYMMDD or profile-YYYYMMDD-vN where N is positive.' }
$config = Read-ProfileCodexConfig $ctx.ConfigPath -PreferencesOnly -IncludeDisabled
$liveInventory = @(Get-ProfilePluginInventory -IncludeExcluded)
$inventory = ConvertTo-ProfilePluginManifest @($liveInventory | Where-Object { $_.installed -and $_.enabled })
$reconciliation = @(Get-ProfilePluginReconciliation $liveInventory @($config.plugins))
$files = New-Object System.Collections.Generic.List[object]
$kitSkillNames = @()
$kitSkills = Join-Path $repo '.agents\skills'
if (Test-Path -LiteralPath $kitSkills -PathType Container) {
    $kitSkillNames = @(Get-ChildItem -LiteralPath $kitSkills -Directory -Force | ForEach-Object Name)
}

$kitDirectories = @(
    @{ path='.agents\skills'; prefix='kit/.agents/skills/' },
    @{ path='.codex\agents'; prefix='kit/.codex/agents/' },
    @{ path='.codex\hooks'; prefix='kit/.codex/hooks/' },
    @{ path='agents'; prefix='kit/agents/' },
    @{ path='core'; prefix='kit/core/' },
    @{ path='docs'; prefix='kit/docs/' },
    @{ path='hooks'; prefix='kit/hooks/' },
    @{ path='scripts'; prefix='kit/scripts/' },
    @{ path='templates'; prefix='kit/templates/' },
    @{ path='tests'; prefix='kit/tests/' },
    @{ path='profile-overrides'; prefix='kit/profile-overrides/' },
    @{ path='marketplaces'; prefix='kit/marketplaces/' }
)
foreach ($directory in $kitDirectories) {
    $files.AddRange([object[]](Get-ProfileSafeFiles (Join-Path $repo $directory.path) $directory.prefix))
}
foreach ($name in @('AGENTS.md','CONTEXT.md','NOT_DONE.md','README.md')) {
    $path = Join-Path $repo $name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "MISSING Kit root file: $name" }
    Assert-ProfileNoReparsePath $path
    $files.Add([pscustomobject]@{ source=$path; relative='kit/'+$name })
}
$skillRecords = New-Object System.Collections.Generic.List[object]
foreach ($source in @(
    [pscustomobject]@{ root=$ctx.AgentsSkills; prefix='profile/skills/user-agents/' ; class='user-agents' },
    [pscustomobject]@{ root=$ctx.CodexSkills; prefix='profile/skills/codex-home/' ; class='codex-home' }
)) {
    if (-not (Test-Path -LiteralPath $source.root -PathType Container)) { continue }
    Assert-ProfileNoReparsePath $source.root
    foreach ($skillDir in Get-ChildItem -LiteralPath $source.root -Directory -Force) {
        Assert-ProfileNoReparsePath $skillDir.FullName
        if ($source.class -eq 'user-agents' -and $kitSkillNames -contains $skillDir.Name) { continue }
        $skillEntry = Join-Path $skillDir.FullName 'SKILL.md'
        if (-not (Test-Path -LiteralPath $skillEntry -PathType Leaf)) { continue }
        Assert-ProfileNoReparsePath $skillEntry
        $relPrefix = $source.prefix + $skillDir.Name + '/'
        $found = @(Get-ProfileSafeFiles $skillDir.FullName $relPrefix)
        foreach ($item in $found) { $files.Add($item) }
        $skillRecords.Add([pscustomobject]@{ root=$source.class; name=$skillDir.Name })
    }
}

$overrides = Join-Path $repo 'profile-overrides/skills'
foreach ($override in @(Get-ProfileSafeFiles $overrides 'profile/skills/')) {
    $parts = $override.relative -split '/',5
    if ($parts.Count -ne 5 -or $parts[2] -notin @('user-agents','codex-home')) { throw 'Invalid Skill override path.' }
    if (@($skillRecords | Where-Object { $_.root -ceq $parts[2] -and $_.name -ceq $parts[3] }).Count -eq 0) { continue }
    $matched = @($files | Where-Object { $_.relative -ceq $override.relative })
    if ($matched.Count -gt 1) { throw "Duplicate packaged Skill file: $($override.relative)" }
    if ($matched.Count -eq 1) { $matched[0].source = $override.source }
    else { $files.Add($override) }
}
$toolkits = @()
if (@($skillRecords | Where-Object { $_.name -ceq 'awesome-design-md' }).Count) {
    $toolkitRoot = Join-Path $ctx.CodexHome 'toolkits/awesome-design-md'
    $toolkitFiles = @(Get-ProfileSafeFiles $toolkitRoot 'profile/toolkits/awesome-design-md/')
    if ($toolkitFiles.Count -eq 0) { throw 'MISSING awesome-design-md toolkit required by the packaged Skill.' }
    $files.AddRange([object[]]$toolkitFiles)
    $toolkits = @([pscustomobject]@{ name='awesome-design-md' })
}
$prerequisites = @($skillRecords | Where-Object { $_.name -ceq 'pixel-twin-lab' } | ForEach-Object {
    [pscustomobject]@{ id='pixel-twin-lab-python'; skillRoot=$_.root; skillName=$_.name; modules=@('PIL') }
})

foreach ($agent in $script:ProfilePilotAgents) {
    $agentPath = Join-Path $repo ('.codex\agents\' + $agent + '.toml')
    if (-not (Test-Path -LiteralPath $agentPath -PathType Leaf)) { throw "MISSING pilot agent profile: $agent" }
    Assert-ProfileNoReparsePath $agentPath
}

$profileData = [pscustomobject]@{
    schemaVersion=1
    release=[pscustomobject]@{ owner='BladislabKhan'; repository='codex-kit'; tag=$ReleaseTag; asset='codex-kit-profile.zip' }
    skills=$skillRecords.ToArray()
    toolkits=$toolkits
    prerequisites=$prerequisites
    plugins=$inventory.plugins
    pluginInventory=$reconciliation
    marketplaces=$inventory.marketplaces
    preferences=$config.preferences
}

foreach ($file in $files) {
    $text = Get-ProfileTextContent ([string]$file.source)
    if ($null -eq $text) { continue }
    $text = ConvertTo-ProfilePortableText $text
    $secret = Get-ProfileSecretType $text
    if ($secret) { throw "High-confidence secret found: path=$($file.relative); type=$secret. Export stopped; secret value was not displayed." }
}

Write-Host "Export plan: $($files.Count) Kit and Skill files; $(@($inventory.plugins).Count) installed and enabled plugin IDs; $(@($inventory.marketplaces).Count) referenced marketplaces."
$pluginIds = @($inventory.plugins | ForEach-Object { $_.id+'@'+$_.marketplace+' ['+$_.restoreMethod+']' } | Sort-Object -Unique)
$marketplaceLabels = @()
foreach ($market in $inventory.marketplaces) {
    if ($market.type -eq 'git') { $uri=$null; [void][Uri]::TryCreate([string]$market.source,[UriKind]::Absolute,[ref]$uri); $marketplaceLabels += $market.name+' ('+$uri.Host+')' }
    else { $marketplaceLabels += $market.name+' ('+$market.type+')' }
}
Write-Host ("Enabled plugin IDs: " + ($pluginIds -join ', '))
Write-Host ("CLI/config differences (not inferred aliases): " + ((@($reconciliation | Where-Object { $_.reconciliation -ne 'matched' } | ForEach-Object { $_.id+' ['+$_.reconciliation+']' })) -join ', '))
Write-Host ("Marketplace sources: " + (($marketplaceLabels | Sort-Object -Unique) -join ', '))
Write-Host "Archive: $([IO.Path]::GetFullPath($OutputPath))"
if (-not $Apply) {
    Write-Host 'Preview only. Re-run with -Apply to create one ZIP archive.'
    return
}

$stageRoot = Join-Path $ctx.StateRoot ('export-staging\' + [guid]::NewGuid().ToString('N'))
Assert-ProfileNoReparsePath $stageRoot
try {
    if (-not (Test-Path -LiteralPath $stageRoot -PathType Container)) { New-Item -ItemType Directory -Path $stageRoot -Force | Out-Null }
    try {
        New-ProfilePackage $files.ToArray() $profileData $OutputPath $stageRoot
    }
    catch {
        $message = [string]$_.Exception.Message
        if ($message -match '^PROFILE_SECRET\|([^|]+)\|([^|]+)$') {
            Write-Error ("High-confidence secret found: path={0}; type={1}. Export stopped; secret value was not displayed." -f $Matches[1],$Matches[2])
        }
        throw
    }
    Write-Host 'Export complete. One ZIP archive created.'
}
finally {
    if (Test-Path -LiteralPath $stageRoot -PathType Container) {
        Assert-ProfileNoReparsePath $stageRoot
        Remove-Item -LiteralPath $stageRoot -Recurse -Force
    }
}
