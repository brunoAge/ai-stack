# Native Windows installer for the Cursor part of ai-stack.
# PowerShell only: no bash, no WSL. Copies the same Cursor files install.sh would,
# keeps an existing RTK (does not download the Linux pin), adds the Cursor RTK hook
# when rtk is on the PATH, and writes the manifest. Skills go to CursorHome\skills.
# A fresh install does not create AgentsHome\skills. If CursorHome\skills is a
# reparse point (junction or directory symlink), this script writes through it.
# Safe to re-run: identical files are left alone; a differing file is overwritten
# only with -Yes. The first overwrite keeps the previous bytes in <file>.bak.
# If that .bak already exists and differs from the current file, the current
# bytes go to <file>.<timestamp>.bak. The same save runs before a stale removal.
# Known limitations (documented, not changed here):
# - A re-run still downloads Ponytail and clones Matt's repo, so it needs the network.
# - Dry-run reports copied=0: planned copies are logged, not counted.
# - Pins come from PONYTAIL_URL and MATT_SKILLS in install.sh.
# - A manifest whose from lines name another repo stops the run before any write.
# - Stale Matt files are removed only when the manifest records them. A linked skill folder is skipped.
# - Missing rtk leaves the hook out and the run can still exit 0.
# - hooks.json that is a reparse point is skipped with a warning; the run can exit 0.
# - A hooks.json this script creates, and a merge that adds the RTK hook, are not
#   recorded in the manifest. There is no uninstall.
# - A Ponytail download failure, a missing git, or a failed Matt clone/checkout
#   continues the rest of the install and exits 1 at the end, on a dry run and
#   on -Yes. A missing git skips the Matt clone and leaves the manifest without
#   the at and tools lines.
# - Personal rules, including shell-zsh and sudo-pkexec, are copied only with
#   -PersonalRules; the list is the same as PERSONAL_RULES in install.sh.
#
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor -PersonalRules

[CmdletBinding()]
param(
  [switch]$DryRun,
  [switch]$Yes,
  [switch]$PersonalRules,
  [string]$Tools = '',
  [string]$CursorHome = '',
  [string]$AgentsHome = '',
  [string]$PonytailUrl = ''
)

$ErrorActionPreference = 'Stop'
$Repo = Split-Path -Parent $MyInvocation.MyCommand.Path
$Stack = Join-Path $Repo 'bootstrap'
if (-not $CursorHome) { $CursorHome = Join-Path $env:USERPROFILE '.cursor' }
if (-not $AgentsHome) { $AgentsHome = Join-Path $env:USERPROFILE '.agents' }

function Read-InstallShAssignment([string]$Name) {
  $path = Join-Path $Repo 'install.sh'
  foreach ($line in [IO.File]::ReadAllLines($path)) {
    if ($line -like "$Name=*") { return $line.Substring($Name.Length + 1) }
  }
  throw "missing $Name in install.sh"
}
if (-not $PonytailUrl) { $PonytailUrl = Read-InstallShAssignment 'PONYTAIL_URL' }
$MattSkills = Read-InstallShAssignment 'MATT_SKILLS'
$MattPin = ($MattSkills -split '@')[-1]
if (-not $MattPin) { throw 'MATT_SKILLS in install.sh has no commit' }
$PersonalRuleNames = @('abbreviaturas', 'pt-br', 'horarios', 'shell-zsh', 'sudo-pkexec', 'model-budget')
$CursorOnly = @('workflow-preferences', 'model-budget')
$ManifestPath = Join-Path $AgentsHome '.ai-stack-manifest'
$Failed = @()
# Windows PowerShell 5.1 keeps $Failed += inside a function local to that function.
function Add-Failure([string]$Message) { $script:Failed += $Message }
$Copied = New-Object System.Collections.Generic.List[string]
$Skipped = New-Object System.Collections.Generic.List[string]

function Write-Log([string]$Message) { [Console]::Out.WriteLine("==> $Message") }
function Write-WarnLine([string]$Message) { [Console]::Out.WriteLine("WARN: $Message") }

function Get-ManifestLines {
  if (-not (Test-Path -LiteralPath $ManifestPath)) { return @() }
  return @([IO.File]::ReadAllLines($ManifestPath))
}

function Test-ManifestHas([string]$Line) {
  return (Get-ManifestLines) -contains $Line
}

function Add-ManifestLine([string]$Line) {
  if ($DryRun) { return }
  if (-not (Test-Path -LiteralPath $AgentsHome)) { New-Item -ItemType Directory -Path $AgentsHome | Out-Null }
  if (-not (Test-Path -LiteralPath $ManifestPath)) { New-Item -ItemType File -Path $ManifestPath | Out-Null }
  if (-not (Test-ManifestHas $Line)) { Add-Content -LiteralPath $ManifestPath -Value $Line -Encoding utf8 }
}

