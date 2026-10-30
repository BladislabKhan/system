[CmdletBinding()]
param(
    [Parameter(Mandatory=$true,ParameterSetName='Restore')][string]$ArchivePath,
    [Parameter(Mandatory=$true,ParameterSetName='Rollback')][ValidatePattern('^\d{8}-\d{9}$')][string]$RollbackId,
    [switch]$Apply
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'lib/Environment.Common.ps1')
$ctx = Get-ProfileContext

function Invoke-ProfileKitScript([string]$Path,[string[]]$Arguments) {
    try {
        if ($Arguments.Count -eq 0) { $captured = @(& $Path 2>&1 3>&1 6>&1) }
        elseif ($Arguments.Count -eq 1 -and $Arguments[0] -eq '-Apply') { $captured = @(& $Path -Apply 2>&1 3>&1 6>&1) }
        elseif ($Arguments.Count -eq 2 -and $Arguments[0] -eq '-BackupId') { $captured = @(& $Path -BackupId $Arguments[1] 2>&1 3>&1 6>&1) }
        elseif ($Arguments.Count -eq 3 -and $Arguments[0] -eq '-BackupId' -and $Arguments[2] -eq '-Apply') { $captured = @(& $Path -BackupId $Arguments[1] -Apply 2>&1 3>&1 6>&1) }
        else { throw 'Unsupported Kit script argument shape.' }
    } catch { throw 'Kit script failed; raw output was withheld.' }
    $text = ($captured | ForEach-Object { [string]$_ }) -join [Environment]::NewLine
    $conflictPattern = '(?im)^\s*(?:WARNING:\s*)?CONFLICT(?:\s|$)|^\s*Preview found conflicts(?:\.|$)|^\s*Install conflicts found(?:\:|$)'
    $hasConflict = [regex]::IsMatch($text,$conflictPattern)
    if ($hasConflict) {
        foreach ($line in ($text -split [string][char]10)) { if ($line -match $conflictPattern) { Write-Warning $line.Trim() } }
    }
    [pscustomobject]@{ conflict=$hasConflict; text=$text }
}
function Get-ProfileStatePath([string]$Id) { Join-Path (Join-Path (Join-Path $ctx.StateRoot 'profile-restores') $Id) 'state.json' }
function Write-ProfileState($State) { Write-ProfileJson (Get-ProfileStatePath ([string]$State.rollbackId)) $State }
function Assert-ProfileStateTargets($State) {
    if (-not $State.PSObject.Properties['targetRoots']) { throw 'CONFLICT legacy restore state has no target roots; review its rollback before continuing.' }
    foreach ($name in @('Profile','CodexHome','AgentsSkills','CodexSkills')) {
        if (-not $State.targetRoots.PSObject.Properties[$name] -or -not [string]::Equals([string]$State.targetRoots.$name,[string]$ctx.$name,[StringComparison]::OrdinalIgnoreCase)) { throw 'CONFLICT restore target roots changed; refusing to reuse another profile state.' }
    }
}
function Get-ProfileFileRoot([string]$Root) {
    switch ($Root) {
        'user-agents' { return $ctx.AgentsSkills }
        'codex-home' { return $ctx.CodexSkills }
        'toolkits' { return (Join-Path $ctx.CodexHome 'toolkits') }
        default { throw 'Invalid profile destination root.' }
    }
}
function Copy-ProfileAtomicFile([string]$Source,[string]$Target,[string]$ExpectedHash) {
    $parent=Split-Path -Parent $Target
    if(-not (Test-Path -LiteralPath $parent -PathType Container)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    Assert-ProfileNoReparsePath $parent;Assert-ProfileNoReparsePath $Target
    if(Test-Path -LiteralPath $Target){throw 'Profile target appeared during restore; refusing to replace it.'}
    $temp=Join-Path $parent ('.codexkit-restore-'+[guid]::NewGuid().ToString('N')+'.tmp')
    try{
        Copy-Item -LiteralPath $Source -Destination $temp
        if((Get-ProfileHash $temp) -ne $ExpectedHash){throw 'Staged profile file hash mismatch.'}
        Assert-ProfileNoReparsePath $Target
        [IO.File]::Move($temp,$Target)
        if((Get-ProfileHash $Target) -ne $ExpectedHash){throw 'Restored profile file hash mismatch.'}
    }finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp -Force}}
}
function Write-ProfileAtomicText([string]$Path,[string]$Text,[string]$ExpectedHash,[string]$ExpectedCurrentHash,[switch]$ExpectMissing) {
    $parent=Split-Path -Parent $Path
    if(-not (Test-Path -LiteralPath $parent -PathType Container)){New-Item -ItemType Directory -Path $parent -Force|Out-Null}
    Assert-ProfileNoReparsePath $parent;Assert-ProfileNoReparsePath $Path
    $temp=Join-Path $parent ('.codexkit-config-'+[guid]::NewGuid().ToString('N')+'.tmp')
    $displaced=$temp+'.old'
    try{
        [IO.File]::WriteAllText($temp,$Text,(New-Object Text.UTF8Encoding($false)))
        if((Get-ProfileHash $temp) -ne $ExpectedHash){throw 'Staged config hash mismatch.'}
        if(Test-Path -LiteralPath $Path -PathType Leaf){
            if($ExpectMissing -or (Get-ProfileHash $Path) -ne $ExpectedCurrentHash){throw 'Config changed during restore; refusing to replace it.'}
            [IO.File]::Replace($temp,$Path,$displaced)
        }else{
            if(-not $ExpectMissing){throw 'Config disappeared during restore; refusing to replace it.'}
            [IO.File]::Move($temp,$Path)
        }
        if((Get-ProfileHash $Path) -ne $ExpectedHash){throw 'Updated config hash mismatch.'}
        if(Test-Path -LiteralPath $displaced -PathType Leaf){Remove-Item -LiteralPath $displaced -Force}
    }finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp -Force}}
}
function Restore-ProfileAtomicFile([string]$Backup,[string]$Path,[string]$ExpectedBackupHash,[string]$ExpectedCurrentHash) {
    $parent=Split-Path -Parent $Path;Assert-ProfileNoReparsePath $parent;Assert-ProfileNoReparsePath $Backup;Assert-ProfileNoReparsePath $Path
    $temp=Join-Path $parent ('.codexkit-config-rollback-'+[guid]::NewGuid().ToString('N')+'.tmp');$displaced=$temp+'.old'
    try{
        Copy-Item -LiteralPath $Backup -Destination $temp
        if((Get-ProfileHash $temp) -ne $ExpectedBackupHash){throw 'Config preimage hash mismatch.'}
        if((Get-ProfileHash $Path) -ne $ExpectedCurrentHash){throw 'Config changed during rollback.'}
        [IO.File]::Replace($temp,$Path,$displaced)
        if((Get-ProfileHash $Path) -ne $ExpectedBackupHash){throw 'Restored config preimage hash mismatch.'}
        if(Test-Path -LiteralPath $displaced -PathType Leaf){Remove-Item -LiteralPath $displaced -Force}
    }finally{if(Test-Path -LiteralPath $temp -PathType Leaf){Remove-Item -LiteralPath $temp -Force}}
}
function Get-ProfilePreferenceLine($P) {
    if ($P.section -eq 'features' -and $P.key -eq 'memories' -and $P.type -eq 'bool') { return 'memories = ' + ([bool]$P.value).ToString().ToLowerInvariant() }
    if ($P.section -eq 'tui' -and $P.key -eq 'locale_override' -and $P.type -eq 'string') {
        $v=[string]$P.value
        if ($v -match '[\r\n]') { throw 'Invalid locale preference.' }
        return 'locale_override = "' + ($v.Replace('\','\\').Replace('"','\"')) + '"'
    }
    throw 'Archive contains a preference outside the allowlist.'
}
function Get-ProfilePreferencePlan([string]$Path,[object[]]$Preferences) {
    $text=if (Test-Path -LiteralPath $Path -PathType Leaf) {[IO.File]::ReadAllText($Path)} else {''}
    $nl=if ($text.Contains([Environment]::NewLine)) {[Environment]::NewLine} else {[string][char]10}
    $lines=New-Object System.Collections.Generic.List[string]
    foreach($line in ($text -split "\r?\n")){$lines.Add([string]$line)}
    if($lines.Count -eq 1 -and $lines[0] -eq ''){$lines.Clear()}
    $changes=New-Object System.Collections.Generic.List[object]
    foreach($p in $Preferences){
        $line=Get-ProfilePreferenceLine $p; $section=[string]$p.section; $key=[string]$p.key
        $start=-1; $end=$lines.Count
        for($i=0;$i -lt $lines.Count;$i++){
            if($lines[$i] -match '^\s*\[([^\]]+)\]\s*(?:#.*)?$'){
                if($start -ge 0){$end=$i;break}
                if($Matches[1].Trim() -eq $section){$start=$i}
            }
        }
        if($start -ge 0){
            $found=@()
            for($i=$start+1;$i -lt $end;$i++){if($lines[$i] -match ('^\s*'+[regex]::Escape($key)+'\s*=\s*(.*?)\s*(?:#.*)?$')){$found+=,[pscustomobject]@{index=$i;value=$Matches[1].Trim()}}}
            if($found.Count -gt 1){throw "CONFLICT duplicate config key: $section.$key"}
            if($found.Count -eq 1){
                $v=ConvertFrom-ProfileTomlScalar $found[0].value
                if($null -eq $v -or [string]$v -cne [string]$p.value -or ($p.type -eq 'bool' -and [bool]$v -ne [bool]$p.value)){throw "CONFLICT existing config preference differs: $section.$key"}
                continue
            }
            $lines.Insert($end,$line); $changes.Add([pscustomobject]@{section=$section;key=$key;line=$line;sectionCreated=$false}); continue
        }
        if($lines.Count -gt 0 -and $lines[$lines.Count-1] -ne ''){$lines.Add('')}
        $lines.Add('['+$section+']'); $lines.Add($line)
        $changes.Add([pscustomobject]@{section=$section;key=$key;line=$line;sectionCreated=$true})
    }
    [pscustomobject]@{text=($lines.ToArray() -join $nl);changes=$changes.ToArray()}
}
function Get-ProfileDestinations([string]$Root,$Data) {
    if($Data.schemaVersion -ne 1 -or $null -eq $Data.skills -or $null -eq $Data.preferences -or $null -eq $Data.plugins -or $null -eq $Data.marketplaces){throw 'Profile payload is invalid.'}
    if($Data.release.owner -cne 'BladislabKhan' -or $Data.release.repository -cnotin @('codex-kit','system') -or [string]$Data.release.tag -cnotmatch '^profile-\d{8}(?:-v[1-9]\d*)?$' -or $Data.release.asset -cne 'codex-kit-profile.zip'){throw 'Profile release provenance metadata is invalid.'}
    $declared=@{}
    foreach($s in @($Data.skills)){
        if($s.root -notin @('user-agents','codex-home') -or [string]$s.name -notmatch '^[A-Za-z0-9._-]+$' -or $s.name -in @('.','..')){throw 'Profile skill declaration is invalid.'}
        $declared[[string]$s.root+'/'+[string]$s.name]=$true
    }
    $result=New-Object System.Collections.Generic.List[object]; $skillRoot=Join-Path $Root 'profile/skills'
    if(Test-Path -LiteralPath $skillRoot -PathType Container){
        foreach($f in Get-ChildItem -LiteralPath $skillRoot -File -Recurse -Force){
            Assert-ProfileNoReparsePath $f.FullName
            $rel=$f.FullName.Substring($skillRoot.Length).TrimStart('\') -replace '\\','/'
            $p=$rel -split '/',3
            if($p.Count -ne 3 -or $p[0] -notin @('user-agents','codex-home') -or -not $declared.ContainsKey($p[0]+'/'+$p[1])){throw "Undeclared profile skill file: $rel"}
            $base=Get-ProfileFileRoot $p[0]
            $sub=$p[1]+'/'+$p[2]; $target=[IO.Path]::GetFullPath((Join-Path $base ($sub -replace '/', [IO.Path]::DirectorySeparatorChar)))
            if(-not (Test-ProfileWithin $target $base)){throw 'Profile skill destination escaped its managed root.'}
            Assert-ProfileNoReparsePath $target
            $result.Add([pscustomobject]@{root=$p[0];relative=$sub;source=$f.FullName;target=$target;sha256=(Get-ProfileHash $f.FullName)})
        }
    }
    $toolkits = if ($Data.PSObject.Properties['toolkits']) { @($Data.toolkits) } else { @() }
    foreach ($toolkit in $toolkits) { if ($toolkit.name -cne 'awesome-design-md') { throw 'Unsupported profile toolkit.' } }
    $toolkitRoot = Join-Path $Root 'profile/toolkits'
    if (Test-Path -LiteralPath $toolkitRoot -PathType Container) {
        foreach ($f in Get-ChildItem -LiteralPath $toolkitRoot -File -Recurse -Force) {
            Assert-ProfileNoReparsePath $f.FullName
            $rel = $f.FullName.Substring($toolkitRoot.Length).TrimStart('\') -replace '\\','/'
            if ($rel -notmatch '^awesome-design-md/.+' -or @($toolkits | Where-Object { $_.name -ceq 'awesome-design-md' }).Count -ne 1) { throw 'Undeclared profile toolkit file.' }
            $base = Get-ProfileFileRoot 'toolkits'
            $target = [IO.Path]::GetFullPath((Join-Path $base $rel))
            if (-not (Test-ProfileWithin $target $base)) { throw 'Toolkit destination escaped its managed root.' }
            Assert-ProfileNoReparsePath $target
            $result.Add([pscustomobject]@{root='toolkits';relative=$rel;source=$f.FullName;target=$target;sha256=(Get-ProfileHash $f.FullName)})
        }
    }
    if ($Data.PSObject.Properties['prerequisites']) {
        foreach ($p in @($Data.prerequisites)) {
            if ($p.id -cne 'pixel-twin-lab-python' -or $p.skillName -cne 'pixel-twin-lab' -or $p.skillRoot -notin @('user-agents','codex-home') -or @($p.modules).Count -ne 1 -or $p.modules[0] -cne 'PIL' -or -not $declared.ContainsKey([string]$p.skillRoot+'/'+[string]$p.skillName)) { throw 'Unsupported profile prerequisite.' }
        }
    }
    foreach($m in @($Data.marketplaces)){
        if($m.type -eq 'builtin'){if($script:ProfileBuiltinMarketplaces -cnotcontains [string]$m.name){throw 'Unknown built-in marketplace.'}}
        elseif($m.type -eq 'git'){if(-not (Test-ProfileMarketplaceUrl ([string]$m.source))){throw "CONFLICT unsafe marketplace source: $($m.name)"}}
        elseif($m.type -eq 'remote'){if($m.name -cne 'openai-curated-remote' -or $m.source){throw 'Unknown remote marketplace.'}}
        elseif($m.type -eq 'kit'){if($m.name -cne 'openai-cloudflare' -or $m.source -cne 'marketplaces/openai-cloudflare'){throw 'Unknown Kit marketplace.'}}
        else{throw 'Marketplace entry type is invalid.'}
    }
    foreach($p in @($Data.plugins)){
        if([string]$p.id -notmatch '^[A-Za-z0-9._-]+$' -or ([string]$p.marketplace -ne '' -and [string]$p.marketplace -notmatch '^[A-Za-z0-9._-]+$')){throw 'Plugin identifier is invalid.'}
        if($p.marketplace -and @($Data.marketplaces|Where-Object{$_.name -ceq $p.marketplace}).Count -ne 1){throw 'Plugin marketplace is missing.'}
        if($p.PSObject.Properties['restoreMethod'] -and $p.restoreMethod -notin @('install','account')){throw 'Invalid plugin restore method.'}
        if($p.PSObject.Properties['installPolicy'] -and ($p.installPolicy -notin @('AVAILABLE','INSTALLED_BY_DEFAULT') -or ($p.installPolicy -eq 'INSTALLED_BY_DEFAULT' -and $p.restoreMethod -ne 'account'))){throw 'Invalid plugin install policy.'}
    }
    return $result.ToArray()
}
function Assert-ProfileKitMatchesCheckout($Manifest,[string]$ExtractedRoot) {
    foreach($item in @($Manifest.files|Where-Object{$_.path.StartsWith('kit/',[StringComparison]::OrdinalIgnoreCase)})){
        $relative=[string]$item.path.Substring(4) -replace '/', [IO.Path]::DirectorySeparatorChar
        $archived=[IO.Path]::GetFullPath((Join-Path $ExtractedRoot $relative))
        $trusted=[IO.Path]::GetFullPath((Join-Path $ctx.RepoRoot $relative))
        if(-not (Test-ProfileWithin $archived $ExtractedRoot) -or -not (Test-ProfileWithin $trusted $ctx.RepoRoot)){throw 'Kit archive path escaped its root.'}
        Assert-ProfileNoReparsePath $archived;Assert-ProfileNoReparsePath $trusted
        if(-not (Test-Path -LiteralPath $trusted -PathType Leaf)){throw ('Kit source is missing from trusted checkout: '+$item.path)}
        $text=Get-ProfileTextContent $trusted
        $expectedHash=if($null -ne $text){Get-ProfileTextHash (ConvertTo-ProfilePortableText $text)}else{Get-ProfileHash $trusted}
        if((Get-ProfileHash $archived) -ne $expectedHash){throw ('Kit archive differs from trusted checkout: '+$item.path)}
    }
}
function Assert-ProfileTrustedRelease($Release,[string]$ArchiveHash) {
    $gh=Get-Command gh -ErrorAction SilentlyContinue
    if($null -eq $gh){throw "AUTH REQUIRED: install GitHub CLI and run 'gh auth login' before applying this private release."}
        # Legacy metadata is accepted only for this unchanged GitHub repository identity.
    try { $identityOutput = @(& $gh.Source api 'repos/BladislabKhan/system' 2>&1) }
    catch {
        if ($_.Exception.Message -match '(?i)authenticat|not logged in|login|credential|unauthorized|forbidden') { throw "AUTH REQUIRED: run 'gh auth login', then repeat restore." }
        throw 'Repository identity could not be verified; no profile changes were made.'
    }
    if ($LASTEXITCODE -ne 0) {
        if (($identityOutput -join ' ') -match '(?i)authenticat|not logged in|login|credential|unauthorized|forbidden') { throw "AUTH REQUIRED: run 'gh auth login', then repeat restore." }
        throw 'Repository identity could not be verified; no profile changes were made.'
    }
    try { $identity = $identityOutput -join [Environment]::NewLine | ConvertFrom-Json } catch { throw 'Invalid repository identity response.' }
    if ($identity.id -ne 1438133783 -or $identity.full_name -cne 'BladislabKhan/system') { throw 'Repository identity mismatch; no profile changes were made.' }
    $endpoint='repos/BladislabKhan/system/releases/tags/'+[string]$Release.tag
    $output=@()
    try{$output=@(& $gh.Source api $endpoint 2>&1)}catch{if($_.Exception.Message -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){throw "AUTH REQUIRED: run 'gh auth login', then repeat restore with -ArchivePath and -Apply."};throw 'Release provenance could not be verified; no profile changes were made.'}
    if($LASTEXITCODE -ne 0){$message=($output|ForEach-Object{[string]$_}) -join ' ';if($message -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){throw "AUTH REQUIRED: run 'gh auth login', then repeat restore with -ArchivePath and -Apply."};throw 'Trusted GitHub release metadata could not be read; no profile changes were made.'}
    try{$remote=$output -join [Environment]::NewLine|ConvertFrom-Json}catch{throw 'GitHub release metadata was invalid; no profile changes were made.'}
    if($remote.tag_name -cne [string]$Release.tag){throw 'GitHub release tag does not match archive metadata.'}
    $assets=@($remote.assets|Where-Object{$_.name -ceq [string]$Release.asset})
    if($assets.Count -ne 1 -or [string]$assets[0].digest -notmatch '^sha256:([0-9a-fA-F]{64})$'){throw 'GitHub release asset SHA-256 is missing or ambiguous.'}
    if($Matches[1].ToLowerInvariant() -ne $ArchiveHash.ToLowerInvariant()){throw 'Archive SHA-256 does not match the trusted GitHub release asset.'}
}
function Invoke-ProfilePluginRestore($State,$Data) {
    $cmd=Get-Command codex -ErrorAction SilentlyContinue
    if($null -eq $cmd){throw 'Codex CLI is missing; plugin restoration was not run.'}
    $present=@(Get-ProfilePluginInventory | ForEach-Object { [string]$_.name+'@'+[string]$_.marketplaceName })
    $missing=@($Data.plugins | Where-Object { $present -cnotcontains ([string]$_.id+'@'+[string]$_.marketplace) })
    $accountMissing=@($missing | Where-Object { ($_.PSObject.Properties['restoreMethod'] -and $_.restoreMethod -eq 'account') -or $_.marketplace -in @('openai-bundled','openai-primary-runtime','openai-curated') })
    if($accountMissing.Count){$State.status='account-required';Write-ProfileState $State;throw ('ACCOUNT REQUIRED: expected default/account plugins are not installed and enabled: '+(($accountMissing|ForEach-Object{$_.id+'@'+$_.marketplace}) -join ', ')+'. Sign in or enable them, then rerun restore.')}
    $missingMarkets=@($missing|ForEach-Object marketplace)
    foreach($m in @($Data.marketplaces|Where-Object{$_.type -in @('git','kit') -and $missingMarkets -ccontains $_.name})){
        if(@($State.marketplacesDone|Where-Object{$_ -ceq [string]$m.name}).Count){continue}
        $out=@()
        $source=[string]$m.source
        if($m.type -eq 'kit'){
            $source=Join-Path $ctx.RepoRoot 'integrations/marketplaces/openai-cloudflare'
            $marketManifest=Join-Path $source '.agents/plugins/marketplace.json'
            Assert-ProfileNoReparsePath $marketManifest
            if(-not (Test-Path -LiteralPath $marketManifest -PathType Leaf)){throw 'MISSING trusted Kit Cloudflare marketplace.'}
        }
        try{$out=@(& $cmd.Source plugin marketplace add $source 2>&1)}catch{if($_.Exception.Message -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){$State.status='AUTH REQUIRED';Write-ProfileState $State;throw "AUTH REQUIRED: run 'codex login', then repeat restore with -ArchivePath and -Apply."};$State.status='marketplace-failed';Write-ProfileState $State;throw "Marketplace restore failed for $($m.name); output withheld."}
        if($LASTEXITCODE -ne 0){$msg=($out|%{[string]$_}) -join ' ';if($msg -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){$State.status='AUTH REQUIRED';Write-ProfileState $State;throw "AUTH REQUIRED: run 'codex login', then repeat restore with -ArchivePath and -Apply."};$State.status=if($msg -match '(?i)not found|does not exist|could not resolve|repository.*missing'){'SOURCE MISSING'}else{'marketplace-failed'};Write-ProfileState $State;if($State.status -eq 'SOURCE MISSING'){throw "SOURCE MISSING: marketplace $($m.name) was not available; no credential output was shown."};throw "Marketplace restore failed for $($m.name); output withheld."}
        $State.marketplacesDone=@($State.marketplacesDone)+[string]$m.name;Write-ProfileState $State
    }
    foreach($p in $missing){
        $key=[string]$p.id+'@'+[string]$p.marketplace
        $id=if($p.marketplace){$key}else{[string]$p.id};$out=@()
        try{$out=@(& $cmd.Source plugin add $id --json 2>&1)}catch{if($_.Exception.Message -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){$State.status='AUTH REQUIRED';Write-ProfileState $State;throw "AUTH REQUIRED: run 'codex login', then repeat restore with -ArchivePath and -Apply."};$State.status='plugin-failed';Write-ProfileState $State;throw "Plugin restore failed for $($p.id); output withheld."}
        if($LASTEXITCODE -ne 0){$msg=($out|%{[string]$_}) -join ' ';if($msg -match '(?i)authenticat|not logged in|log in|login|credential|unauthorized|forbidden'){$State.status='AUTH REQUIRED';Write-ProfileState $State;throw "AUTH REQUIRED: run 'codex login', then repeat restore with -ArchivePath and -Apply."};$State.status='plugin-failed';Write-ProfileState $State;throw "Plugin restore failed for $($p.id); output withheld."}
        $State.pluginsDone=@(@($State.pluginsDone)+$key|Select-Object -Unique);Write-ProfileState $State
    }
    $verified=@(Get-ProfilePluginInventory | ForEach-Object { [string]$_.name+'@'+[string]$_.marketplaceName })
    $notInstalled=@($Data.plugins|Where-Object{$verified -cnotcontains ([string]$_.id+'@'+[string]$_.marketplace)})
    if($notInstalled.Count){$State.status='verification-failed';Write-ProfileState $State;throw ('NOT VERIFIED: plugin commands finished but these plugins are not installed and enabled: '+(($notInstalled|ForEach-Object{$_.id+'@'+$_.marketplace}) -join ', '))}
    Write-Host 'Plugins: installed and enabled verified by fresh CLI inventory. Session discovery and external service login: NOT TESTED.'
}
function Assert-ProfilePrerequisites($State,$Data) {
    if(-not $Data.PSObject.Properties['prerequisites']){return}
    foreach($p in @($Data.prerequisites)){
        $skill=Join-Path (Get-ProfileFileRoot ([string]$p.skillRoot)) 'pixel-twin-lab'
        $python=Join-Path $skill '.venv/Scripts/python.exe'
        Assert-ProfileNoReparsePath $python
        $ready=$false
        if(Test-Path -LiteralPath $python -PathType Leaf){
            try{ $output=@(& $python -I -B -c 'import sys, PIL; assert sys.version_info >= (3,10); assert 10 <= int(PIL.__version__.split(chr(46))[0]) < 12' 2>&1);$ready=($LASTEXITCODE -eq 0) }catch{ $ready=$false }
        }
        if(-not $ready){$State.status='prerequisite-required';Write-ProfileState $State;throw ('PREREQUISITE REQUIRED: pixel-twin-lab needs Python 3.10+ and Pillow >=10,<12 in its .venv. Review and run '+(Join-Path $skill 'bootstrap.ps1')+' -Apply, then rerun restore. No dependencies were installed.')}
    }
}
function Get-ProfileRollbackConfigText([string[]]$InputLines,[object[]]$Changes) {
    $lines=New-Object System.Collections.Generic.List[string]
    foreach($line in $InputLines){$lines.Add([string]$line)}
    foreach($index in @($Changes|ForEach-Object index|Sort-Object -Descending)){$lines.RemoveAt([int]$index)}
    foreach($section in @($Changes|Where-Object{$_.sectionCreated}|ForEach-Object section|Select-Object -Unique)){
        for($i=0;$i -lt $lines.Count;$i++){
            if($lines[$i] -match '^\s*\[([^\]]+)\]\s*(?:#.*)?$' -and $Matches[1].Trim() -eq $section){
                $end=$lines.Count
                for($j=$i+1;$j -lt $lines.Count;$j++){if($lines[$j] -match '^\s*\[[^\]]+\]\s*(?:#.*)?$'){$end=$j;break}}
                $content=@();for($j=$i+1;$j -lt $end;$j++){if($lines[$j].Trim() -and $lines[$j] -notmatch '^\s*#'){$content+=,$lines[$j]}}
                if($content.Count -eq 0){for($j=$end-1;$j -ge $i;$j--){$lines.RemoveAt($j)};if($i -gt 0 -and $lines[$i-1] -eq ''){$lines.RemoveAt($i-1)}}
                break
            }
        }
    }
    while($lines.Count -gt 0 -and $lines[$lines.Count-1] -eq ''){$lines.RemoveAt($lines.Count-1)}
    return ($lines.ToArray() -join [Environment]::NewLine)
}
function Invoke-ProfileRollback {
    $path=Get-ProfileStatePath $RollbackId;Assert-ProfileNoReparsePath $path
    if(-not (Test-Path -LiteralPath $path -PathType Leaf)){throw "Profile rollback state is missing: $RollbackId"}
    $s=Get-Content -LiteralPath $path -Raw|ConvertFrom-Json
    if($s.schemaVersion -ne 1 -or $s.rollbackId -ne $RollbackId){throw 'Profile rollback state is invalid.'}
    if($s.status -eq 'rollback-complete'){Write-Host "Rollback already complete: $RollbackId";return}
    if(-not [string]::Equals([IO.Path]::GetFullPath([string]$s.configPath),$ctx.ConfigPath,[StringComparison]::OrdinalIgnoreCase)){throw 'CODEX_HOME changed since restore; refusing rollback.'}
    if($s.PSObject.Properties['targetRoots']){Assert-ProfileStateTargets $s}
    $conflicts=New-Object System.Collections.Generic.List[string];$targets=New-Object System.Collections.Generic.List[object]
    foreach($f in @($s.profileFiles)){
        $base=Get-ProfileFileRoot ([string]$f.root);$rel=[string]$f.relative
        if($f.root -eq 'toolkits' -and $rel -notmatch '^awesome-design-md[/\\].+'){throw 'Invalid rollback toolkit.'}
        if([IO.Path]::IsPathRooted($rel) -or @($rel -split '[\\/]'|?{$_ -in @('','..','.')}).Count){throw 'Unsafe rollback relative path.'}
        $target=[IO.Path]::GetFullPath((Join-Path $base $rel));if(-not (Test-ProfileWithin $target $base)){throw 'Rollback target escapes managed root.'}
        Assert-ProfileNoReparsePath $target
        if(Test-Path -LiteralPath $target -PathType Leaf){if((Get-ProfileHash $target) -ne [string]$f.sha256){$conflicts.Add($target)}else{$targets.Add([pscustomobject]@{path=$target;sha256=$f.sha256})}}
    }
    $removePrefs=New-Object System.Collections.Generic.List[object];$rollbackConfigText=$null;$rollbackConfigHash=$null;$removeCreatedConfig=$false;$restoreConfigBackup=$false;$configBackupPath=$null
    if(@($s.preferenceChanges).Count){
        if(-not (Test-Path -LiteralPath $ctx.ConfigPath -PathType Leaf)){
            if(-not $s.configCreated){$conflicts.Add($ctx.ConfigPath)}
        }else{
            Assert-ProfileNoReparsePath $ctx.ConfigPath;$lines=[IO.File]::ReadAllLines($ctx.ConfigPath);$rollbackConfigHash=Get-ProfileHash $ctx.ConfigPath
            foreach($c in @($s.preferenceChanges)){
                $inside=$false;$hits=New-Object System.Collections.Generic.List[int];$keyExists=$false
                for($i=0;$i -lt $lines.Length;$i++){
                    if($lines[$i] -match '^\s*\[([^\]]+)\]\s*(?:#.*)?$'){$inside=($Matches[1].Trim() -eq $c.section);continue}
                    if($inside -and $lines[$i] -ceq $c.line){$hits.Add($i)}
                    if($inside -and $lines[$i] -match ('^\s*'+[regex]::Escape([string]$c.key)+'\s*=')){$keyExists=$true}
                }
                if($hits.Count -gt 1 -or ($hits.Count -eq 0 -and $keyExists)){$conflicts.Add($ctx.ConfigPath+' ['+$c.section+'.'+$c.key+']')}
                elseif($hits.Count -eq 1){$removePrefs.Add([pscustomobject]@{index=$hits[0];line=$c.line;section=$c.section;key=$c.key;sectionCreated=[bool]$c.sectionCreated})}
            }
            if($removePrefs.Count){
                $configBackupPath=Join-Path (Split-Path -Parent (Get-ProfileStatePath $RollbackId)) 'config.before.toml'
                if($s.configBackupPath -and [string]::Equals([IO.Path]::GetFullPath([string]$s.configBackupPath),[IO.Path]::GetFullPath($configBackupPath),[StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $configBackupPath -PathType Leaf)){
                    Assert-ProfileNoReparsePath $configBackupPath
                    $restoreConfigBackup=((Get-ProfileHash $configBackupPath) -eq [string]$s.configOriginalHash -and $rollbackConfigHash -eq [string]$s.configAppliedHash)
                }
                if(-not $restoreConfigBackup){$rollbackConfigText=Get-ProfileRollbackConfigText $lines $removePrefs.ToArray();if($s.configCreated -and [string]::IsNullOrWhiteSpace($rollbackConfigText)){$removeCreatedConfig=$true}}
            }
        }
    }elseif($s.configCreated -and (Test-Path -LiteralPath $ctx.ConfigPath -PathType Leaf)){
        Assert-ProfileNoReparsePath $ctx.ConfigPath
        if((Get-ProfileHash $ctx.ConfigPath) -eq [string]$s.configCreatedHash){$removeCreatedConfig=$true}else{$conflicts.Add($ctx.ConfigPath)}
    }
    if($s.kitBackupId){
        $kit=Join-Path $ctx.RepoRoot 'scripts/rollback.ps1';$preview=Invoke-ProfileKitScript -Path $kit -Arguments ([string[]]@('-BackupId',[string]$s.kitBackupId))
        if($preview.conflict){$conflicts.Add('Kit managed files')}
    }
    foreach($t in $targets){Write-Host "REMOVE $($t.path)"}
    foreach($p in $removePrefs){Write-Host "REMOVE CONFIG KEY $($p.section).$($p.key)"}
    if($removePrefs.Count -and -not $removeCreatedConfig){if($restoreConfigBackup){Write-Host 'RESTORE CONFIG byte-for-byte from preimage'}else{Write-Host 'UPDATE CONFIG atomically while preserving other settings'}}
    if($s.kitBackupId){Write-Host "ROLLBACK KIT $($s.kitBackupId)"}
    if($conflicts.Count){Write-Warning ('CONFLICT; no rollback changes applied: '+($conflicts -join ', '));if($Apply){throw 'Profile rollback stopped because managed files changed.'};return}
    if(-not $Apply){Write-Host 'Preview only. Re-run with -RollbackId and -Apply to rollback.';return}
    if($s.kitBackupId){$kit=Join-Path $ctx.RepoRoot 'scripts/rollback.ps1';$r=Invoke-ProfileKitScript -Path $kit -Arguments ([string[]]@('-BackupId',[string]$s.kitBackupId,'-Apply'));if($r.conflict){throw 'Kit rollback conflict; profile files were retained.'}}
    foreach($t in $targets){Assert-ProfileNoReparsePath $t.path;if((Get-ProfileHash $t.path) -ne [string]$t.sha256){throw 'Profile file changed during rollback.'};Remove-Item -LiteralPath $t.path -Force}
    if($removeCreatedConfig){
        Assert-ProfileNoReparsePath $ctx.ConfigPath
        $expected=if($rollbackConfigHash){$rollbackConfigHash}else{[string]$s.configCreatedHash}
        if((Get-ProfileHash $ctx.ConfigPath) -ne $expected){throw 'Generated config changed during rollback.'}
        Remove-Item -LiteralPath $ctx.ConfigPath -Force
    } elseif($removePrefs.Count){
        if((Get-ProfileHash $ctx.ConfigPath) -ne $rollbackConfigHash){throw 'Config changed during rollback.'}
        if($restoreConfigBackup){Restore-ProfileAtomicFile -Backup $configBackupPath -Path $ctx.ConfigPath -ExpectedBackupHash ([string]$s.configOriginalHash) -ExpectedCurrentHash $rollbackConfigHash}
        else{Write-ProfileAtomicText -Path $ctx.ConfigPath -Text $rollbackConfigText -ExpectedHash (Get-ProfileTextHash $rollbackConfigText) -ExpectedCurrentHash $rollbackConfigHash}
    }
    $s.status='rollback-complete';Write-ProfileState $s;Write-Host "Profile rollback complete: $RollbackId"
    if(@($s.plugins).Count){Write-Host 'Plugins and marketplaces were not removed. Remove them manually with codex plugin remove and codex plugin marketplace remove if desired.'}
}

if($PSCmdlet.ParameterSetName -eq 'Rollback'){Invoke-ProfileRollback;return}
$archive=Get-ProfileFullPath $ArchivePath;Assert-ProfileNoReparsePath $archive
if(-not (Test-Path -LiteralPath $archive -PathType Leaf)){throw 'Profile archive was not found.'}
$manifest=Assert-ProfileArchiveManifest $archive;$archiveHash=Get-ProfileHash $archive
$archiveStream=[IO.File]::OpenRead($archive)
try{
    $archiveZip=New-Object IO.Compression.ZipArchive($archiveStream,[IO.Compression.ZipArchiveMode]::Read,$false)
    try{
        $profileEntry=$archiveZip.GetEntry('profile/profile.json')
        if($null -eq $profileEntry -or [int64]$profileEntry.Length -gt 4194304){throw 'Profile metadata is missing or too large.'}
        $profileReader=New-Object IO.StreamReader($profileEntry.Open(),[Text.Encoding]::UTF8)
        try{$archiveData=$profileReader.ReadToEnd()|ConvertFrom-Json}finally{$profileReader.Dispose()}
    }finally{$archiveZip.Dispose()}
}finally{$archiveStream.Dispose()}
if($archiveData.schemaVersion -ne 1 -or $archiveData.release.owner -cne 'BladislabKhan' -or $archiveData.release.repository -cnotin @('codex-kit','system') -or [string]$archiveData.release.tag -cnotmatch '^profile-\d{8}(?:-v[1-9]\d*)?$' -or $archiveData.release.asset -cne 'codex-kit-profile.zip'){throw 'Profile release provenance metadata is invalid.'}
if($Apply){Assert-ProfileTrustedRelease $archiveData.release $archiveHash}
$stateRoot=Join-Path $ctx.StateRoot 'profile-restores'
$existing=$null
if($Apply -and (Test-Path -LiteralPath $stateRoot -PathType Container)){
    foreach($stateFile in Get-ChildItem -LiteralPath $stateRoot -Filter state.json -File -Recurse){
        Assert-ProfileNoReparsePath $stateFile.FullName
        try{$completed=Get-Content -LiteralPath $stateFile.FullName -Raw|ConvertFrom-Json}catch{continue}
        if($completed.archiveSha256 -eq $archiveHash -and $completed.status -ne 'rollback-complete'){Assert-ProfileStateTargets $completed;$existing=$completed;break}
    }
}
$stage=Join-Path ([IO.Path]::GetTempPath()) ('CodexKitRestore-'+[guid]::NewGuid().ToString('N'));$extract=Join-Path $stage 'extracted'
Assert-ProfileNoReparsePath $stage
try{
    New-Item -ItemType Directory -Path $stage -Force|Out-Null
    Expand-ProfileArchiveSafe $archive $extract $manifest
    $kitRoot=Join-Path $extract 'kit';$kitInstall=Join-Path $ctx.RepoRoot 'scripts/install.ps1'
    if(-not (Test-Path -LiteralPath $kitInstall -PathType Leaf) -or -not (Test-Path -LiteralPath (Join-Path $kitRoot 'scripts/lib/Kit.Common.ps1') -PathType Leaf)){throw 'Trusted checkout or archive is missing required Kit files. Legacy archives require their matching trusted tagged checkout; cross-version Kit sources are not interchangeable.'}
    Assert-ProfileKitMatchesCheckout $manifest $kitRoot
    $data=$archiveData
    Write-Host ('Target profile: '+$ctx.Profile+'; CODEX_HOME: '+$ctx.CodexHome)
    $dest=@(Get-ProfileDestinations $extract $data);$pref=Get-ProfilePreferencePlan $ctx.ConfigPath @($data.preferences)
    $conf=@()
    foreach($d in $dest){Assert-ProfileNoReparsePath $d.target;if((Test-Path -LiteralPath $d.target -PathType Leaf) -and (Get-ProfileHash $d.target) -ne $d.sha256){$conf+=$d.target}}
    if($pref.changes.Count -and (Test-Path -LiteralPath $ctx.ConfigPath -PathType Leaf)){Assert-ProfileNoReparsePath $ctx.ConfigPath}
    if($conf.Count){foreach($c in $conf){Write-Warning "CONFLICT $c :: existing file differs"};throw 'Profile restore stopped before changes.'}
    $kitPreview=Invoke-ProfileKitScript -Path $kitInstall -Arguments ([string[]]@())
    if($kitPreview.conflict){throw 'Kit install preview found conflicts; no changes were made.'}
    $pluginIds=@($data.plugins|ForEach-Object{if($_.marketplace){$_.id+'@'+$_.marketplace}else{$_.id}})
    $marketLabels=@($data.marketplaces|ForEach-Object{if($_.type -eq 'git'){$u=$null;[void][Uri]::TryCreate([string]$_.source,[UriKind]::Absolute,[ref]$u);$_.name+' ('+$u.Host+')'}else{$_.name+' ('+$_.type+')'}})
    Write-Host "Restore plan: $($dest.Count) profile files; Kit install preview passed."
    Write-Host ('Enabled plugin IDs: '+($pluginIds -join ', '))
    Write-Host ('Marketplace sources: '+($marketLabels -join ', '))
    # Preflight probes never consult or write the advisory environment cache.
    $pluginCheck=Get-EnvironmentComponent $ctx 'plugins'
    Write-Host ('Readiness plugins: '+$pluginCheck.status+'; '+$pluginCheck.action)
    foreach($p in @($data.plugins)){
        $id=[string]$p.id+'@'+[string]$p.marketplace
        $current=@($pluginCheck.details|Where-Object{$_.id -ceq $id -and $_.installed -and $_.enabled})
        $action=if($current.Count){'REUSE installed and enabled'}elseif($pluginCheck.status -eq 'NOT TESTED'){'NOT TESTED: inventory unavailable; verify before restore'}elseif(($p.PSObject.Properties['restoreMethod'] -and $p.restoreMethod -eq 'account') -or $p.marketplace -in @('openai-bundled','openai-primary-runtime','openai-curated')){'LOGIN/ENABLE REQUIRED; never force-install'}else{'INSTALL only with explicit full-restore request and -Apply'}
        Write-Host ($id+': '+$action)
    }
    foreach($component in @('core','pixel-twin-lab','awesome-design-md')){
        if($component -ne 'core' -and -not @($data.skills|Where-Object{$_.name -ceq $component}).Count){continue}
        $check=Get-EnvironmentComponent $ctx $component
        Write-Host ('Readiness '+$component+': '+$check.status+'; '+$check.action)
    }
    Write-Host 'Order: reviewed rules/roles/Skills and toolkit files; separately authorized runtime prerequisites; installable plugins; actual final-state verification. Session tools, service login and hook events: NOT TESTED.'
    if($data.PSObject.Properties['prerequisites'] -and @($data.prerequisites).Count){Write-Host 'Prerequisite: pixel-twin-lab requires its local Python 3.10+ environment with Pillow >=10,<12. Restore never installs dependencies.'}
    if(-not $Apply){Write-Host 'Release provenance will be verified against GitHub asset SHA-256 before apply.'}
    if(-not $Apply){Write-Host 'Preview only. Re-run with -ArchivePath and -Apply to apply.';return}
    if($existing){$s=$existing}else{$s=[pscustomobject]@{schemaVersion=1;rollbackId=[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmssfff');archiveSha256=$archiveHash;status='in-progress';createdAtUtc=[DateTime]::UtcNow.ToString('o');kitBackupId=$null;configPath=$ctx.ConfigPath;configCreated=$false;configCreatedHash=$null;configBackupPath=$null;configOriginalHash=$null;configAppliedHash=$null;profileFiles=@();preferenceChanges=@();plugins=@();marketplaces=@();pluginsDone=@();marketplacesDone=@()}}
    if(-not $s.PSObject.Properties['targetRoots']){$s|Add-Member -NotePropertyName targetRoots -NotePropertyValue ([pscustomobject]@{Profile=$ctx.Profile;CodexHome=$ctx.CodexHome;AgentsSkills=$ctx.AgentsSkills;CodexSkills=$ctx.CodexSkills})}
    $s.status='in-progress'
    if(-not $s.kitBackupId){
        $applied=Invoke-ProfileKitScript -Path $kitInstall -Arguments ([string[]]@('-Apply'))
        if($applied.conflict){throw 'Kit install reported conflicts.'}
        if($applied.text -notmatch 'Backup ID:\s*(\d{8}-\d{9})'){throw 'Kit install completed without a recoverable backup ID.'}
        $s.kitBackupId=$Matches[1];Write-ProfileState $s
    }
    foreach($d in $dest){
        if(Test-Path -LiteralPath $d.target -PathType Leaf){continue}
        $tracked=@($s.profileFiles|Where-Object{$_.root -ceq $d.root -and $_.relative -ceq $d.relative})
        if($tracked.Count -eq 0){$s.profileFiles=@($s.profileFiles)+[pscustomobject]@{root=$d.root;relative=$d.relative;sha256=$d.sha256};Write-ProfileState $s}
        Copy-ProfileAtomicFile -Source $d.source -Target $d.target -ExpectedHash $d.sha256
    }
    if($pref.changes.Count){
        $configWasMissing = -not (Test-Path -LiteralPath $ctx.ConfigPath -PathType Leaf)
        $s.preferenceChanges=@($pref.changes);$s.configCreated=$configWasMissing
        $s.configOriginalHash=if($configWasMissing){$null}else{Get-ProfileHash $ctx.ConfigPath}
        $s.configAppliedHash=Get-ProfileTextHash $pref.text
        $s.configCreatedHash=if($configWasMissing){$s.configAppliedHash}else{$null}
        if(-not $configWasMissing){
            $stateFolder=Split-Path -Parent (Get-ProfileStatePath ([string]$s.rollbackId))
            $backupPath=Join-Path $stateFolder 'config.before.toml'
            Assert-ProfileNoReparsePath $stateFolder;Assert-ProfileNoReparsePath $backupPath
            if(Test-Path -LiteralPath $backupPath -PathType Leaf){if((Get-ProfileHash $backupPath) -ne $s.configOriginalHash){throw 'Saved config preimage differs; refusing to continue.'}}
            else{Copy-Item -LiteralPath $ctx.ConfigPath -Destination $backupPath;if((Get-ProfileHash $backupPath) -ne $s.configOriginalHash){throw 'Config preimage hash mismatch.'}}
            $s.configBackupPath=$backupPath
        }
        Write-ProfileState $s
        Write-ProfileAtomicText -Path $ctx.ConfigPath -Text $pref.text -ExpectedHash $s.configAppliedHash -ExpectedCurrentHash $s.configOriginalHash -ExpectMissing:$configWasMissing
    }
    $s.plugins=@($data.plugins);$s.marketplaces=@($data.marketplaces);Write-ProfileState $s
    Assert-ProfilePrerequisites $s $data
    Invoke-ProfilePluginRestore $s $data
    foreach($d in $dest){if((Get-ProfileHash $d.target) -ne $d.sha256){$s.status='verification-failed';Write-ProfileState $s;throw 'NOT VERIFIED: profile files changed during restore.'}}
    $verifiedPrefs=Get-ProfilePreferencePlan $ctx.ConfigPath @($data.preferences)
    $verifiedKit=Invoke-ProfileKitScript -Path $kitInstall -Arguments ([string[]]@())
    if($verifiedPrefs.changes.Count -or $verifiedKit.conflict -or $verifiedKit.text -match '(?im)^\s*(CREATE|REPLACE|APPEND|CONFLICT)\s'){$s.status='verification-failed';Write-ProfileState $s;throw 'NOT VERIFIED: Kit files or preferences do not match the restore plan.'}
    $s.status='complete';Write-ProfileState $s
    Write-Host "Profile restore complete. RollbackId: $($s.rollbackId)"
    Write-Host 'Profile rollback will not remove plugins or marketplaces.'
}finally{
    if(Test-Path -LiteralPath $stage -PathType Container){Assert-ProfileNoReparsePath $stage;Remove-Item -LiteralPath $stage -Recurse -Force}
}
