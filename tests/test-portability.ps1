$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $repo 'scripts\Kit.Common.ps1')
$ctx = Get-KitContext
$entries = @(Get-KitSources $ctx)
$block = @($entries | Where-Object kind -eq 'block')[0].content
if ($block -notmatch 'Never launch visible' -or $block -notmatch 'Chisle' -or $block -notmatch 'Codex Kit routing') { throw 'Personal instructions or routing missing from managed block.' }
$rules = [IO.File]::ReadAllText((Join-Path $repo 'templates\project\AGENTS.md'))
foreach ($rule in @('staged diff','unrelated changes','dist/','visual mockup','read-only')) {
    if ($rules -notmatch [regex]::Escape($rule)) { throw "Missing restored project rule: $rule" }
}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('codex-kit-portability-' + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path (Join-Path $temp 'scripts') -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $repo 'profile-overrides\skills\user-agents\pixel-twin-lab\bootstrap.ps1') -Destination $temp
    [IO.File]::WriteAllText((Join-Path $temp 'scripts\requirements.txt'), 'Pillow>=10,<12')
    & (Join-Path $temp 'bootstrap.ps1')
    if (Test-Path -LiteralPath (Join-Path $temp '.venv')) { throw 'Bootstrap preview wrote an environment.' }
    $rejected = $false
    try { & (Join-Path $temp 'bootstrap.ps1') -Apply -PythonPath (Join-Path $temp 'missing-python.exe') } catch { $rejected = $_.Exception.Message -match 'PythonPath must' }
    if (-not $rejected -or (Test-Path -LiteralPath (Join-Path $temp '.venv'))) { throw 'Invalid Python path was not rejected before writes.' }
    'Personal rules, restored boundaries, bootstrap preview and fail-before-write PASS'
} finally {
    $absolute = [IO.Path]::GetFullPath($temp)
    $allowed = [IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\') + '\'
    if (-not $absolute.StartsWith($allowed,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $absolute) -notmatch '^codex-kit-portability-[0-9a-f]{32}$') { throw 'Unsafe test cleanup target.' }
    if (Test-Path -LiteralPath $absolute) { Remove-Item -LiteralPath $absolute -Recurse -Force }
}
