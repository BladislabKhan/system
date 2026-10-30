function Assert-KitRelativePath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path) -or $Path -match '[\\:\x00-\x1f]' -or $Path.StartsWith('/')) { throw 'Invalid component relative path.' }
    foreach ($part in $Path.Split('/')) {
        if ($part -in @('','.','..') -or $part -match '[<>"|?*]' -or $part.EndsWith('.') -or $part.EndsWith(' ') -or $part -match '^(?i:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)') { throw 'Invalid component path segment.' }
    }
}

function Read-KitComponentManifest([string]$RepoRoot) {
    $manifest = [IO.File]::ReadAllText((Join-Path $RepoRoot 'kit.manifest.json')) | ConvertFrom-Json
    if ($manifest.schemaVersion -ne 1 -or @($manifest.sources).Count -eq 0 -or @($manifest.instructionParts).Count -eq 0) { throw 'Invalid component manifest schema.' }
    $paths = @{}
    $targets = @{}
    foreach ($source in $manifest.sources) {
        Assert-KitRelativePath ([string]$source.path)
        if ($source.type -notin @('file','directory')) { throw 'Invalid component source type.' }
        foreach ($previous in $paths.Keys) {
            if ($source.path -ieq $previous -or $source.path.StartsWith($previous+'/',[StringComparison]::OrdinalIgnoreCase) -or $previous.StartsWith($source.path+'/',[StringComparison]::OrdinalIgnoreCase)) { throw 'Overlapping component source paths.' }
        }
        $paths[$source.path] = $true
        if ($source.PSObject.Properties['install']) {
            if ($source.type -ne 'directory' -or $source.install -cnotin @('skills','agents','hooks') -or $targets.ContainsKey($source.install)) { throw 'Invalid or conflicting component install target.' }
            $targets[$source.install] = $true
        }
    }
    if ($targets.Count -ne 3) { throw 'Required component install targets are missing.' }
    $parts = @{}
    foreach ($part in $manifest.instructionParts) {
        Assert-KitRelativePath ([string]$part)
        if ($parts.ContainsKey($part)) { throw 'Duplicate instruction part.' }
        $parts[$part] = $true
        if (@($manifest.sources | Where-Object { ($_.type -eq 'file' -and $_.path -ceq $part) -or ($_.type -eq 'directory' -and $part.StartsWith($_.path+'/',[StringComparison]::Ordinal)) }).Count -ne 1) { throw 'Instruction part is not exported.' }
    }
    return $manifest
}
