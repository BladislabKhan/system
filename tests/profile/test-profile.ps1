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
    $body = '@echo off' + [Environment]::NewLine + '"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0mock-codex.ps1" %*'
    [IO.File]::WriteAllText($mock,$body)
    $mockScript = @'
$ErrorActionPreference='Stop'
if($args[0] -eq 'plugin' -and $args[1] -eq 'list'){
    if($env:MOCK_INVENTORY_INVALID -eq '1'){Write-Output '{}';exit 0}
    Get-Content -LiteralPath $env:MOCK_INVENTORY -Raw
    exit 0
}
if(-not (Test-Path -LiteralPath $env:MOCK_KIT_AGENT)){exit 23}
if(-not (Test-Path -LiteralPath $env:MOCK_USER_SKILL)){exit 24}
Add-Content -LiteralPath $env:MOCK_CODEX_LOG -Value ($args -join ' ')
if($env:MOCK_CODEX_AUTH -eq '1'){Write-Output 'Not logged in';exit 1}
if($env:MOCK_CODEX_MISSING -eq '1'){Write-Output 'repository not found';exit 1}
if($args[1] -eq 'add' -and $env:MOCK_CODEX_NO_INSTALL -ne '1'){
    $known=Get-Content -LiteralPath $env:MOCK_KNOWN_PLUGINS -Raw|ConvertFrom-Json
    $current=Get-Content -LiteralPath $env:MOCK_INVENTORY -Raw|ConvertFrom-Json
    $requested=$args[2]
    $match=@($known.installed|Where-Object{$_.pluginId -ceq $requested})
    if($match.Count -ne 1){exit 31}
    $current.installed=@($current.installed|Where-Object{$_.pluginId -cne $match[0].pluginId})+$match
    $current|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $env:MOCK_INVENTORY -Encoding UTF8
}
exit 0
'@
    [IO.File]::WriteAllText((Join-Path $EnvSet.bin 'mock-codex.ps1'),$mockScript)
    $records = @(
        [pscustomobject]@{name='sample';pluginId='sample@custom';marketplaceName='custom';marketplaceSource=[pscustomobject]@{sourceType='git';source='https://github.com/test-owner/plugins.git'};installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='built';pluginId='built@openai-bundled';marketplaceName='openai-bundled';marketplaceSource=$null;installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='figma';pluginId='figma@openai-curated-remote';marketplaceName='openai-curated-remote';marketplaceSource=$null;installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='pages';pluginId='pages@openai-curated-remote';marketplaceName='openai-curated-remote';marketplaceSource=$null;installed=$true;enabled=$true;installPolicy='INSTALLED_BY_DEFAULT'}
    )
    $env:MOCK_KNOWN_PLUGINS=Join-Path $EnvSet.root 'known-plugins.json'
    $env:MOCK_INVENTORY=Join-Path $EnvSet.root 'inventory.json'
    [IO.File]::WriteAllText($env:MOCK_KNOWN_PLUGINS,([pscustomobject]@{installed=$records}|ConvertTo-Json -Depth 8))
    [IO.File]::WriteAllText($env:MOCK_INVENTORY,([pscustomobject]@{installed=@($records|Where-Object{$_.installPolicy -eq 'INSTALLED_BY_DEFAULT' -or $_.marketplaceName -eq 'openai-bundled'})}|ConvertTo-Json -Depth 8))
    $ghBody = @'
