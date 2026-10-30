$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSVersion.Major -ne 5) { throw 'Run this suite with Windows PowerShell 5.1.' }
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('SystemChecks-' + [guid]::NewGuid().ToString('N'))
$original = @{}
foreach ($key in @('USERPROFILE','CODEX_HOME','LOCALAPPDATA','TEMP','TMP','PSModuleAnalysisCachePath')) { $original[$key] = [Environment]::GetEnvironmentVariable($key,'Process') }
try {
    foreach ($key in $original.Keys) {
        $path = Join-Path $sandbox $key
        if ($key -eq 'PSModuleAnalysisCachePath') { [Environment]::SetEnvironmentVariable($key,$path,'Process'); continue }
        New-Item -ItemType Directory -Path $path -Force | Out-Null
        [Environment]::SetEnvironmentVariable($key,$path,'Process')
    }
    foreach ($test in @('test-structure.ps1','profile/test-profile.ps1','profile/test-environment.ps1','test-init-project.ps1','test-hooks.ps1','test-portability.ps1','test-update.ps1','test-legacy-install.ps1')) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot $test)
        if ($LASTEXITCODE -ne 0) { throw "Test failed: $test" }
    }
    & node (Join-Path $PSScriptRoot 'test-playwright-loader.mjs')
    if ($LASTEXITCODE -ne 0) { throw 'Node loader test failed.' }
    Write-Host 'All isolated Windows PowerShell 5.1 and Node checks PASS.'
} finally {
    foreach ($key in $original.Keys) { [Environment]::SetEnvironmentVariable($key,$original[$key],'Process') }
    $prefix = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    $full = [IO.Path]::GetFullPath($sandbox)
    if (-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $full) -notmatch '^SystemChecks-[0-9a-f]{32}$') { throw 'Unsafe test cleanup.' }
    if (Test-Path -LiteralPath $full) { Remove-Item -LiteralPath $full -Recurse -Force }
}
