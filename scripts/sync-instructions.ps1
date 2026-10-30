[CmdletBinding()]
param([switch]$Apply, [switch]$Check)
$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'lib/Kit.Common.ps1')
$source = Join-Path $repo 'core/shared-agents.md'
$target = Join-Path $repo 'templates/project/AGENTS.md'
Assert-KitNoReparsePointPath $source
Assert-KitNoReparsePointPath $target
$shared = [IO.File]::ReadAllText($source).Replace("`r`n","`n").TrimEnd()
$text = [IO.File]::ReadAllText($target).Replace("`r`n","`n")
$pattern = '(?s)<!-- SYSTEM-SHARED:BEGIN -->.*?<!-- SYSTEM-SHARED:END -->'
if ([regex]::Matches($text,$pattern).Count -ne 1) { throw 'Expected one generated shared-instructions region.' }
$region = "<!-- SYSTEM-SHARED:BEGIN -->`n" + $shared + "`n<!-- SYSTEM-SHARED:END -->"
$expected = [regex]::Replace($text,$pattern,[Text.RegularExpressions.MatchEvaluator]{ param($match) $region })
if ($expected -ceq $text) { Write-Host 'Shared project instructions are current.'; return }
if ($Check -or -not $Apply) { throw 'Shared project instructions are stale. Run scripts/sync-instructions.ps1 -Apply.' }
Write-AtomicUtf8 $target $expected
Write-Host 'Updated shared region; project-specific instructions preserved.'
