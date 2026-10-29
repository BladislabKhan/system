[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
$exportScript = Join-Path $repo 'scripts\export-profile.ps1'
$restoreScript = Join-Path $repo 'scripts\restore-profile.ps1'
$sandbox = Join-Path $env:TEMP ('CodexKitProfileTest-' + [guid]::NewGuid().ToString('N'))
$passed = 0

function Assert-ProfileTest([bool]$Condition,[string]$Message) {
    if (-not $Condition) { throw "FAIL: $Message" }
    $script:passed++
    Write-Host "PASS: $Message"
}
function Set-ProfileTestEnv([string]$Name) {
    $root = Join-Path $sandbox $Name
    $user = Join-Path $root 'user'
    $codex = Join-Path $root 'codex'
    $local = Join-Path $root 'local'
    $bin = Join-Path $root 'bin'
    New-Item -ItemType Directory -Path $user,$codex,$local,$bin -Force | Out-Null
    $env:USERPROFILE = $user
    $env:CODEX_HOME = $codex
    $env:LOCALAPPDATA = $local
    $env:PATH = $bin + ';' + $script:originalPath
    [pscustomobject]@{ root=$root; user=$user; codex=$codex; local=$local; bin=$bin }
}
function New-ProfileTestSource($EnvSet) {
    $userSkill = Join-Path $EnvSet.user '.agents\skills\probe-skill'
    $codexSkill = Join-Path $EnvSet.codex 'skills\codex-probe'
    New-Item -ItemType Directory -Path $userSkill,$codexSkill -Force | Out-Null
    $userSkillFile = Join-Path $userSkill 'SKILL.md'
    $codexSkillFile = Join-Path $codexSkill 'SKILL.md'
    $urlMarker='profile-test-'+'sealed-value-2026'
    [IO.File]::WriteAllText($userSkillFile,"Profile path C:\Users\demo-user\Documents\work`napiKey: 'your-api-key'`nhttps://example.org/?sealed_token=$urlMarker&view=compact")
    [IO.File]::WriteAllText($codexSkillFile,'Codex profile skill')
    $config = @(
        '[plugins."sample@custom"]',
        'enabled = true',
        '[plugins."disabled@unused"]',
        'enabled = false',
        '[plugins."built@openai-bundled"]',
        'enabled = true',
        '[marketplaces.custom]',
        'source_type = "git"',
        'source = "https://github.com/test-owner/plugins.git"',
        '[marketplaces.unused]',
        'source_type = "git"',
        'source = "http://unsafe.invalid/repo.git"',
        '[features]',
        'memories = true',
        '[tui]',
        'locale_override = "ru-RU"',
        '[unrelated]',
        'sentinel = "CONFIG_MUST_NOT_BE_ARCHIVED"',
        '[mcp_servers.private]',
        'access_token = "' + 'NON_INCLUDED_' + 'MCP_CREDENTIAL' + '"'
    ) -join [Environment]::NewLine
    [IO.File]::WriteAllText((Join-Path $EnvSet.codex 'config.toml'),$config)
    [pscustomobject]@{ userSkill=$userSkillFile; codexSkill=$codexSkillFile; config=(Join-Path $EnvSet.codex 'config.toml'); urlMarker=$urlMarker }
}
function New-ProfileMockCodex($EnvSet,[string]$LogPath) {
    $mock = Join-Path $EnvSet.bin 'codex.cmd'
    $gh = Join-Path $EnvSet.bin 'gh.cmd'
    $body = @'
@echo off
if not exist "%MOCK_KIT_AGENT%" exit /b 23
if not exist "%MOCK_USER_SKILL%" exit /b 24
echo %*>>"%MOCK_CODEX_LOG%"
if "%MOCK_CODEX_AUTH%"=="1" (
  echo Not logged in
  exit /b 1
)
if "%MOCK_CODEX_MISSING%"=="1" (
  echo repository not found
  exit /b 1
)
exit /b 0
'@
    [IO.File]::WriteAllText($mock,$body)
    $ghBody = @'
@echo off
if "%MOCK_GH_AUTH%"=="1" (
  echo authentication required 1>&2
  exit /b 1
)
echo {"tag_name":"%MOCK_GH_RELEASE_TAG%","assets":[{"name":"codex-kit-profile.zip","digest":"sha256:%MOCK_GH_SHA256%"}]}
'@
    [IO.File]::WriteAllText($gh,$ghBody)
    $env:MOCK_CODEX_LOG = $LogPath
    $env:MOCK_CODEX_AUTH = '0'
    $env:MOCK_CODEX_MISSING = '0'
    $env:MOCK_GH_AUTH = '0'
    $env:MOCK_GH_SHA256 = $script:archiveHash
    $env:MOCK_GH_RELEASE_TAG = 'profile-20261029'
    $env:MOCK_KIT_AGENT = Join-Path $EnvSet.codex 'agents\project-analyst.toml'
    $env:MOCK_USER_SKILL = Join-Path $EnvSet.user '.agents\skills\probe-skill\SKILL.md'
}
function Read-ProfileZipText([string]$Archive,[string]$EntryName) {
    $zip = [IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        $entry = $zip.GetEntry($EntryName)
        if ($null -eq $entry) { throw "Missing ZIP entry: $EntryName" }
        $reader = New-Object IO.StreamReader($entry.Open(),[Text.Encoding]::UTF8)
        try { return $reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $zip.Dispose() }
}
function New-MinimalReleaseTagArchive([string]$Path,[string]$Tag) {
    $payload = [pscustomobject]@{
        schemaVersion=1
        release=[pscustomobject]@{ owner='BladislabKhan'; repository='codex-kit'; tag=$Tag; asset='codex-kit-profile.zip' }
        skills=@(); plugins=@(); marketplaces=@(); preferences=@()
    }
    $payloadBytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($payload | ConvertTo-Json -Depth 8))
    $sha = [Security.Cryptography.SHA256]::Create()
    try { $payloadHash = [BitConverter]::ToString($sha.ComputeHash($payloadBytes)).Replace('-','').ToLowerInvariant() } finally { $sha.Dispose() }
    $manifest = [pscustomobject]@{ schemaVersion=1; files=@([pscustomobject]@{path='profile/profile.json';length=[int64]$payloadBytes.Length;sha256=$payloadHash}) }
    $manifestBytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($manifest | ConvertTo-Json -Depth 8))
    $stream = [IO.File]::Open($Path,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    try {
        $zip = New-Object IO.Compression.ZipArchive($stream,[IO.Compression.ZipArchiveMode]::Create,$false)
        try {
            foreach ($item in @(
                [pscustomobject]@{name='profile/profile.json';bytes=$payloadBytes},
                [pscustomobject]@{name='manifest.json';bytes=$manifestBytes}
            )) {
                $entry = $zip.CreateEntry($item.name,[IO.Compression.CompressionLevel]::Optimal)
                $out = $entry.Open()
                try { $out.Write($item.bytes,0,$item.bytes.Length) } finally { $out.Dispose() }
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
}
function Invoke-ProfileExpectedFailure([scriptblock]$Action,[string]$Needle,[string]$Forbidden) {
    $failed = $false
    try { & $Action } catch {
        $message = [string]$_.Exception.Message
        $failed = $message -like "*$Needle*"
        if (-not $failed) { Write-Host ('OBSERVED ERROR: ' + $message) }
        if ($Forbidden -and $message.Contains($Forbidden)) { throw 'Failure output exposed a secret value.' }
    }
    Assert-ProfileTest $failed "expected refusal: $Needle"
}

try {
    New-Item -ItemType Directory -Path $sandbox -Force | Out-Null
    . (Join-Path $repo 'scripts\Profile.Common.ps1')
    $allowedArchivePath=$false;$unexpectedArchivePathRejected=$false
    try{Assert-ProfileAllowedArchivePath 'kit/scripts/init-project.ps1';$allowedArchivePath=$true}catch{}
    try{Assert-ProfileAllowedArchivePath 'unexpected/payload.exe'}catch{$unexpectedArchivePathRejected=$true}
    Assert-ProfileTest ($allowedArchivePath -and $unexpectedArchivePathRejected) 'archive entry allowlist accepts Kit payloads and rejects unrelated paths'
    $script:originalPath = $env:PATH
    $source = Set-ProfileTestEnv 'source'
    $sourceFiles = New-ProfileTestSource $source
    $beforeUserHash = (Get-FileHash $sourceFiles.userSkill -Algorithm SHA256).Hash
    $archive = Join-Path $sandbox 'codex-profile.zip'
    & $exportScript -OutputPath $archive
    Assert-ProfileTest (-not (Test-Path $archive)) 'export preview writes no ZIP'
    & $exportScript -OutputPath $archive -ReleaseTag 'profile-20261029' -Apply
    Assert-ProfileTest (Test-Path $archive -PathType Leaf) 'export apply creates one ZIP'
    Assert-ProfileTest ((Get-FileHash $sourceFiles.userSkill -Algorithm SHA256).Hash -eq $beforeUserHash) 'source skill remains unchanged'
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $names = @($zip.Entries | ForEach-Object FullName)
        Assert-ProfileTest (@($names | Where-Object { $_ -match '(^|/)(\.git|\.venv|node_modules|memories|history|auth|tokens|cookies)(/|$)' }).Count -eq 0) 'archive excludes forbidden trees'
        Assert-ProfileTest (@($names | Where-Object { $_ -match '(^|/)config\.toml$' }).Count -eq 0) 'raw config.toml is absent'
        Assert-ProfileTest ($null -ne $zip.GetEntry('profile/skills/user-agents/probe-skill/SKILL.md')) 'user skill is included'
    } finally { $zip.Dispose() }
    $normalized = Read-ProfileZipText $archive 'profile/skills/user-agents/probe-skill/SKILL.md'
    Assert-ProfileTest ($normalized.Contains('$env:USERPROFILE\Documents\work')) 'absolute profile path is normalized'
    Assert-ProfileTest ($normalized.Contains('sealed_token=[REDACTED]') -and -not $normalized.Contains($sourceFiles.urlMarker)) 'sensitive URL token values are removed from packaged Skills'
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $containsRawConfig = $false
        $credentialMarker = 'NON_INCLUDED_' + 'MCP_CREDENTIAL'
        foreach ($entry in $zip.Entries) {
            if ($entry.FullName -eq 'manifest.json') { continue }
            $reader = New-Object IO.StreamReader($entry.Open(),[Text.Encoding]::UTF8)
            try { if ($reader.ReadToEnd().Contains($credentialMarker)) { $containsRawConfig = $true } } finally { $reader.Dispose() }
        }
        Assert-ProfileTest (-not $containsRawConfig) 'raw Codex config and unrelated credentials are omitted'
    } finally { $zip.Dispose() }
    $profileJson = Read-ProfileZipText $archive 'profile/profile.json' | ConvertFrom-Json
    $script:archiveHash = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    Assert-ProfileTest ($profileJson.release.tag -ceq 'profile-20261029') 'legacy profile-YYYYMMDD release tag is exported'
    foreach ($badTag in @('profile-20261029-v0','profile-20261029-v','profile-20261029-v02','profile-20261029-v2-extra','PROFILE-20261029-v2')) {
        $badTagArchive = Join-Path $sandbox ('bad-tag-' + [guid]::NewGuid().ToString('N') + '.zip')
        Invoke-ProfileExpectedFailure { & $exportScript -OutputPath $badTagArchive -ReleaseTag $badTag -Apply } 'ReleaseTag must use' ''
        Assert-ProfileTest (-not (Test-Path $badTagArchive)) "malformed export tag rejected: $badTag"
    }
    $malformedRestoreArchive = Join-Path $sandbox 'malformed-restore-tag.zip'
    New-MinimalReleaseTagArchive $malformedRestoreArchive 'profile-20261029-v0'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $malformedRestoreArchive } 'provenance metadata is invalid' ''
    $versionedArchive = Join-Path $sandbox 'codex-kit-profile-v2.zip'
    & $exportScript -OutputPath $versionedArchive -ReleaseTag 'profile-20261029-v2' -Apply
    $versionedJson = Read-ProfileZipText $versionedArchive 'profile/profile.json' | ConvertFrom-Json
    Assert-ProfileTest ($versionedJson.release.tag -ceq 'profile-20261029-v2') 'v2 profile release tag is exported'
    $versionedHash = (Get-FileHash $versionedArchive -Algorithm SHA256).Hash.ToLowerInvariant()
    Assert-ProfileTest (@($profileJson.plugins).Count -eq 2) 'only enabled plugin IDs are included'
    Assert-ProfileTest (@($profileJson.marketplaces).Count -eq 2 -and @($profileJson.marketplaces | Where-Object { $_.name -eq 'custom' -and $_.type -eq 'git' }).Count -eq 1 -and @($profileJson.marketplaces | Where-Object { $_.name -eq 'openai-bundled' -and $_.type -eq 'builtin' }).Count -eq 1) 'only referenced marketplaces are included with built-ins marked'
    Assert-ProfileTest (@($profileJson.preferences | Where-Object { $_.section -eq 'features' -and $_.key -eq 'memories' }).Count -eq 1) 'allowlisted memory preference is included'
    $badSkill = Join-Path $source.user '.agents\skills\secret-probe'
    New-Item -ItemType Directory -Path $badSkill -Force | Out-Null
    $fakeSecret = 'ghp_' + ('X' * 24)
    [IO.File]::WriteAllText((Join-Path $badSkill 'SKILL.md'),'token=' + $fakeSecret)
    $secretArchive = Join-Path $sandbox 'secret.zip'
    Invoke-ProfileExpectedFailure { & $exportScript -OutputPath $secretArchive -Apply } 'github-token' $fakeSecret
    Assert-ProfileTest (-not (Test-Path $secretArchive)) 'secret detection creates no archive'
    $badSkillFull = [IO.Path]::GetFullPath($badSkill)
    $sourceSkillsRoot = [IO.Path]::GetFullPath((Join-Path $source.user '.agents\skills')).TrimEnd('\') + '\'
    if (-not $badSkillFull.StartsWith($sourceSkillsRoot,[StringComparison]::OrdinalIgnoreCase)) { throw 'Test cleanup escaped source fixture.' }
    Remove-Item -LiteralPath $badSkillFull -Recurse -Force
    $badConfig = [IO.File]::ReadAllText($sourceFiles.config).Replace('https://github.com/test-owner/plugins.git','https://example.org/test-owner/plugins.git')
    [IO.File]::WriteAllText($sourceFiles.config,$badConfig)
    $badUrlArchive = Join-Path $sandbox 'bad-url.zip'
    Invoke-ProfileExpectedFailure { & $exportScript -OutputPath $badUrlArchive -Apply } 'unsafe marketplace source' ''
    Assert-ProfileTest (-not (Test-Path $badUrlArchive)) 'unsafe marketplace URL creates no archive'

    $targetDigestConflict = Set-ProfileTestEnv 'release-digest-conflict'
    New-ProfileMockCodex $targetDigestConflict (Join-Path $targetDigestConflict.root 'codex-cli.log')
    $env:MOCK_GH_SHA256 = '0000000000000000000000000000000000000000000000000000000000000000'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'does not match the trusted GitHub release asset' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetDigestConflict.user '.agents\skills\clean-code\SKILL.md')) -and -not (Test-Path $env:MOCK_CODEX_LOG)) 'release digest mismatch stops before Kit and profile writes'
    $env:MOCK_GH_SHA256 = $script:archiveHash
    $targetGitHubAuth = Set-ProfileTestEnv 'github-auth-required'
    New-ProfileMockCodex $targetGitHubAuth (Join-Path $targetGitHubAuth.root 'codex-cli.log')
    $env:MOCK_GH_AUTH = '1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'AUTH REQUIRED' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetGitHubAuth.user '.agents\skills\clean-code\SKILL.md')) -and -not (Test-Path $env:MOCK_CODEX_LOG)) 'private release auth is required before restore writes'
    $env:MOCK_GH_AUTH = '0'

    $targetVersioned = Set-ProfileTestEnv 'versioned-restore'
    New-ProfileMockCodex $targetVersioned (Join-Path $targetVersioned.root 'codex-cli.log')
    $env:MOCK_GH_SHA256 = $versionedHash
    $env:MOCK_GH_RELEASE_TAG = 'profile-20261029-v2'
    & $restoreScript -ArchivePath $versionedArchive
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetVersioned.user '.agents\skills\probe-skill\SKILL.md'))) 'v2 restore preview remains read-only'
    & $restoreScript -ArchivePath $versionedArchive -Apply
    $versionedStateFile = Get-ChildItem (Join-Path $targetVersioned.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $versionedState = Get-Content -LiteralPath $versionedStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($versionedState.status -eq 'complete' -and (Test-Path (Join-Path $targetVersioned.user '.agents\skills\probe-skill\SKILL.md'))) 'v2 release restores through trusted tag and digest checks'
    & $restoreScript -RollbackId $versionedState.rollbackId -Apply
    $env:MOCK_GH_RELEASE_TAG = 'profile-20261029'
    $env:MOCK_GH_SHA256 = $script:archiveHash

    $target = Set-ProfileTestEnv 'restore-ok'
    New-ProfileMockCodex $target (Join-Path $target.root 'codex-cli.log')
    & $restoreScript -ArchivePath $archive
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.user '.agents\skills\probe-skill\SKILL.md'))) 'restore preview does not write profile skills'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.codex 'config.toml'))) 'restore preview does not write config'
    Assert-ProfileTest (-not (Test-Path $env:MOCK_CODEX_LOG)) 'restore preview does not run Codex CLI'
    & $restoreScript -ArchivePath $archive -Apply
    $stateFile = Get-ChildItem (Join-Path $target.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $state = Get-Content -LiteralPath $stateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($state.status -eq 'complete' -and $state.kitBackupId) 'restore records external rollback state'
    Assert-ProfileTest (Test-Path $env:MOCK_CODEX_LOG) 'Codex CLI runs after skill and agent staging'
    $calls = Get-Content -LiteralPath $env:MOCK_CODEX_LOG
    Assert-ProfileTest ($calls[0] -like 'plugin marketplace add*' -and $calls[1] -like 'plugin add sample@custom*' -and $calls[2] -like 'plugin add built@openai-bundled*') 'marketplace and plugin additions run in order'
    & $restoreScript -ArchivePath $archive -Apply
    Assert-ProfileTest ((Get-Content -LiteralPath $env:MOCK_CODEX_LOG).Count -eq $calls.Count) 'completed restore is idempotent'
    & $restoreScript -RollbackId $state.rollbackId
    Assert-ProfileTest (Test-Path $env:MOCK_USER_SKILL) 'rollback preview keeps managed profile files'
    & $restoreScript -RollbackId $state.rollbackId -Apply
    Assert-ProfileTest (-not (Test-Path $env:MOCK_USER_SKILL)) 'rollback removes unchanged profile files'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.user '.agents\skills\clean-code\SKILL.md'))) 'rollback restores Kit installation'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.codex 'config.toml'))) 'rollback removes config created by restore'
    $state = Get-Content -LiteralPath $stateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($state.status -eq 'rollback-complete') 'rollback state is marked complete'

    $targetExact = Set-ProfileTestEnv 'rollback-byte-exact'
    New-ProfileMockCodex $targetExact (Join-Path $targetExact.root 'codex-cli.log')
    $exactConfig = Join-Path $targetExact.codex 'config.toml'
    $lf = [string][char]10
    $exactBytes = [byte[]](@(0xEF,0xBB,0xBF) + [Text.Encoding]::UTF8.GetBytes(('[unrelated]'+$lf+'keep = true'+$lf+$lf)))
    [IO.File]::WriteAllBytes($exactConfig,$exactBytes)
    $exactHash = Get-ProfileHash $exactConfig
    & $restoreScript -ArchivePath $archive -Apply
    $exactStateFile = Get-ChildItem (Join-Path $targetExact.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $exactState = Get-Content -LiteralPath $exactStateFile.FullName -Raw | ConvertFrom-Json
    & $restoreScript -RollbackId $exactState.rollbackId -Apply
    Assert-ProfileTest ((Get-ProfileHash $exactConfig) -eq $exactHash) 'unchanged config rollback restores original BOM, newlines, and trailing blank lines byte-for-byte'

    $targetExisting = Set-ProfileTestEnv 'restore-existing-config'
    New-ProfileMockCodex $targetExisting (Join-Path $targetExisting.root 'codex-cli.log')
    $existingConfig = Join-Path $targetExisting.codex 'config.toml'
    $originalConfig = "[unrelated]`nkeep = true"
    [IO.File]::WriteAllText($existingConfig,$originalConfig)
    $originalConfigHash = (Get-FileHash $existingConfig -Algorithm SHA256).Hash
    & $restoreScript -ArchivePath $archive -Apply
    $existingStateFile = Get-ChildItem (Join-Path $targetExisting.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $existingState = Get-Content -LiteralPath $existingStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ((Get-FileHash $existingState.configBackupPath -Algorithm SHA256).Hash -eq $originalConfigHash) 'existing config preimage is saved outside profile before update'
    [IO.File]::AppendAllText($existingConfig,"`n[plugins.`"manual@custom`"]`nenabled = true`n")
    & $restoreScript -RollbackId $existingState.rollbackId -Apply
    $rolledConfig = [IO.File]::ReadAllText($existingConfig)
    Assert-ProfileTest ($rolledConfig.Contains('keep = true') -and $rolledConfig.Contains('manual@custom') -and -not $rolledConfig.Contains('memories = true') -and -not $rolledConfig.Contains('locale_override')) 'rollback removes only Kit preferences and preserves other config edits'

    $targetMissing = Set-ProfileTestEnv 'missing-marketplace'
    New-ProfileMockCodex $targetMissing (Join-Path $targetMissing.root 'codex-cli.log')
    $env:MOCK_CODEX_MISSING = '1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'SOURCE MISSING' ''
    $missingStateFile = Get-ChildItem (Join-Path $targetMissing.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $missingState = Get-Content -LiteralPath $missingStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($missingState.status -eq 'SOURCE MISSING' -and @($missingState.marketplacesDone).Count -eq 0) 'missing marketplace source is reported and resumable'
    $env:MOCK_CODEX_MISSING = '0'
    & $restoreScript -ArchivePath $archive -Apply
    $missingResumed = Get-Content -LiteralPath $missingStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($missingResumed.status -eq 'complete') 'restore resumes after marketplace source becomes available'

    $targetConflict = Set-ProfileTestEnv 'restore-conflict'
    New-ProfileMockCodex $targetConflict (Join-Path $targetConflict.root 'codex-cli.log')
    $conflictPath = Join-Path $targetConflict.user '.agents\skills\probe-skill\SKILL.md'
    New-Item -ItemType Directory -Path (Split-Path -Parent $conflictPath) -Force | Out-Null
    [IO.File]::WriteAllText($conflictPath,'user-owned version')
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'stopped before changes' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetConflict.user '.agents\skills\clean-code\SKILL.md'))) 'restore conflict leaves Kit uninstalled'
    Assert-ProfileTest (-not (Test-Path $env:MOCK_CODEX_LOG)) 'restore conflict skips Codex CLI'

    $targetChanged = Set-ProfileTestEnv 'rollback-conflict'
    New-ProfileMockCodex $targetChanged (Join-Path $targetChanged.root 'codex-cli.log')
    & $restoreScript -ArchivePath $archive -Apply
    $changedStateFile = Get-ChildItem (Join-Path $targetChanged.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $changedState = Get-Content -LiteralPath $changedStateFile.FullName -Raw | ConvertFrom-Json
    Add-Content -LiteralPath $env:MOCK_USER_SKILL -Value 'user edit'
    Invoke-ProfileExpectedFailure { & $restoreScript -RollbackId $changedState.rollbackId -Apply } 'managed files changed' ''
    Assert-ProfileTest (Test-Path (Join-Path $targetChanged.user '.agents\skills\clean-code\SKILL.md')) 'changed-file rollback leaves Kit installation intact'
    Assert-ProfileTest ((Get-Content -LiteralPath $env:MOCK_USER_SKILL -Raw).Contains('user edit')) 'changed user file is retained'

    $targetAuth = Set-ProfileTestEnv 'auth-resume'
    New-ProfileMockCodex $targetAuth (Join-Path $targetAuth.root 'codex-cli.log')
    $env:MOCK_CODEX_AUTH = '1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'AUTH REQUIRED' ''
    $authStateFile = Get-ChildItem (Join-Path $targetAuth.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $authState = Get-Content -LiteralPath $authStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($authState.status -eq 'AUTH REQUIRED' -and $authState.kitBackupId) 'auth failure preserves safe progress outside profile'
    $env:MOCK_CODEX_AUTH = '0'
    & $restoreScript -ArchivePath $archive -Apply
    $resumed = Get-Content -LiteralPath $authStateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($resumed.status -eq 'complete' -and $resumed.kitBackupId -eq $authState.kitBackupId) 'restore resumes after authentication without a second Kit backup'

    $targetLink = Set-ProfileTestEnv 'reparse-guard'
    New-ProfileMockCodex $targetLink (Join-Path $targetLink.root 'codex-cli.log')
    $outside = Join-Path $targetLink.root 'outside'
    New-Item -ItemType Directory -Path $outside -Force | Out-Null
    $linkPath = Join-Path $targetLink.user '.agents\skills\probe-skill'
    New-Item -ItemType Directory -Path (Split-Path -Parent $linkPath) -Force | Out-Null
    $linkTested = $false
    try {
        New-Item -ItemType Junction -Path $linkPath -Target $outside | Out-Null
        $linkTested = $true
        Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'reparse-point' ''
        Assert-ProfileTest (-not (Test-Path (Join-Path $targetLink.user '.agents\skills\clean-code\SKILL.md'))) 'reparse guard runs before Kit writes'
    } catch {
        if ($linkTested) { throw }
        Write-Host 'NOT TESTED: junction creation unavailable in this environment.'
    }

    Write-Host "Profile tests complete: $passed assertions passed."
}
finally {
    $fullSandbox = [IO.Path]::GetFullPath($sandbox)
    $tempRoot = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if ($fullSandbox.StartsWith($tempRoot,[StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $fullSandbox -PathType Container)) {
        Remove-Item -LiteralPath $fullSandbox -Recurse -Force
    }
}