function Test-SameBytes([string]$Left, [string]$Right) {
  if (-not (Test-Path -LiteralPath $Left) -or -not (Test-Path -LiteralPath $Right)) { return $false }
  $a = [IO.File]::ReadAllBytes($Left)
  $b = [IO.File]::ReadAllBytes($Right)
  if ($a.Length -ne $b.Length) { return $false }
  for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { return $false } }
  return $true
}

function Save-Previous([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $bak = "$Path.bak"
  if (-not (Test-Path -LiteralPath $bak)) {
    Copy-Item -LiteralPath $Path -Destination $bak -Force
    return
  }
  if (-not (Test-SameBytes $bak $Path)) {
    $stamp = Get-Date -Format 'yyyyMMddHHmmssfff'
    Copy-Item -LiteralPath $Path -Destination "$Path.$stamp.bak" -Force
  }
}

function Copy-StackFile([string]$Src, [string]$Dst) {
  if (-not (Test-Path -LiteralPath $Src)) { throw "missing source $Src" }
  if ((Test-Path -LiteralPath $Dst) -and (Test-SameBytes $Src $Dst)) {
    Write-Log "unchanged $Dst"
    $Skipped.Add($Dst) | Out-Null
    if (-not $DryRun) {
      Add-ManifestLine "file $Dst"
      Add-ManifestLine ("from $Dst`t$Repo")
    }
    return
  }
  if ((Test-Path -LiteralPath $Dst) -and -not $Yes -and -not $DryRun) {
    Write-WarnLine "kept ${Dst}: it differs; re-run with -Yes to overwrite (old file kept as .bak)"
    $Skipped.Add($Dst) | Out-Null
    return
  }
  if ($DryRun) {
    if (Test-Path -LiteralPath $Dst) { Write-Log "would overwrite $Dst" } else { Write-Log "would install $Dst" }
    return
  }
  $dir = Split-Path -Parent $Dst
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
  if (Test-Path -LiteralPath $Dst) { Save-Previous $Dst }
  [IO.File]::WriteAllBytes($Dst, [IO.File]::ReadAllBytes($Src))
  Add-ManifestLine "file $Dst"
  Add-ManifestLine ("from $Dst`t$Repo")
  Write-Log "installed $Dst"
  $Copied.Add($Dst) | Out-Null
}

function Get-ChosenTools {
  if ($Tools) {
    return @($Tools.Split(',') | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ })
  }
  $line = Get-ManifestLines | Where-Object { $_ -like 'tools *' } | Select-Object -First 1
  if ($line) { return @($line.Substring(6).Split(' ') | Where-Object { $_ }) }
  throw 'no tool chosen: pass -Tools cursor (this Windows installer configures Cursor only)'
}

function Get-SkillsRoot {
  $skills = Join-Path $CursorHome 'skills'
  if (Test-Path -LiteralPath $skills) {
    $item = Get-Item -LiteralPath $skills
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      Write-Log "skills folder is a link; writing through it and leaving the link in place: $skills"
    }
  }
  return $skills
}

function Install-CursorRules {
  $rules = Join-Path $CursorHome 'rules'
  foreach ($name in $CursorOnly) {
    if (($PersonalRuleNames -contains $name) -and -not $PersonalRules) {
      Write-Log "skipped personal rule $name (pass -PersonalRules)"
      $Skipped.Add($name) | Out-Null
      continue
    }
    Copy-StackFile (Join-Path $Stack "cursor\rules\$name.mdc") (Join-Path $rules "$name.mdc")
  }
  $shared = Join-Path $Stack 'shared\rules'
  if (Test-Path -LiteralPath $shared) {
    Get-ChildItem -LiteralPath $shared -Filter '*.md' -File | ForEach-Object {
      $name = [IO.Path]::GetFileNameWithoutExtension($_.Name)
      if (($PersonalRuleNames -contains $name) -and -not $PersonalRules) {
        Write-Log "skipped personal rule $name (pass -PersonalRules)"
        $Skipped.Add($name) | Out-Null
        return
      }
      Copy-StackFile $_.FullName (Join-Path $rules "$name.mdc")
    }
  }
}

function Install-Ponytail {
  $dst = Join-Path $CursorHome 'rules\ponytail.mdc'
  $tmp = Join-Path $env:TEMP 'ai-stack-ponytail.mdc'
  try {
    Invoke-WebRequest -Uri $PonytailUrl -OutFile $tmp -UseBasicParsing
  } catch {
    Add-Failure "fetching Ponytail: $($_.Exception.Message)"
    Write-WarnLine "Ponytail skipped: $($_.Exception.Message)"
    return
  }
  Copy-StackFile $tmp $dst
}

