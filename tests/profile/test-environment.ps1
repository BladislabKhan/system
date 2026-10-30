[CmdletBinding()]
param()
$ErrorActionPreference='Stop'
$repo=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$scriptPath=Join-Path $repo 'scripts/check-environment.ps1'
. (Join-Path $repo 'scripts/lib/Environment.Common.ps1')
$sandbox=Join-Path $env:TEMP ('CodexKitEnvironmentTest-'+[guid]::NewGuid().ToString('N'))
$original=@{}; foreach($key in @('USERPROFILE','CODEX_HOME','LOCALAPPDATA','PATH','ENV_TEST_LOG','ENV_TEST_INVENTORY')){$original[$key]=[Environment]::GetEnvironmentVariable($key)}
$passed=0
function Check([bool]$Value,[string]$Message){if(-not $Value){throw ('FAIL: '+$Message)};$script:passed++;Write-Host ('PASS: '+$Message)}
function Run-Check([string[]]$Options){
    $parameters=@{Json=$true}
    for($i=0;$i -lt $Options.Count;$i++){
        $name=$Options[$i].TrimStart('-')
        if($name -in @('Component','Invalidate')){$i++;$parameters[$name]=$Options[$i]}else{$parameters[$name]=$true}
    }
    (& $scriptPath @parameters)|ConvertFrom-Json
}
try {
    $user=Join-Path $sandbox 'user';$codex=Join-Path $sandbox 'codex';$local=Join-Path $sandbox 'local';$bin=Join-Path $sandbox 'bin'
    New-Item -ItemType Directory -Path $user,$codex,$local,$bin -Force|Out-Null
    $env:USERPROFILE=$user;$env:CODEX_HOME=$codex;$env:LOCALAPPDATA=$local;$env:PATH=$bin+';'+$original.PATH
    $env:ENV_TEST_LOG=Join-Path $sandbox 'calls.txt';$env:ENV_TEST_INVENTORY=Join-Path $sandbox 'inventory.json'
    [IO.File]::WriteAllText((Join-Path $bin 'codex.cmd'),"@echo off`r`necho %*>>`"%ENV_TEST_LOG%`"`r`ntype `"%ENV_TEST_INVENTORY%`"`r`n")
    $records=@(
        [pscustomobject]@{name='same';marketplaceName='custom';installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='renamed';marketplaceName='remote';installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='built';marketplaceName='openai-bundled';installed=$true;enabled=$true;installPolicy='AVAILABLE'},
        [pscustomobject]@{name='default';marketplaceName='remote';installed=$false;enabled=$false;installPolicy='INSTALLED_BY_DEFAULT'},
        [pscustomobject]@{name='disabled';marketplaceName='custom';installed=$true;enabled=$false;installPolicy='AVAILABLE'}
    )
    [IO.File]::WriteAllText($env:ENV_TEST_INVENTORY,([pscustomobject]@{installed=$records}|ConvertTo-Json -Depth 8))
    $config=Join-Path $codex 'config.toml'
    [IO.File]::WriteAllText($config,"[plugins.`"same@custom`"]`nenabled = true`n[plugins.`"old-name@remote`"]`nenabled = true`n[plugins.`"disabled@custom`"]`nenabled = false`n")
    $before=Get-ProfileHash $config
    $result=Run-Check @('-Component','plugins')
    $rows=@($result.components[0].check.details)
    Check ($rows.Count -eq 6) 'CLI and config identities are reconciled without merging guessed aliases'
    Check (@($rows|Where-Object{$_.id -eq 'old-name@remote' -and $_.reconciliation -eq 'config-only' -and $_.selection -eq 'excluded'}).Count -eq 1) 'config-only identity is excluded and unresolved'
    Check (@($rows|Where-Object{$_.id -eq 'disabled@custom' -and $_.selection -eq 'excluded'}).Count -eq 1) 'disabled entry remains visible but excluded'
    Check (@($rows|Where-Object{$_.kind -eq 'builtin'}).Count -eq 1 -and @($rows|Where-Object{$_.kind -eq 'account'}).Count -eq 1) 'builtin and account components are distinguished'
    Check (@($rows|Where-Object{$_.session -ne 'NOT TESTED' -or $_.authorization -ne 'NOT TESTED'}).Count -eq 0) 'installed flags do not claim session discovery or service authentication'
    Check (-not (Test-Path -LiteralPath (Join-Path $local 'CodexKit'))) 'default check does not save cache or create global state'
    Check ((Get-ProfileHash $config) -eq $before) 'read-only inventory preserves profile config'
    $saved=Run-Check @('-Component','plugins','-Save')
    $cache=$saved.cachePath
    $calls=@(Get-Content -LiteralPath $env:ENV_TEST_LOG).Count
    $cached=Run-Check @('-Component','plugins')
    Check ($cached.components[0].source -eq 'cache' -and @(Get-Content -LiteralPath $env:ENV_TEST_LOG).Count -eq $calls) 'second project reuses readiness without CLI inventory or installation'
    $targeted=Run-Check @('-Component','core','-Refresh')
    Check (@(Get-Content -LiteralPath $env:ENV_TEST_LOG).Count -eq $calls -and $targeted.components[0].check.status -eq 'NOT INSTALLED') 'targeted core check does not inventory plugins'
    [IO.File]::AppendAllText($config,"`n# component change`n")
    $changed=Run-Check @('-Component','plugins')
    Check ($changed.components[0].source -eq 'fresh') 'changed config invalidates cached plugin observation'
    $null=Run-Check @('-Component','plugins','-Save')
    $env:CODEX_HOME=Join-Path $sandbox 'other-codex'
    $profileChanged=Run-Check @('-Component','plugins')
    Check ($profileChanged.components[0].source -eq 'fresh') 'CODEX_HOME change rejects old readiness'
    Check ($profileChanged.components[0].check.status -eq 'AVAILABLE' -and @($profileChanged.components[0].check.details).Count -eq 5) 'missing config still permits verified CLI inventory'
    $env:CODEX_HOME=$codex
    $data=Get-Content -LiteralPath $cache -Raw|ConvertFrom-Json;$data.identity='different-machine-or-os';Write-ProfileJson $cache $data
    Check ((Run-Check @('-Component','plugins')).components[0].source -eq 'fresh') 'machine/OS identity mismatch rejects old readiness'
    $null=Run-Check @('-Component','plugins','-Save')
    $invalid=Run-Check @('-Invalidate','os-reinstall')
    Check ($invalid.status -eq 'INVALIDATED' -and @((Get-Content -LiteralPath $cache -Raw|ConvertFrom-Json).components).Count -eq 0) 'OS reinstall invalidation clears prior component observations without installing'
    $null=Run-Check @('-Component','plugins','-Save')
    $null=Run-Check @('-Component','core','-Save')
    $null=Run-Check @('-Component','plugins','-Invalidate','component-error')
    Check (@((Get-Content -LiteralPath $cache -Raw|ConvertFrom-Json).components|Where-Object{$_.component -eq 'core'}).Count -eq 1) 'local error invalidates only affected component'
    $awesome=Join-Path $codex 'skills/awesome-design-md';$toolkit=Join-Path $codex 'toolkits/awesome-design-md'
    New-Item -ItemType Directory -Path $awesome,$toolkit -Force|Out-Null
    [IO.File]::WriteAllText((Join-Path $awesome 'SKILL.md'),'fixture');[IO.File]::WriteAllText((Join-Path $toolkit 'README.md'),'fixture');[IO.File]::WriteAllText((Join-Path $toolkit 'LICENSE'),'fixture')
    Check ((Run-Check @('-Component','awesome-design-md','-Save')).components[0].check.status -eq 'AVAILABLE') 'Codex-home Awesome Skill and toolkit are discovered'
    Remove-Item -LiteralPath (Join-Path $awesome 'SKILL.md')
    $removed=Run-Check @('-Component','awesome-design-md')
    Check ($removed.components[0].source -eq 'fresh' -and $removed.components[0].check.status -eq 'NOT INSTALLED') 'Codex-home Awesome Skill removal invalidates cached availability'
    $broken=Get-Content -LiteralPath $cache -Raw|ConvertFrom-Json;$broken.components=@([pscustomobject]@{component='plugins'})
    Write-ProfileJson $cache $broken
    Check ((Run-Check @('-Component','plugins')).components[0].source -eq 'fresh') 'malformed advisory cache cannot suppress fresh checks'
    $failed=$false;$env:LOCALAPPDATA=$repo
    try{$null=Run-Check @('-Component','core','-Save')}catch{$failed=$_.Exception.Message -match 'outside the Kit repository'}
    Check $failed 'cache writes inside source repository are rejected'
    $env:LOCALAPPDATA=$local
    Check (@(Get-Content -LiteralPath $env:ENV_TEST_LOG|Where-Object{$_ -notmatch '^plugin list --json\s*$'}).Count -eq 0) 'all environment checks use read-only CLI commands only'
    Write-Host ('Environment tests complete: '+$passed+' assertions passed.')
} finally {
    foreach($key in $original.Keys){[Environment]::SetEnvironmentVariable($key,$original[$key])}
    if(Test-Path -LiteralPath $sandbox){Assert-ProfileNoReparsePath $sandbox;if(-not (Test-ProfileWithin $sandbox ([IO.Path]::GetFullPath($env:TEMP)))){throw 'Unsafe test cleanup.'};Remove-Item -LiteralPath $sandbox -Recurse -Force}
}
