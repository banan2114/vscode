<#
.SYNOPSIS
  For the repo owner: pulls your current VS Code setup into this repo.

.DESCRIPTION
  - copies settings.json, replacing your vibrancy.css path with {{VIBRANCY_CSS}};
  - strips colors that Vibrancy writes into settings by itself (they are
    recreated on every machine by "Enable Vibrancy" and would break the look
    for people who haven't enabled it yet);
  - strips personal settings listed in $PrivateKeys;
  - copies vibrancy.css from the path in your settings;
  - compares installed extensions with extensions.txt (does not edit it);
  - warns if settings look like they contain secrets.

  Run from the cloned repo:  .\export.ps1
  Then review with "git diff" and commit.
#>
param(
  [ValidateSet('code', 'code-insiders', 'codium', 'cursor')]
  [string]$Editor = 'code'
)

$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot
if (-not $Root) { throw 'Run this script from the cloned repo: .\export.ps1' }

function Invoke-Native([string]$exe, [string[]]$argList) {
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $hasNativePref = Test-Path Variable:\PSNativeCommandUseErrorActionPreference
  if ($hasNativePref) {
    $prevNative = $PSNativeCommandUseErrorActionPreference
    $PSNativeCommandUseErrorActionPreference = $false
  }
  try {
    $global:LASTEXITCODE = -1
    $raw = & $exe @argList 2>&1
    $code = $LASTEXITCODE
    $stdout = @($raw | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } | ForEach-Object { "$_" })
    return @{ ExitCode = $code; Stdout = $stdout }
  } finally {
    $ErrorActionPreference = $prevEap
    if ($hasNativePref) {
      $PSNativeCommandUseErrorActionPreference = $prevNative
    }
  }
}

function Resolve-Editor([string]$name) {
  $info = switch ($name) {
    'code' {
      @{ Dir = 'Code'; Cli = 'code'; Fallback = @(
        "$env:LOCALAPPDATA\Programs\Microsoft VS Code\bin\code.cmd",
        "$env:ProgramFiles\Microsoft VS Code\bin\code.cmd") }
    }
    'code-insiders' {
      @{ Dir = 'Code - Insiders'; Cli = 'code-insiders'; Fallback = @(
        "$env:LOCALAPPDATA\Programs\Microsoft VS Code Insiders\bin\code-insiders.cmd",
        "$env:ProgramFiles\Microsoft VS Code Insiders\bin\code-insiders.cmd") }
    }
    'codium' {
      @{ Dir = 'VSCodium'; Cli = 'codium'; Fallback = @(
        "$env:LOCALAPPDATA\Programs\VSCodium\bin\codium.cmd",
        "$env:ProgramFiles\VSCodium\bin\codium.cmd") }
    }
    'cursor' {
      @{ Dir = 'Cursor'; Cli = 'cursor'; Fallback = @(
        "$env:LOCALAPPDATA\Programs\cursor\resources\app\bin\cursor.cmd",
        "$env:ProgramFiles\Cursor\resources\app\bin\cursor.cmd") }
    }
  }

  $cli = $null
  $cmd = Get-Command $info.Cli -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cmd) { $cli = $cmd.Source }
  else {
    foreach ($p in $info.Fallback) { if ($p -and (Test-Path $p)) { $cli = $p; break } }
  }

  return @{ Cli = $cli; UserDir = Join-Path (Join-Path $env:APPDATA $info.Dir) 'User' }
}

# Settings that are yours only and should not be shared.
$PrivateKeys = @(
  'security.workspace.trust.enabled'
)

# Color keys that Vibrancy Continued manages and writes into settings.json itself.
$VibrancyKeys = @(
  'editorPane.background', 'editorGroupHeader.tabsBackground', 'editorGroupHeader.noTabsBackground',
  'breadcrumb.background', 'editorGutter.background', 'panel.background',
  'tab.activeBackground', 'tab.unfocusedActiveBackground',
  'sideBar.background', 'sideBarTitle.background', 'activityBar.background', 'editor.background',
  'tab.inactiveBackground', 'tab.unfocusedInactiveBackground',
  'editorStickyScroll.background', 'editorStickyScrollGutter.background', 'sideBarStickyScroll.background',
  'panelStickyScroll.background', 'terminalStickyScroll.background', 'minimap.background',
  'inlineChat.background', 'editorWidget.background', 'editorHoverWidget.background',
  'editorSuggestWidget.background', 'notifications.background', 'notificationCenterHeader.background',
  'menu.background', 'quickInput.background',
  'terminal.background', 'editor.lineHighlightBorder'
)

