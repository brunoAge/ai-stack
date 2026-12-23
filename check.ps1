# Native Windows check for ai-stack. PowerShell only: no bash, no WSL.
# Mirrors the Cursor-facing checks of check.sh and the installed HOME layout.
# Skills are required in CursorHome\skills, the folder install.ps1 writes.
# AgentsHome\skills is the old shared folder: checked only when it already exists.
# When that folder exists, the five shared SKILL.md files there must match the repo.
# The RTK hook is required when rtk is on the PATH, which is when install.ps1 adds it.
# The pass count depends on rtk being on the PATH and on AgentsHome\skills already existing.
# Scratch also edits a Matt skill: the dry run must name it, -Yes must keep the
# first .bak, and a second edit must survive in a timestamped .bak.
# Scratch compares only update-stack\SKILL.md; HOME compares the five shared skills.
# Ponytail and the Matt marker are existence-only. Manifest must contain cursor
# on the tools line.
# Dry-run asserts read install.ps1 stdout; Write-Log writes those lines there.
# Does not modify check.sh. Exit 0 when every required check passes.
#
#   powershell -ExecutionPolicy Bypass -File .\check.ps1

[CmdletBinding()]
param(
  [string]$CursorHome = '',
  [string]$AgentsHome = ''
)

$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $CursorHome) { $CursorHome = Join-Path $env:USERPROFILE '.cursor' }
if (-not $AgentsHome) { $AgentsHome = Join-Path $env:USERPROFILE '.agents' }

$Pass = 0
$Fail = 0
$Skip = 0

function Write-Result([string]$Status, [string]$Name, [string]$Detail) {
  Write-Output ("{0}  {1}  {2}" -f $Status, $Name, $Detail)
}

function Assert-Check([string]$Name, [bool]$Ok, [string]$Detail) {
  if ($Ok) {
    $script:Pass++
    Write-Result 'PASS' $Name $Detail
  } else {
    $script:Fail++
    Write-Result 'FAIL' $Name $Detail
  }
}

function Skip-Check([string]$Name, [string]$Detail) {
  $script:Skip++
  Write-Result 'SKIP' $Name $Detail
}

function Test-SameBytes([string]$Left, [string]$Right) {
  if (-not (Test-Path -LiteralPath $Left) -or -not (Test-Path -LiteralPath $Right)) { return $false }
  $a = [IO.File]::ReadAllBytes($Left)
  $b = [IO.File]::ReadAllBytes($Right)
  if ($a.Length -ne $b.Length) { return $false }
  for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }
  return $true
}

function Test-RtkHook([string]$HooksPath) {
  if (-not (Test-Path -LiteralPath $HooksPath)) { return $false }
  try {
    $json = [IO.File]::ReadAllText($HooksPath) | ConvertFrom-Json
  } catch {
    return $false
  }
  $entries = @($json.hooks.preToolUse)
  foreach ($entry in $entries) {
    if ($entry.command -eq 'rtk hook cursor' -and $entry.matcher -eq 'Shell') { return $true }
  }
  return $false
}

Write-Output '==> repo structure'
$required = @(
  'install.sh',
  'install.ps1',
  'check.sh',
  'README.md',
  'bootstrap\cursor\hooks.json',
  'bootstrap\cursor\rules\workflow-preferences.mdc',
  'bootstrap\cursor\rules\model-budget.mdc',
  'bootstrap\shared\skills\update-stack\SKILL.md',
  'bootstrap\shared\skills\troglodita\SKILL.md',
  'bootstrap\shared\skills\new-docs-repo\SKILL.md',
  'bootstrap\shared\skills\update-docs-repo\SKILL.md',
  'bootstrap\shared\skills\release-template\SKILL.md'
)
foreach ($rel in $required) {
  $path = Join-Path $Repo $rel
  Assert-Check "repo:$rel" (Test-Path -LiteralPath $path) $path
}

$personal = @('abbreviaturas', 'pt-br', 'horarios', 'shell-zsh', 'sudo-pkexec')
foreach ($name in $personal) {
  $path = Join-Path $Repo "bootstrap\shared\rules\$name.md"
  Assert-Check "repo:personal:$name" (Test-Path -LiteralPath $path) $path
}

