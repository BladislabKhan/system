$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('SystemUpdate-' + [guid]::NewGuid().ToString('N'))
$original = @{}
foreach ($key in @('USERPROFILE','CODEX_HOME','LOCALAPPDATA','GIT_CONFIG_GLOBAL','GIT_CONFIG_NOSYSTEM','GIT_TERMINAL_PROMPT')) { $original[$key]=[Environment]::GetEnvironmentVariable($key,'Process') }
function Invoke-FixtureGit([string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    $null = & git.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "Fixture Git command failed: $($Arguments[0])" }
}
try {
    $source=Join-Path $sandbox 'source'; $remote=Join-Path $sandbox 'remote.git'; $checkout=Join-Path $sandbox 'checkout'
    New-Item -ItemType Directory -Path $source -Force | Out-Null
    foreach ($item in Get-ChildItem -LiteralPath $repo -Force | Where-Object { $_.Name -ne '.git' }) { Copy-Item -LiteralPath $item.FullName -Destination $source -Recurse }
    $env:USERPROFILE=Join-Path $sandbox 'profile'; $env:CODEX_HOME=Join-Path $sandbox 'codex'; $env:LOCALAPPDATA=Join-Path $sandbox 'local'
    $env:GIT_CONFIG_GLOBAL=Join-Path $sandbox 'gitconfig'; $env:GIT_CONFIG_NOSYSTEM='1'; $env:GIT_TERMINAL_PROMPT='0'
    [IO.File]::WriteAllText($env:GIT_CONFIG_GLOBAL, "[user]`nname = System Test`nemail = test@example.invalid`n[init]`ndefaultBranch = main`n")
    Invoke-FixtureGit @('init',$source)
    Invoke-FixtureGit @('-C',$source,'add','.')
    Invoke-FixtureGit @('-C',$source,'commit','-m','fixture baseline')
    Invoke-FixtureGit @('clone','--bare',$source,$remote)
    Invoke-FixtureGit @('clone',$remote,$checkout)
    Invoke-FixtureGit @('-C',$checkout,'remote','set-url','origin','https://github.com/BladislabKhan/system.git')
    $remoteUri=([Uri]$remote).AbsoluteUri
    Invoke-FixtureGit @('config','--global',('url.'+$remoteUri+'.insteadOf'),'https://github.com/BladislabKhan/system.git')
    & (Join-Path $checkout 'scripts/install.ps1') -Apply -Confirm:$false
    $state=Join-Path $env:LOCALAPPDATA 'CodexKit/install-manifest.json'
    if (-not (Test-Path -LiteralPath $state)) { throw 'Initial fixture install failed.' }
    $probe='.codex/hooks/session-start.ps1'
    Add-Content -LiteralPath (Join-Path $source $probe) -Value "`n# fixture update"
    Invoke-FixtureGit @('-C',$source,'add',$probe)
    Invoke-FixtureGit @('-C',$source,'commit','-m','fixture update')
    Invoke-FixtureGit @('-C',$source,'push',$remote,'main')
    # Git get-url expands insteadOf; expose canonical config lookup while retaining real pull.
    function global:git {
        if ($args -contains 'get-url') { 'https://github.com/BladislabKhan/system.git'; $global:LASTEXITCODE=0; return }
        $ErrorActionPreference = 'Continue'
        & git.exe @args
    }
    & (Join-Path $checkout 'scripts/update.ps1') -Apply -Confirm:$false
    $installed=Join-Path $env:CODEX_HOME 'hooks/session-start.ps1'
    if ((Get-FileHash -LiteralPath $installed).Hash -ne (Get-FileHash -LiteralPath (Join-Path $source $probe)).Hash) { throw 'Update did not install fast-forwarded content.' }
    $backupId=(Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'CodexKit/backups') -Directory | Sort-Object Name -Descending | Select-Object -First 1).Name
    if (-not $backupId) { throw 'Update backup was not recorded.' }
    & (Join-Path $checkout 'scripts/rollback.ps1') -BackupId $backupId -Apply -Confirm:$false
    if ([IO.File]::ReadAllText($installed).Contains('# fixture update')) { throw 'Rollback did not restore previous hook.' }
    Write-Host 'Isolated real Git fast-forward install/update/rollback PASS; network remotes were not used.'
} finally {
    Remove-Item Function:\git -ErrorAction SilentlyContinue
    foreach ($key in $original.Keys) { [Environment]::SetEnvironmentVariable($key,$original[$key],'Process') }
    $full=[IO.Path]::GetFullPath($sandbox); $prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if (-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $full) -notmatch '^SystemUpdate-[0-9a-f]{32}$') { throw 'Unsafe test cleanup.' }
    if (Test-Path -LiteralPath $full) { Remove-Item -LiteralPath $full -Recurse -Force }
}
