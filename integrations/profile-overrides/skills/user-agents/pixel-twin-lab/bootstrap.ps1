[CmdletBinding()]
param([switch]$Apply, [string]$PythonPath)
$ErrorActionPreference = 'Stop'
$venv = Join-Path $PSScriptRoot '.venv'
$python = Join-Path $venv 'Scripts\python.exe'
$requirements = Join-Path $PSScriptRoot 'scripts\requirements.txt'

# Refuse junctions before creating or updating this skill-local environment.
foreach ($path in @($PSScriptRoot, $venv, (Split-Path -Parent $python), $python, $requirements)) {
    $candidate = [IO.Path]::GetFullPath($path)
    while ($candidate) {
        if (Test-Path -LiteralPath $candidate) {
            if (((Get-Item -LiteralPath $candidate -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0) {
                throw 'Refusing a reparse-point dependency path.'
            }
        }
        $candidate = Split-Path -Parent $candidate
    }
}
if (-not (Test-Path -LiteralPath $requirements -PathType Leaf)) { throw 'Pixel Twin requirements.txt is missing.' }
if (-not $Apply) {
    Write-Host 'Preview: create this Skill''s .venv with an existing Python 3.10+, then install scripts/requirements.txt and verify Pillow. No software was installed.'
    return
}
if (-not (Test-Path -LiteralPath $python -PathType Leaf)) {
    if (Test-Path -LiteralPath $venv) { throw 'Incomplete .venv exists; inspect it before repairing. Nothing was overwritten.' }
    $prefix = @()
    if ($PythonPath) {
        if (-not [IO.Path]::IsPathRooted($PythonPath) -or -not (Test-Path -LiteralPath $PythonPath -PathType Leaf)) { throw 'PythonPath must name an existing absolute executable path.' }
        $basePython = $PythonPath
    } else {
        $launcher = Get-Command py.exe -ErrorAction SilentlyContinue
        if ($null -ne $launcher) { $basePython = $launcher.Source; $prefix = @('-3') }
        else {
            $command = Get-Command python.exe -ErrorAction SilentlyContinue
            if ($null -eq $command) { throw 'DEPENDENCY MISSING: install Python 3.10+ separately or pass -PythonPath to an existing runtime.' }
            $basePython = $command.Source
        }
    }
    if ($basePython -match '(?i)[\\/]Microsoft[\\/]WindowsApps[\\/]') { throw 'Windows Store aliases are not a Python runtime; pass -PythonPath to a real installation.' }
    & $basePython @prefix -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)'
    if ($LASTEXITCODE -ne 0) { throw 'Python 3.10 or later is required.' }
    & $basePython @prefix -m venv $venv
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $python -PathType Leaf)) { throw 'Creating the local Python environment failed; inspect .venv before retrying.' }
}
& $python -c 'import sys; sys.exit(0 if sys.version_info >= (3,10) else 1)'
if ($LASTEXITCODE -ne 0) { throw 'Existing Pixel Twin Python is older than 3.10.' }
& $python -m pip install --disable-pip-version-check -r $requirements
if ($LASTEXITCODE -ne 0) { throw 'Pillow installation failed. Environment retained for inspection; no ready status recorded.' }
& $python -c 'import PIL; major=int(PIL.__version__.split(".")[0]); assert 10 <= major < 12'
if ($LASTEXITCODE -ne 0) { throw 'Pillow verification failed.' }
Write-Host 'Pixel Twin Python/Pillow verified. Browser capture dependencies remain a separate optional setup.'