$hooksRepo = Join-Path $Repo 'bootstrap\cursor\hooks.json'
$repoHookOk = $false
try {
  $hooksJson = Get-Content -LiteralPath $hooksRepo -Raw | ConvertFrom-Json
  $repoHookOk = ($hooksJson.version -eq 1) -and (@($hooksJson.hooks.preToolUse).Count -eq 1) -and ($hooksJson.hooks.preToolUse[0].command -eq 'rtk hook cursor') -and ($hooksJson.hooks.preToolUse[0].matcher -eq 'Shell')
} catch {
  $repoHookOk = $false
}
Assert-Check 'repo:cursor-hooks' $repoHookOk 'bootstrap/cursor/hooks.json is the RTK hook a fresh install writes'

foreach ($file in @('AGENTS.md', 'CONTEXT.md', 'README.md')) {
  $tmpl = Join-Path $Repo "templates\docs-repo\$file.tmpl"
  if (-not (Test-Path -LiteralPath $tmpl)) {
    Assert-Check "repo:markers:$file" $false "missing $tmpl"
    continue
  }
  $text = Get-Content -LiteralPath $tmpl -Raw
  foreach ($marker in @('ORG_INI', 'ORG_FIM', 'TIME_INI', 'TIME_FIM')) {
    $open = ([regex]::Matches($text, "<!-- $marker")).Count
    $exact = $text -match "(?m)^<!-- $marker -->\r?$"
    Assert-Check "repo:markers:${file}:${marker}" (($open -eq 1) -and $exact) "marker $marker once in $file.tmpl"
  }
}

$jinja = Join-Path $Repo 'templates\docs-repo\bootstrap\README.md.jinja'
$tmplReadme = Join-Path $Repo 'templates\docs-repo\bootstrap\README.md.tmpl'
if ((Test-Path -LiteralPath $jinja) -and (Test-Path -LiteralPath $tmplReadme)) {
  $a = @(Get-Content -LiteralPath $jinja | Select-Object -Skip 1)
  $b = @(Get-Content -LiteralPath $tmplReadme | Select-Object -Skip 1)
  Assert-Check 'repo:readme-twins' (($a -join "`n") -eq ($b -join "`n")) 'bootstrap README jinja and tmpl match after the first line'
} else {
  Assert-Check 'repo:readme-twins' $false 'missing bootstrap README twin'
}

foreach ($copier in @('copier.yml', 'templates\docs-repo\copier.yml')) {
  $path = Join-Path $Repo $copier
  $text = if (Test-Path -LiteralPath $path) { Get-Content -LiteralPath $path -Raw } else { '' }
  foreach ($name in @('abbreviaturas', 'pt-br', 'horarios', 'shell-zsh', 'sudo-pkexec', 'model-budget')) {
    $rule = if ($name -eq 'model-budget') { 'cursor/rules/model-budget.mdc' } else { "shared/rules/$name.md" }
    $needle = "'personal-rules' in drop %}bootstrap/$rule{% endif %}"
    Assert-Check "repo:drop:${copier}:${name}" ($text.Contains($needle)) $needle
  }
}

