$ErrorActionPreference = 'Stop'
$utf8 = New-Object System.Text.UTF8Encoding($false)
[Console]::OutputEncoding = $utf8
$OutputEncoding = $utf8

function Get-ProjectRoot([string]$StartPath) {
    $current = Get-Item -LiteralPath $StartPath -ErrorAction SilentlyContinue
    if ($null -eq $current) { return $null }
    if (-not $current.PSIsContainer) { $current = $current.Directory }

    while ($null -ne $current) {
        $agents = Join-Path $current.FullName 'AGENTS.md'
        $project = Join-Path $current.FullName 'PROJECT.md'
        $architecture = Join-Path $current.FullName 'ARCHITECTURE.md'
        if ((Test-Path -LiteralPath $agents) -and ((Test-Path -LiteralPath $project) -or (Test-Path -LiteralPath $architecture))) {
            return $current.FullName
        }
        $parent = $current.Parent
        if ($null -eq $parent -or $parent.FullName -eq $current.FullName) { break }
        $current = $parent
    }
    return $null
}

try {
    $reader = New-Object IO.StreamReader([Console]::OpenStandardInput(),$utf8,$true)
    try { $raw = $reader.ReadToEnd() } finally { $reader.Dispose() }
    $event = $raw | ConvertFrom-Json
    $cwd = [string]$event.cwd
    if ([string]::IsNullOrWhiteSpace($cwd)) { $cwd = (Get-Location).Path }
    $root = Get-ProjectRoot $cwd
    if ([string]::IsNullOrWhiteSpace($root)) { exit 0 }

    $required = @('AGENTS.md', 'PROJECT.md', 'ARCHITECTURE.md', 'DECISIONS.md', 'TASKS.md')
    $missing = @($required | Where-Object { -not (Test-Path -LiteralPath (Join-Path $root $_)) })
    $message = "Project context found: $root. Read AGENTS.md, PROJECT.md, ARCHITECTURE.md, DECISIONS.md and TASKS.md before work."
    if ($missing.Count -gt 0) {
        $message += " Missing: " + ($missing -join ', ') + ". Status: MISSING."
    }

    @{
        hookSpecificOutput = @{
            hookEventName = 'SessionStart'
            additionalContext = $message
        }
    } | ConvertTo-Json -Depth 5 -Compress
}
catch {
    exit 0
}