$ed = Resolve-Editor $Editor
$settingsPath = Join-Path $ed.UserDir 'settings.json'
if (-not (Test-Path $settingsPath)) { throw "settings.json not found: $settingsPath" }

function Write-Utf8NoBom([string]$path, [string]$text) {
  [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))
}

$text = [IO.File]::ReadAllText($settingsPath)

# --- vibrancy.css ---
$m = [regex]::Match($text, '"vscode_vibrancy\.imports"\s*:\s*\[\s*"([^"]+)"')
if ($m.Success) {
  $rawPath = $m.Groups[1].Value              # as written in JSON (may contain \\)
  $cssPath = $rawPath -replace '\\\\', '\'   # JSON-unescape backslashes
  if ($rawPath -ne '{{VIBRANCY_CSS}}' -and (Test-Path $cssPath)) {
    Copy-Item $cssPath (Join-Path $Root 'vibrancy.css') -Force
    Write-Host "[ok] vibrancy.css <- $cssPath" -ForegroundColor Green
  } elseif ($rawPath -ne '{{VIBRANCY_CSS}}') {
    Write-Host "[!]  vibrancy.css not found at '$cssPath', skipped" -ForegroundColor Yellow
  }
  $text = $text.Remove($m.Groups[1].Index, $m.Groups[1].Length).Insert($m.Groups[1].Index, '{{VIBRANCY_CSS}}')
}

# --- strip Vibrancy-managed colors (translucent #RRGGBBAA only) ---
$stripped = 0
foreach ($key in $VibrancyKeys) {
  $pattern = '(?m)^[ \t]*"' + [regex]::Escape($key) + '"[ \t]*:[ \t]*"#[0-9a-fA-F]{6}(?![fF]{2}")[0-9a-fA-F]{2}"[ \t]*,?[ \t]*\r?\n'
  $before = $text.Length
  $text = [regex]::Replace($text, $pattern, '')
  if ($text.Length -ne $before) { $stripped++ }
}
if ($stripped -gt 0) { Write-Host "[ok] removed $stripped Vibrancy-managed colors" -ForegroundColor Green }

# --- strip personal settings (single-line values) ---
foreach ($key in $PrivateKeys) {
  $pattern = '(?m)^[ \t]*"' + [regex]::Escape($key) + '"[ \t]*:[^\r\n]*\r?\n'
  if ($text -match $pattern) {
    $text = [regex]::Replace($text, $pattern, '')
    Write-Host "[ok] removed personal setting: $key" -ForegroundColor Green
  }
}

# --- remove trailing commas left before "}" ---
$text = [regex]::Replace($text, ',(\s*\r?\n\s*\})', '$1')

# --- secrets check ---
$secretRe = '(token|apikey|api_key|secret|password|passwd)"\s*:'
$hits = ($text -split "`r?`n") | Where-Object { $_ -match $secretRe }
if ($hits) {
  Write-Host '[!]  settings.json may contain secrets - check before committing:' -ForegroundColor Yellow
  $hits | ForEach-Object { Write-Host "       $($_.Trim())" -ForegroundColor Yellow }
}

Write-Utf8NoBom (Join-Path $Root 'settings.json') $text
Write-Host "[ok] settings.json <- $settingsPath" -ForegroundColor Green

# --- extensions diff ---
if (-not $ed.Cli) {
  Write-Host "`n[!]  '$Editor' CLI not found - skipping extensions diff" -ForegroundColor Yellow
} else {
  $listed = @(Get-Content (Join-Path $Root 'extensions.txt') |
    ForEach-Object { $_.Trim() } |
    Where-Object { $_ -and -not $_.StartsWith('#') } |
    ForEach-Object { $_.ToLower() })
  $extRes = Invoke-Native $ed.Cli @('--list-extensions')
  $installed = @($extRes.Stdout | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })

  $notListed = $installed | Where-Object { $listed -notcontains $_ }
  $notInstalled = $listed | Where-Object { $installed -notcontains $_ }

  Write-Host "`nInstalled but not in extensions.txt (add to a section or to [personal]):" -ForegroundColor Cyan
  if ($notListed) { $notListed | ForEach-Object { Write-Host "  + $_" } } else { Write-Host '  (none)' }
  Write-Host "In extensions.txt but not installed:" -ForegroundColor Cyan
  if ($notInstalled) { $notInstalled | ForEach-Object { Write-Host "  - $_" } } else { Write-Host '  (none)' }
}

Write-Host "`nDone. Review with 'git diff' and commit." -ForegroundColor Magenta