Write-Output '==> install.ps1 scratch'
$scratch = Join-Path $env:TEMP ('ai-stack-check-' + [guid]::NewGuid().ToString('N'))
$scratchCursor = Join-Path $scratch 'cursor'
$scratchAgents = Join-Path $scratch 'agents'
New-Item -ItemType Directory -Path $scratchCursor, $scratchAgents | Out-Null
try {
  $dry = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -DryRun -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  $dryExit = $LASTEXITCODE
  $scratchEmpty = -not (Test-Path -LiteralPath (Join-Path $scratchCursor 'rules\workflow-preferences.mdc'))
  Assert-Check 'scratch:dry-run-exit' ($dryExit -eq 0) "exit $dryExit"
  Assert-Check 'scratch:dry-run-no-write' $scratchEmpty 'dry run wrote no Cursor rule'
  Assert-Check 'scratch:dry-run-mentions-rule' ($dry -match 'would install .*workflow-preferences\.mdc') 'dry run names workflow-preferences.mdc'

  $real = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -Yes -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  $realExit = $LASTEXITCODE
  Assert-Check 'scratch:install-exit' ($realExit -eq 0) "exit $realExit"
  Assert-Check 'scratch:workflow' (Test-SameBytes (Join-Path $Repo 'bootstrap\cursor\rules\workflow-preferences.mdc') (Join-Path $scratchCursor 'rules\workflow-preferences.mdc')) 'fresh home got workflow-preferences.mdc'
  Assert-Check 'scratch:update-stack' (Test-SameBytes (Join-Path $Repo 'bootstrap\shared\skills\update-stack\SKILL.md') (Join-Path $scratchCursor 'skills\update-stack\SKILL.md')) 'fresh home got update-stack in cursor skills'
  Assert-Check 'scratch:no-agents-skills' (-not (Test-Path -LiteralPath (Join-Path $scratchAgents 'skills'))) 'fresh install did not create agents/skills'
  Assert-Check 'scratch:no-personal' (-not (Test-Path -LiteralPath (Join-Path $scratchCursor 'rules\abbreviaturas.mdc'))) 'personal rules stay out without -PersonalRules'
  Assert-Check 'scratch:ponytail' (Test-Path -LiteralPath (Join-Path $scratchCursor 'rules\ponytail.mdc')) 'Ponytail rule installed'
  Assert-Check 'scratch:matt' (Test-Path -LiteralPath (Join-Path $scratchCursor 'skills\setup-matt-pocock-skills\SKILL.md')) 'Matt skills installed'
  Assert-Check 'scratch:manifest' (Test-Path -LiteralPath (Join-Path $scratchAgents '.ai-stack-manifest')) 'manifest created'
  $rtkOnPath = [bool](Get-Command rtk -ErrorAction SilentlyContinue)
  $scratchHooks = Join-Path $scratchCursor 'hooks.json'
  if ($rtkOnPath) {
    Assert-Check 'scratch:rtk-hook' (Test-RtkHook $scratchHooks) 'fresh install added rtk hook cursor'
  } else {
    Assert-Check 'scratch:no-hooks' (-not (Test-Path -LiteralPath $scratchHooks)) 'no RTK hook without rtk on the PATH'
  }

  $again = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -Yes -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  Assert-Check 'scratch:idempotent' (($LASTEXITCODE -eq 0) -and ($again -match '(?m)^copied=0\s*$')) 'second install copied nothing'

  $mattSkill = Join-Path $scratchCursor 'skills\tdd\SKILL.md'
  $mattBak = "$mattSkill.bak"
  $pinBytes = [IO.File]::ReadAllBytes($mattSkill)
  [IO.File]::WriteAllBytes($mattSkill, $pinBytes + [Text.Encoding]::UTF8.GetBytes("scratch edit`n"))
  $editedBytes = [IO.File]::ReadAllBytes($mattSkill)
  $dryEdit = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -DryRun -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  $dryNamed = ($LASTEXITCODE -eq 0) -and ($dryEdit -match 'would overwrite .*skills\\tdd\\SKILL\.md')
  $stillEdited = $false
  if (Test-Path -LiteralPath $mattSkill) {
    $nowBytes = [IO.File]::ReadAllBytes($mattSkill)
    $stillEdited = ($nowBytes.Length -eq $editedBytes.Length)
    if ($stillEdited) {
      for ($i = 0; $i -lt $nowBytes.Length; $i++) { if ($nowBytes[$i] -ne $editedBytes[$i]) { $stillEdited = $false; break } }
    }
  }
  Assert-Check 'scratch:dry-run-edited-matt' ($dryNamed -and $stillEdited) 'dry run names the edited Matt skill and writes nothing'
  $null = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -Yes -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  $bakOk = $false
  if (($LASTEXITCODE -eq 0) -and (Test-Path -LiteralPath $mattBak)) {
    $bakBytes = [IO.File]::ReadAllBytes($mattBak)
    $bakOk = ($bakBytes.Length -eq $editedBytes.Length)
    if ($bakOk) {
      for ($i = 0; $i -lt $bakBytes.Length; $i++) { if ($bakBytes[$i] -ne $editedBytes[$i]) { $bakOk = $false; break } }
    }
  }
  Assert-Check 'scratch:matt-bak' $bakOk 'edited Matt skill left its .bak'

  [IO.File]::WriteAllBytes($mattSkill, $pinBytes + [Text.Encoding]::UTF8.GetBytes("second edit`n"))
  $secondBytes = [IO.File]::ReadAllBytes($mattSkill)
  $null = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Repo 'install.ps1') -Yes -Tools cursor -CursorHome $scratchCursor -AgentsHome $scratchAgents 2>&1 | Out-String
  $secondOk = $false
  if ($LASTEXITCODE -eq 0) {
    $stampBaks = @(Get-ChildItem -LiteralPath (Split-Path -Parent $mattSkill) -File | Where-Object { $_.Name -match '^SKILL\.md\.\d+\.bak$' })
    foreach ($stampBak in $stampBaks) {
      $stampBytes = [IO.File]::ReadAllBytes($stampBak.FullName)
      if ($stampBytes.Length -ne $secondBytes.Length) { continue }
      $same = $true
      for ($i = 0; $i -lt $stampBytes.Length; $i++) { if ($stampBytes[$i] -ne $secondBytes[$i]) { $same = $false; break } }
      if ($same) { $secondOk = $true; break }
    }
  }
  Assert-Check 'scratch:matt-second-bak' $secondOk 'second Matt edit survived in a timestamped .bak'
} finally {
  if (Test-Path -LiteralPath $scratch) { Remove-Item -LiteralPath $scratch -Recurse -Force }
}

