$ErrorActionPreference = 'Stop'
$repoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$tempBase = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$testRoot = Join-Path $tempBase ('codex-kit-hooks-' + [guid]::NewGuid().ToString('N'))
$utf8 = New-Object Text.UTF8Encoding($false)
$script:assertions = 0
function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
    $script:assertions++
}
function Invoke-Hook([string]$Command, [string]$InputJson, [bool]$WithBom=$false) {
    if ($Command -notmatch '^powershell.exe (.+)$') { throw 'Unexpected hook executable.' }
    $start = New-Object Diagnostics.ProcessStartInfo
    $start.FileName = 'powershell.exe'
    $start.Arguments = $Matches[1]
    $start.WorkingDirectory = $testRoot
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $utf8
    $start.StandardErrorEncoding = $utf8
    # Process.StandardInput otherwise adds the parent console encoding's preamble.
    $originalInputEncoding = [Console]::InputEncoding
    try {
        [Console]::InputEncoding = $utf8
        $process = [Diagnostics.Process]::Start($start)
    } finally { [Console]::InputEncoding = $originalInputEncoding }
    try {
        $bytes = $utf8.GetBytes($InputJson)
        if ($WithBom) { $bytes = [byte[]]@(239,187,191) + $bytes }
        $process.StandardInput.BaseStream.Write($bytes,0,$bytes.Length)
        $process.StandardInput.BaseStream.Close()
        $output = $process.StandardOutput.ReadToEnd()
        $errorText = $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        Assert-True ($process.ExitCode -eq 0 -and [string]::IsNullOrEmpty($errorText)) "Synthetic hook process failed: exit=$($process.ExitCode), stderr=$errorText"
        return $output.Trim()
    }
    finally { $process.Dispose() }
}
try {
    $fixtureHooks = Join-Path $testRoot '.codex\hooks'
    New-Item -ItemType Directory -Path $fixtureHooks -Force | Out-Null
    foreach ($name in @('session-start.ps1','stop-check.ps1')) { Copy-Item -LiteralPath (Join-Path $repoRoot ('.codex\hooks\' + $name)) -Destination (Join-Path $fixtureHooks $name) }
    $registration = Get-Content -LiteralPath (Join-Path $repoRoot 'examples\hooks\hooks.json') -Raw | ConvertFrom-Json
    Assert-True (@($registration.hooks.PSObject.Properties).Count -eq 2) 'Unexpected hook event registration.'
    $commands = @{}
    foreach ($eventName in @('SessionStart','Stop')) {
        $groups = @($registration.hooks.$eventName)
        Assert-True ($groups.Count -eq 1 -and @($groups[0].hooks).Count -eq 1) 'Duplicate hook registration.'
        $hook = $groups[0].hooks[0]
        Assert-True ($hook.type -eq 'command') 'Unexpected hook type.'
        $commands[$eventName] = $hook.command
    }
    Assert-True ($commands.SessionStart -ne $commands.Stop) 'Events use duplicate commands.'
    $project = Join-Path $testRoot ('project-'+[char]0x041F)
    $nested = Join-Path $project 'src\nested'
    New-Item -ItemType Directory -Path $nested -Force | Out-Null
    foreach ($name in @('AGENTS.md','PROJECT.md')) { [IO.File]::WriteAllText((Join-Path $project $name), '# Fixture facts', $utf8) }
    $inputJson = @{ cwd = $nested } | ConvertTo-Json -Compress
    $startResult = (Invoke-Hook $commands.SessionStart $inputJson) | ConvertFrom-Json
    Assert-True ($startResult.hookSpecificOutput.hookEventName -eq 'SessionStart') "Wrong synthetic hook event output: fixture=$nested, parsed=$($startResult | ConvertTo-Json -Compress)"
    Assert-True ($startResult.hookSpecificOutput.additionalContext.Contains($project)) 'Hook did not discover project root from nested cwd.'
    Assert-True ($startResult.hookSpecificOutput.additionalContext -match 'Missing: ARCHITECTURE.md, DECISIONS.md, TASKS.md') 'Hook did not report missing context.'
    $stopResult = (Invoke-Hook $commands.Stop $inputJson) | ConvertFrom-Json
    Assert-True ($stopResult.systemMessage -match 'Context was not updated automatically') 'Stop hook claimed automatic update.'
    $bomStart = (Invoke-Hook $commands.SessionStart $inputJson $true) | ConvertFrom-Json
    $bomStop = (Invoke-Hook $commands.Stop $inputJson $true) | ConvertFrom-Json
    Assert-True ($bomStart.hookSpecificOutput.hookEventName -eq 'SessionStart' -and $bomStart.hookSpecificOutput.additionalContext.Contains($project)) 'UTF-8 BOM start event lost Unicode project path.'
    Assert-True ($bomStop.systemMessage.Contains($project)) 'UTF-8 BOM stop event lost Unicode project path.'
    Assert-True (@(Get-ChildItem -LiteralPath $project -File).Count -eq 2) 'Hooks wrote missing project files.'
    foreach ($name in @('ARCHITECTURE.md','DECISIONS.md','TASKS.md')) { [IO.File]::WriteAllText((Join-Path $project $name), '# Old fixture facts; presence is not freshness', $utf8) }
    Assert-True ([string]::IsNullOrEmpty((Invoke-Hook $commands.Stop $inputJson))) 'Complete-file Stop should remain silent.'
    $completeStart = (Invoke-Hook $commands.SessionStart $inputJson) | ConvertFrom-Json
    Assert-True ($completeStart.hookSpecificOutput.additionalContext -notmatch 'Missing:') 'Complete-file start reports missing documents.'
    foreach ($command in $commands.Values) {
        Assert-True ([string]::IsNullOrEmpty((Invoke-Hook $command '{invalid'))) 'Malformed event did not fail safely.'
        Assert-True ([string]::IsNullOrEmpty((Invoke-Hook $command (@{cwd = $testRoot} | ConvertTo-Json -Compress)))) 'Non-project event emitted context.'
    }
    "hooks PASS: $script:assertions assertions; registration template and real PowerShell subprocesses with synthetic events."
    'NOT TESTED: registration/trust and event dispatch by a real Codex desktop session; document freshness.'
}
finally {
    $resolved = [IO.Path]::GetFullPath($testRoot)
    $prefix = $tempBase.TrimEnd('\') + '\'
    if (-not $resolved.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or $resolved -notmatch '\\codex-kit-hooks-[0-9a-f]{32}$') { throw 'Unsafe fixture cleanup path.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