function Install-SharedSkills {
  $root = Get-SkillsRoot
  $srcRoot = Join-Path $Stack 'shared\skills'
  Get-ChildItem -LiteralPath $srcRoot -Directory | ForEach-Object {
    $skill = $_.Name
    Get-ChildItem -LiteralPath $_.FullName -Recurse -File | Where-Object { $_.FullName -notmatch '\\__pycache__\\' } | ForEach-Object {
      $rel = $_.FullName.Substring($srcRoot.Length + 1)
      Copy-StackFile $_.FullName (Join-Path $root $rel)
    }
  }
}

function Install-MattSkills {
  $root = Get-SkillsRoot
  $marker = Join-Path $root 'setup-matt-pocock-skills\SKILL.md'
  $tmp = Join-Path $env:TEMP 'ai-stack-matt-skills'
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Add-Failure 'git is not on the PATH'
    Write-WarnLine 'Matt skills skipped: git is not on the PATH'
    return
  }
  if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
  git clone --quiet https://github.com/mattpocock/skills.git $tmp
  if ($LASTEXITCODE -ne 0) {
    Add-Failure 'git clone mattpocock/skills'
    Write-WarnLine 'Matt skills skipped: git clone failed'
    return
  }
  git -C $tmp checkout --quiet $MattPin
  if ($LASTEXITCODE -ne 0) {
    Add-Failure "git checkout $MattPin"
    Write-WarnLine 'Matt skills skipped: pin checkout failed'
    return
  }
  $plugin = [IO.File]::ReadAllText((Join-Path $tmp '.claude-plugin\plugin.json')) | ConvertFrom-Json
  foreach ($rel in $plugin.skills) {
    $src = [IO.Path]::GetFullPath((Join-Path $tmp ($rel -replace '/', '\')))
    $name = Split-Path -Leaf $src
    $dst = Join-Path $root $name
    if ((Test-Path -LiteralPath $dst) -and ((Get-Item -LiteralPath $dst).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
      Write-WarnLine "skipped ${dst}: skill folder is a link"
      continue
    }
    Get-ChildItem -LiteralPath $src -Recurse -File | ForEach-Object {
      $fileRel = $_.FullName.Substring($src.Length + 1)
      Copy-StackFile $_.FullName (Join-Path $dst $fileRel)
    }
    # Drop only files this stack recorded, and only inside this Matt skill folder.
    if (Test-Path -LiteralPath $dst) {
      Get-ChildItem -LiteralPath $dst -Recurse -File | ForEach-Object {
        $fileRel = $_.FullName.Substring(([IO.Path]::GetFullPath($dst)).Length + 1)
        $pinFile = Join-Path $src $fileRel
        if (-not (Test-Path -LiteralPath $pinFile) -and (Test-ManifestHas "file $($_.FullName)")) {
          if ($DryRun) {
            Write-Log "would remove stale $($_.FullName)"
          } elseif ($Yes) {
            Save-Previous $_.FullName
            Remove-Item -LiteralPath $_.FullName -Force
            Write-Log "removed stale $($_.FullName)"
          } else {
            Write-WarnLine "stale file left: $($_.FullName) (re-run with -Yes to remove)"
          }
        }
      }
    }
  }
  if (-not $DryRun -and -not (Test-Path -LiteralPath $marker)) { Add-Failure 'Matt skills marker missing after copy' }
}

function Test-RtkHookPresent($Hooks) {
  foreach ($entry in @($Hooks.hooks.preToolUse)) {
    if ($entry.command -eq 'rtk hook cursor' -and $entry.matcher -eq 'Shell') { return $true }
  }
  return $false
}

function Write-HooksJson([string]$Path, $Hooks) {
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [IO.File]::WriteAllText($Path, (($Hooks | ConvertTo-Json -Depth 8) + "`n"), $utf8)
}

function Install-Rtk {
  $rtk = Get-Command rtk -ErrorAction SilentlyContinue
  if ($rtk) {
    $version = & rtk --version 2>&1
    Write-Log "RTK kept: $version (does not download the Linux pin)"
  } else {
    Write-Log 'rtk is not on the PATH: RTK hook not added. Install RTK, then re-run.'
    $Skipped.Add('rtk-download') | Out-Null
    return
  }
  $hooksPath = Join-Path $CursorHome 'hooks.json'
  if ((Test-Path -LiteralPath $hooksPath) -and ((Get-Item -LiteralPath $hooksPath).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    Write-WarnLine "skipped ${hooksPath}: it is a link; add the RTK hook in the file the link points to"
    return
  }
  if (-not (Test-Path -LiteralPath $hooksPath)) {
    if ($DryRun) { Write-Log "would install $hooksPath"; return }
    $dir = Split-Path -Parent $hooksPath
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    Copy-Item -LiteralPath (Join-Path $Stack 'cursor\hooks.json') -Destination $hooksPath
    Write-Log "installed $hooksPath"
    return
  }
  try {
    $hooks = [IO.File]::ReadAllText($hooksPath) | ConvertFrom-Json
  } catch {
    Add-Failure "$hooksPath is not valid JSON; hook left unchanged"
    return
  }
  if (Test-RtkHookPresent $hooks) { Write-Log "RTK hook present in $hooksPath"; return }
  if ($DryRun) { Write-Log "would add the RTK hook to $hooksPath"; return }
  if (-not $Yes) {
    Write-WarnLine "kept ${hooksPath}: re-run with -Yes to add the RTK hook (old file kept as .bak)"
    return
  }
  Save-Previous $hooksPath
  if (-not $hooks.hooks) { $hooks | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) }
  $entries = @()
  if ($hooks.hooks.preToolUse) { $entries = @($hooks.hooks.preToolUse) }
  $entries += [pscustomobject]@{ command = 'rtk hook cursor'; matcher = 'Shell' }
  if ($hooks.hooks.PSObject.Properties['preToolUse']) { $hooks.hooks.preToolUse = $entries }
  else { $hooks.hooks | Add-Member -NotePropertyName preToolUse -NotePropertyValue $entries }
  if (-not $hooks.version) { $hooks | Add-Member -NotePropertyName version -NotePropertyValue 1 -Force }
  Write-HooksJson $hooksPath $hooks
  Write-Log "added RTK hook to $hooksPath"
}

function Write-ManifestFooter {
  if ($DryRun) { Write-Log "would record commit and tools in $ManifestPath"; return }
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Add-Failure 'git is not on the PATH'
    return
  }
  $sha = git -C $Repo rev-parse HEAD
  if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace("$sha")) {
    Add-Failure 'git rev-parse HEAD'
    return
  }
  $sha = "$sha".Trim()
  $existingTools = @(Get-ManifestLines | Where-Object { $_ -like 'tools *' } | Select-Object -First 1)
  $toolNames = @('cursor')
  if ($existingTools.Count -gt 0) {
    $toolNames = @($existingTools[0].Substring(6).Split(' ') | Where-Object { $_ })
    if ($toolNames -notcontains 'cursor') { $toolNames += 'cursor' }
  }
  $lines = @(Get-ManifestLines | Where-Object { $_ -notlike 'at *' -and $_ -notlike 'tools *' })
  $lines += "at $Repo`t$sha"
  $lines += ('tools ' + ($toolNames -join ' '))
  $utf8 = New-Object System.Text.UTF8Encoding $false
  [IO.File]::WriteAllLines($ManifestPath, $lines, $utf8)
  Write-Log "manifest $ManifestPath"
}

$chosen = Get-ChosenTools
if ($chosen -notcontains 'cursor') { throw "this Windows installer only supports -Tools cursor; got: $($chosen -join ',')" }
if ($chosen | Where-Object { $_ -ne 'cursor' }) {
  Write-WarnLine "ignored tools other than cursor: $($chosen -join ',')"
}

Write-Log "repo $Repo"
Write-Log "cursor home $CursorHome"
$foreign = @(Get-ManifestLines | Where-Object { $_ -like 'from *' } | ForEach-Object {
  $tab = $_.IndexOf("`t")
  if ($tab -ge 0) { $_.Substring($tab + 1) }
} | Where-Object { $_ -and ($_ -ne $Repo) } | Select-Object -Unique)
if ($foreign.Count -gt 0) {
  throw "manifest follows another repo: $($foreign -join ', '). This Windows installer stops before writing."
}
if (-not $DryRun -and -not (Test-Path -LiteralPath $ManifestPath)) {
  if (-not (Test-Path -LiteralPath $AgentsHome)) { New-Item -ItemType Directory -Path $AgentsHome | Out-Null }
  New-Item -ItemType File -Path $ManifestPath | Out-Null
  Write-Log "started $ManifestPath"
}

Install-CursorRules
Install-Ponytail
Install-SharedSkills
Install-MattSkills
Install-Rtk
Write-ManifestFooter

Write-Output '--- summary ---'
Write-Output ("copied=" + $Copied.Count)
Write-Output ("skipped=" + $Skipped.Count)
if ($script:Failed.Count -gt 0) {
  $script:Failed | ForEach-Object { Write-Output "ERROR: $_" }
  exit 1
}
exit 0
