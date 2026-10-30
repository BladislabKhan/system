[CmdletBinding()]
param(
    [ValidateSet('all','plugins','core','pixel-twin-lab','awesome-design-md')][string]$Component='all',
    [switch]$Refresh,
    [switch]$Save,
    [ValidateSet('os-reinstall','component-changed','component-error','manual')][string]$Invalidate,
    [switch]$Json
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'lib/Environment.Common.ps1')
$ctx=Get-ProfileContext
$cachePath=Join-Path $ctx.StateRoot 'environment/readiness.json'
Assert-EnvironmentCachePath $ctx $cachePath
$identity=Get-EnvironmentIdentity $ctx
$cache=$null
if (Test-Path -LiteralPath $cachePath -PathType Leaf) {
    try {
        $candidate=Get-Content -LiteralPath $cachePath -Raw | ConvertFrom-Json
        if ($candidate.schemaVersion -eq 1 -and $candidate.identity -ceq $identity) {
            foreach ($record in @($candidate.components)) {
                if ($record.component -notin $script:EnvironmentComponents -or $record.fingerprint -cnotmatch '^[0-9a-f]{64}$' -or -not $record.checkedAtUtc -or -not $record.status) { throw 'Invalid advisory cache record.' }
            }
            $cache=$candidate
        }
    } catch { $cache=$null }
}
$selected=if ($Component -eq 'all') { $script:EnvironmentComponents } else { @($Component) }
if ($Invalidate -eq 'os-reinstall') { $selected=$script:EnvironmentComponents }
$records=if ($cache) { @($cache.components) } else { @() }
if ($Invalidate) {
    $records=@($records | Where-Object { $selected -cnotcontains $_.component })
    Write-ProfileJson $cachePath ([pscustomobject]@{schemaVersion=1;identity=$identity;components=$records;invalidatedAtUtc=[DateTime]::UtcNow.ToString('o');reason=$Invalidate})
    $result=[pscustomobject]@{status='INVALIDATED';components=$selected;reason=$Invalidate;cachePath=$cachePath;action='No installation. Run a read-only check, then -Save only when recording setup readiness is authorized.'}
} else {
    $output=foreach ($name in $selected) {
        $previous=@($records | Where-Object { $_.component -ceq $name })
        if (-not $Refresh -and $previous.Count -eq 1 -and $previous[0].fingerprint -ceq (Get-EnvironmentFingerprint $ctx $name)) {
            $record=$previous[0]; $source='cache'
        } else { $record=Get-EnvironmentComponent $ctx $name; $source='fresh' }
        $records=@($records | Where-Object { $_.component -cne $name })+@($record)
        [pscustomobject]@{source=$source;check=$record}
    }
    if ($Save) { Write-ProfileJson $cachePath ([pscustomobject]@{schemaVersion=1;identity=$identity;components=@($records)}) }
    $result=[pscustomobject]@{target=[pscustomobject]@{profile=$ctx.Profile;codexHome=$ctx.CodexHome};saved=[bool]$Save;cachePath=$cachePath;components=@($output);limits='Advisory readiness only. Session tools, external authorization, hooks and workflow behavior are NOT TESTED. Cheap file/directory metadata does not detect all nested plugin/Pillow/toolkit changes. Explicit component changes/errors require targeted -Invalidate or -Refresh; restore always verifies actual state.'}
}
if ($Json) { $result | ConvertTo-Json -Depth 16 }
else { $result | ConvertTo-Json -Depth 16 | Write-Host }