@echo off
if "%MOCK_GH_AUTH%"=="1" (
  echo authentication required 1>&2
  exit /b 1
)
if "%~2"=="repos/BladislabKhan/system" (
  echo {"id":%MOCK_GH_REPO_ID%,"full_name":"BladislabKhan/system"}
  exit /b 0
)
echo {"tag_name":"%MOCK_GH_RELEASE_TAG%","assets":[{"name":"codex-kit-profile.zip","digest":"sha256:%MOCK_GH_SHA256%"}]}
'@
    [IO.File]::WriteAllText($gh,$ghBody)
    $env:MOCK_CODEX_LOG = $LogPath
    $env:MOCK_CODEX_AUTH = '0'
    $env:MOCK_CODEX_MISSING = '0'
    $env:MOCK_CODEX_NO_INSTALL = '0'
    $env:MOCK_INVENTORY_INVALID = '0'
    $env:MOCK_GH_REPO_ID = '1438133783'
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
    $fixtureRepo=Join-Path $sandbox 'kit-source'
    New-Item -ItemType Directory -Path $fixtureRepo -Force|Out-Null
    foreach($item in Get-ChildItem -LiteralPath $repo -Force|Where-Object{$_.Name -ne '.git'}){Copy-Item -LiteralPath $item.FullName -Destination $fixtureRepo -Recurse}
    $repo=$fixtureRepo
    $exportScript=Join-Path $repo 'scripts/export-profile.ps1'
    $restoreScript=Join-Path $repo 'scripts/restore-profile.ps1'
    . (Join-Path $repo 'scripts\lib\Profile.Common.ps1')
    Assert-ProfileTest ((ConvertTo-ProfilePortableText "line1`r`nline2`r`n") -ceq (ConvertTo-ProfilePortableText "line1`nline2`n")) 'portable text is identical across Git checkout newline modes'
    $allowedArchivePath=$false;$unexpectedArchivePathRejected=$false
    try{Assert-ProfileAllowedArchivePath 'kit/scripts/init-project.ps1';$allowedArchivePath=$true}catch{}
    try{Assert-ProfileAllowedArchivePath 'unexpected/payload.exe'}catch{$unexpectedArchivePathRejected=$true}
    Assert-ProfileTest ($allowedArchivePath -and $unexpectedArchivePathRejected) 'archive entry allowlist accepts Kit payloads and rejects unrelated paths'
    $script:originalPath = $env:PATH
    $script:archiveHash = ''
    $source = Set-ProfileTestEnv 'source'
    $sourceFiles = New-ProfileTestSource $source
    New-ProfileMockCodex $source (Join-Path $source.root 'codex-cli.log')
    Copy-Item -LiteralPath $env:MOCK_KNOWN_PLUGINS -Destination $env:MOCK_INVENTORY
    $sourceInventory=Get-Content -LiteralPath $env:MOCK_INVENTORY -Raw|ConvertFrom-Json
    $sourceInventory.installed+=@(
        [pscustomobject]@{name='disabled';marketplaceName='openai-bundled';installed=$true;enabled=$false},
        [pscustomobject]@{name='available-only';marketplaceName='openai-bundled';installed=$false;enabled=$true}
    )
    $sourceInventory|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $env:MOCK_INVENTORY -Encoding UTF8
    $probeRoot=Split-Path -Parent $sourceFiles.userSkill
    [IO.File]::WriteAllText((Join-Path $probeRoot 'helper.txt'),'original helper')
    $probeOverrides=Join-Path $repo 'integrations/profile-overrides/skills/user-agents/probe-skill'
    New-Item -ItemType Directory -Path $probeOverrides -Force|Out-Null
    [IO.File]::WriteAllText((Join-Path $probeOverrides 'helper.txt'),'portable helper')
    [IO.File]::WriteAllText((Join-Path $probeOverrides 'bootstrap.txt'),'portable prerequisite instructions')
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
    Assert-ProfileTest ((Read-ProfileZipText $archive 'profile/skills/user-agents/probe-skill/helper.txt') -eq 'portable helper' -and (Get-Content -LiteralPath (Join-Path $probeRoot 'helper.txt') -Raw) -eq 'original helper') 'overrides change only packaged files'
    Assert-ProfileTest ((Read-ProfileZipText $archive 'profile/skills/user-agents/probe-skill/bootstrap.txt') -eq 'portable prerequisite instructions') 'overrides can add a resource to an existing Skill'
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
    Assert-ProfileTest (@($profileJson.plugins).Count -eq 4 -and @($profileJson.plugins|Where-Object{$_.id -eq 'figma'}).Count -eq 1) 'live installed plugins absent from config are included'
    Assert-ProfileTest (@($profileJson.marketplaces).Count -eq 3 -and @($profileJson.marketplaces | Where-Object { $_.name -eq 'custom' -and $_.type -eq 'git' }).Count -eq 1 -and @($profileJson.marketplaces | Where-Object { $_.name -eq 'openai-curated-remote' -and $_.type -eq 'remote' }).Count -eq 1) 'Git, built-in and remote marketplace types are preserved'
    Assert-ProfileTest (@($profileJson.plugins|Where-Object{$_.id -eq 'pages' -and $_.restoreMethod -eq 'account'}).Count -eq 1) 'default plugins require account verification, not add'
    Assert-ProfileTest (@($profileJson.plugins|Where-Object{$_.id -in @('disabled','available-only')}).Count -eq 0) 'disabled and uninstalled entries are excluded'
    $cloudflare=ConvertTo-ProfilePluginManifest @([pscustomobject]@{name='cloudflare';marketplaceName='openai-cloudflare';installPolicy='AVAILABLE';marketplaceSource=[pscustomobject]@{sourceType='local';source='C:\not-portable'}})
    Assert-ProfileTest ($cloudflare.marketplaces[0].type -eq 'kit' -and $cloudflare.marketplaces[0].source -eq 'marketplaces/openai-cloudflare') 'Cloudflare local catalog maps to a trusted portable Kit catalog'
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
    $badInventory = [IO.File]::ReadAllText($env:MOCK_INVENTORY).Replace('https://github.com/test-owner/plugins.git','https://example.org/test-owner/plugins.git')
    [IO.File]::WriteAllText($env:MOCK_INVENTORY,$badInventory)
    $badUrlArchive = Join-Path $sandbox 'bad-url.zip'
    Invoke-ProfileExpectedFailure { & $exportScript -OutputPath $badUrlArchive -Apply } 'MISSING portable marketplace source' ''
    Assert-ProfileTest (-not (Test-Path $badUrlArchive)) 'unsafe marketplace URL creates no archive'
    Copy-Item -LiteralPath $env:MOCK_KNOWN_PLUGINS -Destination $env:MOCK_INVENTORY
    $env:MOCK_INVENTORY_INVALID='1'
    Invoke-ProfileExpectedFailure { & $exportScript -OutputPath (Join-Path $sandbox 'invalid-inventory.zip') -Apply } 'no installed list' ''
    $env:MOCK_INVENTORY_INVALID='0'
    $awesomeRoot=Join-Path $source.user '.agents/skills/awesome-design-md'
    $pixelRoot=Join-Path $source.user '.agents/skills/pixel-twin-lab'
    New-Item -ItemType Directory -Path $awesomeRoot,$pixelRoot -Force|Out-Null
    [IO.File]::WriteAllText((Join-Path $awesomeRoot 'SKILL.md'),'toolkit fixture')
    [IO.File]::WriteAllText((Join-Path $pixelRoot 'SKILL.md'),'pixel fixture')
    [IO.File]::WriteAllText((Join-Path $pixelRoot 'requirements.txt'),'Pillow>=10,<12')
    Invoke-ProfileExpectedFailure { & $exportScript -OutputPath (Join-Path $sandbox 'missing-toolkit.zip') -Apply } 'MISSING awesome-design-md toolkit' ''
    $toolkitRoot=Join-Path $source.codex 'toolkits/awesome-design-md'
    New-Item -ItemType Directory -Path $toolkitRoot -Force|Out-Null
    [IO.File]::WriteAllText((Join-Path $toolkitRoot 'LICENSE'),'MIT fixture')
    [IO.File]::WriteAllText((Join-Path $toolkitRoot 'index.js'),'fixture toolkit')
    $extendedArchive=Join-Path $sandbox 'extended-profile.zip'
    & $exportScript -OutputPath $extendedArchive -ReleaseTag 'profile-20261030-v1' -Apply
    $extendedHash=Get-ProfileHash $extendedArchive
    $extendedJson=Read-ProfileZipText $extendedArchive 'profile/profile.json'|ConvertFrom-Json
    Assert-ProfileTest ($extendedJson.toolkits[0].name -eq 'awesome-design-md' -and $extendedJson.prerequisites[0].modules[0] -eq 'PIL') 'toolkit and fixed Pixel prerequisite are declared'
    Assert-ProfileTest ((Read-ProfileZipText $extendedArchive 'profile/toolkits/awesome-design-md/LICENSE') -eq 'MIT fixture') 'toolkit license is packaged'

    $targetDigestConflict = Set-ProfileTestEnv 'release-digest-conflict'
    New-ProfileMockCodex $targetDigestConflict (Join-Path $targetDigestConflict.root 'codex-cli.log')
    $env:MOCK_GH_SHA256 = '0000000000000000000000000000000000000000000000000000000000000000'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'does not match the trusted GitHub release asset' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetDigestConflict.user '.agents\skills\clean-code\SKILL.md')) -and -not (Test-Path $env:MOCK_CODEX_LOG)) 'release digest mismatch stops before Kit and profile writes'
    $env:MOCK_GH_REPO_ID = '1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'Repository identity mismatch' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetDigestConflict.user '.agents\skills\clean-code\SKILL.md')) -and -not (Test-Path $env:MOCK_CODEX_LOG)) 'wrong repository identity stops before writes'
    $env:MOCK_GH_REPO_ID = '1438133783'
    $env:MOCK_GH_SHA256 = $script:archiveHash
    $targetGitHubAuth = Set-ProfileTestEnv 'github-auth-required'
    New-ProfileMockCodex $targetGitHubAuth (Join-Path $targetGitHubAuth.root 'codex-cli.log')
    $env:MOCK_GH_AUTH = '1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'AUTH REQUIRED' ''
    Assert-ProfileTest (-not (Test-Path (Join-Path $targetGitHubAuth.user '.agents\skills\clean-code\SKILL.md')) -and -not (Test-Path $env:MOCK_CODEX_LOG)) 'private release auth is required before restore writes'
    $env:MOCK_GH_REPO_ID = '1438133783'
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
    $preview=@(& $restoreScript -ArchivePath $archive 6>&1)|ForEach-Object{[string]$_}
    Assert-ProfileTest (($preview -join "`n") -match 'built@openai-bundled: REUSE installed and enabled' -and ($preview -join "`n") -match 'sample@custom: INSTALL only') 'restore preview reports actual reuse and install plan before writes'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.user '.agents\skills\probe-skill\SKILL.md'))) 'restore preview does not write profile skills'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.codex 'config.toml'))) 'restore preview does not write config'
    Assert-ProfileTest (-not (Test-Path $env:MOCK_CODEX_LOG)) 'restore preview does not run mutating Codex commands'
    Assert-ProfileTest (-not (Test-Path (Join-Path $target.local 'CodexKit'))) 'restore preview leaves no state or staging directories'
    & $restoreScript -ArchivePath $archive -Apply
    $stateFile = Get-ChildItem (Join-Path $target.local 'CodexKit\profile-restores') -Filter state.json -File -Recurse | Select-Object -First 1
    $state = Get-Content -LiteralPath $stateFile.FullName -Raw | ConvertFrom-Json
    Assert-ProfileTest ($state.status -eq 'complete' -and $state.kitBackupId) 'restore records external rollback state'
    Assert-ProfileTest (Test-Path $env:MOCK_CODEX_LOG) 'Codex CLI runs after skill and agent staging'
    $calls = Get-Content -LiteralPath $env:MOCK_CODEX_LOG
    Assert-ProfileTest ($calls[0] -like 'plugin marketplace add*' -and $calls[1] -like 'plugin add sample@custom*' -and @($calls|Where-Object{$_ -like '*built@openai-bundled*'}).Count -eq 0) 'marketplace and plugin additions run in order without reinstalling builtins'
    & $restoreScript -ArchivePath $archive -Apply
    Assert-ProfileTest ((Get-Content -LiteralPath $env:MOCK_CODEX_LOG).Count -eq $calls.Count) 'completed restore is idempotent'
    Remove-Item -LiteralPath $env:MOCK_USER_SKILL
    & $restoreScript -ArchivePath $archive -Apply
    Assert-ProfileTest (Test-Path -LiteralPath $env:MOCK_USER_SKILL) 'completed restore repairs a missing profile Skill file'
    $originalCodexHome=$env:CODEX_HOME
    $env:CODEX_HOME=Join-Path $target.root 'different-codex'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'restore target roots changed' ''
    Assert-ProfileTest (-not (Test-Path -LiteralPath $env:CODEX_HOME)) 'different target roots are rejected before writes'
    $env:CODEX_HOME=$originalCodexHome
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

    $targetFalseSuccess=Set-ProfileTestEnv 'plugin-false-success'
    New-ProfileMockCodex $targetFalseSuccess (Join-Path $targetFalseSuccess.root 'codex-cli.log')
    $env:MOCK_CODEX_NO_INSTALL='1'
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'NOT VERIFIED' ''
    $falseStateFile=Get-ChildItem (Join-Path $targetFalseSuccess.local 'CodexKit/profile-restores') -Filter state.json -File -Recurse|Select-Object -First 1
    $falseState=Get-Content -LiteralPath $falseStateFile.FullName -Raw|ConvertFrom-Json
    Assert-ProfileTest ($falseState.status -eq 'verification-failed') 'exit zero without installed plugins is not complete'
    $env:MOCK_CODEX_NO_INSTALL='0'
    & $restoreScript -ArchivePath $archive -Apply
    Assert-ProfileTest ((Get-Content -LiteralPath $falseStateFile.FullName -Raw|ConvertFrom-Json).status -eq 'complete') 'unverified plugin commands are retried and checked'

    $targetAccount=Set-ProfileTestEnv 'account-required'
    New-ProfileMockCodex $targetAccount (Join-Path $targetAccount.root 'codex-cli.log')
    [IO.File]::WriteAllText($env:MOCK_INVENTORY,'{"installed":[]}')
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $archive -Apply } 'ACCOUNT REQUIRED' ''
    Assert-ProfileTest (-not (Test-Path -LiteralPath $env:MOCK_CODEX_LOG)) 'missing default account plugins do not trigger plugin add'

    $targetExtended=Set-ProfileTestEnv 'toolkit-prerequisite'
    New-ProfileMockCodex $targetExtended (Join-Path $targetExtended.root 'codex-cli.log')
    $env:MOCK_GH_RELEASE_TAG='profile-20261030-v1';$env:MOCK_GH_SHA256=$extendedHash
    Invoke-ProfileExpectedFailure { & $restoreScript -ArchivePath $extendedArchive -Apply } 'PREREQUISITE REQUIRED' ''
    $extendedStateFile=Get-ChildItem (Join-Path $targetExtended.local 'CodexKit/profile-restores') -Filter state.json -File -Recurse|Select-Object -First 1
    $extendedState=Get-Content -LiteralPath $extendedStateFile.FullName -Raw|ConvertFrom-Json
    $restoredToolkit=Join-Path $targetExtended.codex 'toolkits/awesome-design-md/LICENSE'
    Assert-ProfileTest ((Test-Path -LiteralPath $restoredToolkit) -and $extendedState.status -eq 'prerequisite-required' -and -not (Test-Path -LiteralPath $env:MOCK_CODEX_LOG)) 'toolkit restores but missing Pixel dependencies prevent false completion and plugin install'
    & $restoreScript -RollbackId $extendedState.rollbackId -Apply
    Assert-ProfileTest (-not (Test-Path -LiteralPath $restoredToolkit)) 'rollback removes only unchanged restored toolkit files'
    $env:MOCK_GH_RELEASE_TAG='profile-20261029';$env:MOCK_GH_SHA256=$script:archiveHash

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

    $manifestEnv=Set-ProfileTestEnv 'manifest-composition'
    New-ProfileTestSource $manifestEnv
    New-ProfileMockCodex $manifestEnv (Join-Path $manifestEnv.root 'codex-cli.log')
    $componentPath=Join-Path $repo 'kit.manifest.json'
    $components=Get-Content -LiteralPath $componentPath -Raw | ConvertFrom-Json
    $originalSkills=[IO.Path]::GetFullPath((Join-Path $repo '.agents/skills'))
    $movedSkills=[IO.Path]::GetFullPath((Join-Path $repo '.agents/kit-skills'))
    if (-not (Test-ProfileWithin $originalSkills $sandbox) -or -not (Test-ProfileWithin $movedSkills $sandbox)) { throw 'Unsafe fixture move.' }
    Assert-ProfileNoReparsePath $originalSkills; Assert-ProfileNoReparsePath $movedSkills
    Move-Item -LiteralPath $originalSkills -Destination $movedSkills
    $components.sources[0].path='.agents/kit-skills'
    [IO.File]::WriteAllText($componentPath,($components|ConvertTo-Json -Depth 8))
    Copy-Item -LiteralPath (Join-Path $movedSkills 'clean-code') -Destination (Join-Path $manifestEnv.user '.agents/skills/clean-code') -Recurse
    $manifestArchive=Join-Path $sandbox 'manifest-composition.zip'
    & $exportScript -OutputPath $manifestArchive -ReleaseTag profile-20261029 -Apply
    $manifestFiles=Assert-ProfileArchiveManifest $manifestArchive
    Assert-ProfileTest (@($manifestFiles.files|Where-Object{$_.path -eq 'kit/.agents/kit-skills/clean-code/SKILL.md'}).Count -eq 1) 'export follows manifest source relocation'
    Assert-ProfileTest (@($manifestFiles.files|Where-Object{$_.path -like 'profile/skills/user-agents/clean-code/*'}).Count -eq 0) 'relocated Kit skills are not duplicated from installed profile'
    . (Join-Path $repo 'scripts/lib/Kit.Common.ps1')
    $composed=@(Get-KitSources (Get-KitContext))
    Assert-ProfileTest (@($composed|Where-Object{$_.sourceRel -eq '.agents/kit-skills/clean-code/SKILL.md'}).Count -eq 1) 'installer follows the same relocated component manifest'
    Write-Host "Profile tests complete: $passed assertions passed."
}
finally {
    $fullSandbox = [IO.Path]::GetFullPath($sandbox)
    $tempRoot = [IO.Path]::GetFullPath($env:TEMP).TrimEnd('\') + '\'
    if ($fullSandbox.StartsWith($tempRoot,[StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $fullSandbox -PathType Container)) {
        Remove-Item -LiteralPath $fullSandbox -Recurse -Force
    }
}