Write-Output '==> installed HOME'
$homeHooks = Join-Path $CursorHome 'hooks.json'
if (Get-Command rtk -ErrorAction SilentlyContinue) {
  Assert-Check 'home:rtk-hook' (Test-RtkHook $homeHooks) "$homeHooks has rtk hook cursor / Shell"
} else {
  Skip-Check 'home:rtk-hook' 'rtk is not on the PATH, so install.ps1 does not add the hook'
}

$homeRule = Join-Path $CursorHome 'rules\workflow-preferences.mdc'
Assert-Check 'home:workflow' (Test-SameBytes (Join-Path $Repo 'bootstrap\cursor\rules\workflow-preferences.mdc') $homeRule) $homeRule

$homePonytail = Join-Path $CursorHome 'rules\ponytail.mdc'
Assert-Check 'home:ponytail' (Test-Path -LiteralPath $homePonytail) $homePonytail

$cursorSkills = Join-Path $CursorHome 'skills'
$agentsSkills = Join-Path $AgentsHome 'skills'
Assert-Check 'home:cursor-skills-dir' (Test-Path -LiteralPath $cursorSkills) $cursorSkills
$agentsSkillsPresent = Test-Path -LiteralPath $agentsSkills
if ($agentsSkillsPresent) {
  Assert-Check 'home:agents-skills-dir' $true $agentsSkills
} else {
  Skip-Check 'home:agents-skills-dir' 'install.ps1 does not create AgentsHome\skills'
}

foreach ($skill in @('update-stack', 'troglodita', 'new-docs-repo', 'update-docs-repo', 'release-template')) {
  $src = Join-Path $Repo "bootstrap\shared\skills\$skill\SKILL.md"
  $cursorSkill = Join-Path $cursorSkills "$skill\SKILL.md"
  $agentsSkill = Join-Path $agentsSkills "$skill\SKILL.md"
  Assert-Check "home:cursor-skill:$skill" (Test-SameBytes $src $cursorSkill) $cursorSkill
  if ($agentsSkillsPresent) {
    Assert-Check "home:agents-skill:$skill" (Test-SameBytes $src $agentsSkill) $agentsSkill
  }
}

Assert-Check 'home:matt' (Test-Path -LiteralPath (Join-Path $cursorSkills 'setup-matt-pocock-skills\SKILL.md')) 'Matt marker in cursor skills'

$manifest = Join-Path $AgentsHome '.ai-stack-manifest'
$manifestPresent = Test-Path -LiteralPath $manifest
Assert-Check 'home:manifest' $manifestPresent $manifest
$manifestText = if ($manifestPresent) { [IO.File]::ReadAllText($manifest) } else { '' }
Assert-Check 'home:manifest-tools' ($manifestPresent -and ($manifestText -match '(?m)^tools (.* )?cursor( .*)?\s*$')) 'manifest records cursor on the tools line'
Assert-Check 'home:manifest-at' ($manifestPresent -and ($manifestText -match '(?m)^at ')) 'manifest records the repo commit'

Write-Output '==> not portable without bash'
Skip-Check 'bash:syntax' 'check.sh runs bash -n on install.sh and check.sh'
Skip-Check 'bash:shellcheck' 'check.sh runs shellcheck when installed'
Skip-Check 'bash:install-sh' 'check.sh sources install.sh and tests Claude Code, Kiro, uninstall, jq hook merge, and remote installer stubs'
Skip-Check 'bash:check-sh' 'the original check.sh itself was not executed'

Write-Output '--- summary ---'
Write-Output ("pass=$Pass fail=$Fail skip=$Skip")
if ($Fail -gt 0) { exit 1 }
exit 0
