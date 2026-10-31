$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$sandbox=Join-Path ([IO.Path]::GetTempPath()) ('SystemLegacy-'+[guid]::NewGuid().ToString('N'))
$original=@{}
foreach($key in @('USERPROFILE','CODEX_HOME','LOCALAPPDATA','PSModuleAnalysisCachePath')) { $original[$key]=[Environment]::GetEnvironmentVariable($key,'Process') }
try {
    New-Item -ItemType Directory -Path $sandbox | Out-Null
    $archive=Join-Path $sandbox 'legacy.zip'; $legacy=Join-Path $sandbox 'legacy'
    # Pinned historical release commit remains available after its obsolete tag is removed.
    & git -C $repo archive --format=zip --output=$archive df9187c0edee741a767c7b959835ad268141c7e3
    if($LASTEXITCODE -ne 0) { throw 'Verified legacy commit is unavailable; fetch repository history for this test.' }
    Expand-Archive -LiteralPath $archive -DestinationPath $legacy
    $env:USERPROFILE=Join-Path $sandbox 'profile'; $env:CODEX_HOME=Join-Path $sandbox 'codex'; $env:LOCALAPPDATA=Join-Path $sandbox 'local'
    New-Item -ItemType Directory -Path $env:USERPROFILE,$env:CODEX_HOME,$env:LOCALAPPDATA | Out-Null
    $env:PSModuleAnalysisCachePath=Join-Path $sandbox 'module-cache'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $legacy 'scripts/install.ps1') -Apply
    if($LASTEXITCODE -ne 0) { throw 'Legacy fixture installation failed.' }
    $rules=Join-Path $env:CODEX_HOME 'AGENTS.md'; $before=(Get-FileHash -LiteralPath $rules).Hash
    $manifest=Join-Path $env:LOCALAPPDATA 'CodexKit/install-manifest.json'; $manifestBefore=(Get-FileHash -LiteralPath $manifest).Hash
    $backups=Join-Path $env:LOCALAPPDATA 'CodexKit/backups'
    $oldBackups=@(Get-ChildItem -LiteralPath $backups -Directory | ForEach-Object Name)
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'scripts/install.ps1') -Apply
    if($LASTEXITCODE -ne 0) { throw 'Upgrade from legacy fixture failed.' }
    $newBackups=@(Get-ChildItem -LiteralPath $backups -Directory | Where-Object { $oldBackups -notcontains $_.Name })
    if($newBackups.Count -ne 1 -or (Get-FileHash -LiteralPath $rules).Hash -eq $before) { throw 'Upgrade did not replace managed rules with one backup.' }
    foreach($name in $oldBackups) { if(-not (Test-Path -LiteralPath (Join-Path $backups $name))) { throw 'Legacy backup was lost.' } }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $repo 'scripts/rollback.ps1') -BackupId $newBackups[0].Name -Apply
    if($LASTEXITCODE -ne 0 -or (Get-FileHash -LiteralPath $rules).Hash -ne $before -or (Get-FileHash -LiteralPath $manifest).Hash -ne $manifestBefore) { throw 'Rollback did not restore exact legacy rules and manifest.' }
    Write-Host 'Pinned legacy install -> current install -> exact rollback PASS; legacy state and backups preserved.'
} finally {
    foreach($key in $original.Keys) { [Environment]::SetEnvironmentVariable($key,$original[$key],'Process') }
    $full=[IO.Path]::GetFullPath($sandbox); $prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if(-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $full) -notmatch '^SystemLegacy-[0-9a-f]{32}$') { throw 'Unsafe test cleanup.' }
    if(Test-Path -LiteralPath $full) { Remove-Item -LiteralPath $full -Recurse -Force }
}
