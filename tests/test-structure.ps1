$ErrorActionPreference = 'Stop'
$repo = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $repo 'scripts/lib/Kit.Common.ps1')
$manifest = Read-KitComponentManifest $repo
foreach ($source in $manifest.sources) {
    $path = Join-Path $repo $source.path
    Assert-KitNoReparsePointPath $path
    $kind = if ($source.type -eq 'file') { 'Leaf' } else { 'Container' }
    if (-not (Test-Path -LiteralPath $path -PathType $kind)) { throw "Missing component source: $($source.path)" }
}
foreach ($file in Get-ChildItem -LiteralPath $repo -Filter '*.ps1' -Recurse -File) {
    $tokens=$null; $errors=$null
    $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
    if ($errors.Count) { throw "PowerShell syntax errors: $($file.FullName): $($errors.Message -join '; ')" }
}
& (Join-Path $repo 'scripts/sync-instructions.ps1') -Check
foreach ($file in Get-ChildItem -LiteralPath $repo -Filter '*.md' -Recurse -File | Where-Object { $_.FullName -notmatch '\\docs\\(releases|roles)\\|\\integrations\\' }) {
    $text = [IO.File]::ReadAllText($file.FullName)
    foreach ($match in [regex]::Matches($text,'\]\(([^)]+)\)')) {
        $target = $match.Groups[1].Value.Trim('<','>')
        if ($target -match '^(?:[a-zA-Z][a-zA-Z0-9+.-]*:|#|/)' -or $target -match '\s+"') { continue }
        $target = [Uri]::UnescapeDataString(($target -split '#')[0])
        if ($target -and -not (Test-Path -LiteralPath (Join-Path $file.DirectoryName $target))) { throw "Broken local Markdown link in $($file.FullName): $target" }
    }
}
$temp = Join-Path ([IO.Path]::GetTempPath()) ('SystemManifest-' + [guid]::NewGuid().ToString('N'))
try {
    New-Item -ItemType Directory -Path $temp | Out-Null
    $original = [IO.File]::ReadAllText((Join-Path $repo 'kit.manifest.json'))
    $cases = @('../escape','/absolute','C:/absolute','a\b','a//b','a/./b','a/../b','a/NUL.txt','a/file:stream','a/trailing.')
    foreach ($path in $cases) {
        $bad = $original | ConvertFrom-Json
        $bad.sources[0].path = $path
        [IO.File]::WriteAllText((Join-Path $temp 'kit.manifest.json'),($bad | ConvertTo-Json -Depth 8))
        $failed=$false; try { $null=Read-KitComponentManifest $temp } catch { $failed=$true }
        if (-not $failed) { throw "Unsafe manifest accepted: $path" }
    }
    foreach ($case in @('duplicate','nested','target','part')) {
        $bad = $original | ConvertFrom-Json
        switch ($case) {
            'duplicate' { $bad.sources[1].path = $bad.sources[0].path }
            'nested' { $bad.sources[1].path = $bad.sources[0].path+'/nested' }
            'target' { $bad.sources[1].install = $bad.sources[0].install }
            'part' { $bad.instructionParts = @('unexported.md') }
        }
        [IO.File]::WriteAllText((Join-Path $temp 'kit.manifest.json'),($bad | ConvertTo-Json -Depth 8))
        $failed=$false; try { $null=Read-KitComponentManifest $temp } catch { $failed=$true }
        if (-not $failed) { throw "Invalid manifest accepted: $case" }
    }
    Write-Host 'Structure, PowerShell syntax, active Markdown links, generated rules and 14 invalid-manifest cases PASS.'
} finally {
    $full=[IO.Path]::GetFullPath($temp); $prefix=[IO.Path]::GetFullPath([IO.Path]::GetTempPath()).TrimEnd('\')+'\'
    if (-not $full.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) -or (Split-Path -Leaf $full) -notmatch '^SystemManifest-[0-9a-f]{32}$') { throw 'Unsafe test cleanup.' }
    if (Test-Path -LiteralPath $full) { Remove-Item -LiteralPath $full -Recurse -Force }
}
