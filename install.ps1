<#
.SYNOPSIS
  Installs banan2114's VS Code setup: extensions, settings.json and vibrancy.css.

.DESCRIPTION
  - installs extensions from extensions.txt (already installed ones are skipped);
  - backs up your current settings.json and replaces it;
  - copies vibrancy.css to %USERPROFILE%\.vscode\ and writes its path into settings;
  - checks for Cascadia Code and can install it when the font is missing.

  Works both from a cloned repo and straight from GitHub (irm | iex).

.EXAMPLE
  irm https://raw.githubusercontent.com/banan2114/vscode/main/install.ps1 | iex

.EXAMPLE
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/banan2114/vscode/main/install.ps1))) -Minimal

.EXAMPLE
  .\install.ps1 -Sections core,tools,lua

.EXAMPLE
  .\install.ps1 -InstallFont
#>
param(
  # Sections from extensions.txt to install. Empty = all except "personal".
  # "all" = everything, including "personal". "core" is always included.
  [string[]]$Sections = @(),
  # Install only the "core" section (theme, icons, blur).
  [switch]$Minimal,
  # Which editor to set up.
  [ValidateSet('code', 'code-insiders', 'codium', 'cursor')]
  [string]$Editor = 'code',
  [switch]$SkipExtensions,
  [switch]$SkipSettings,
  # Install Cascadia Code with winget if the font is missing.
  [switch]$InstallFont,
  # Show what would be done without changing anything.
  [switch]$DryRun
)

$prevErrorActionPreference = $ErrorActionPreference
$ErrorActionPreference = 'Stop'

# ---------------------------------------------------------------- config ---
$Repo    = 'banan2114/vscode'   # <-- your GitHub "user/repo"
$Branch  = 'main'
$CssDir  = Join-Path $HOME '.vscode'
# --------------------------------------------------------------------------

$RawBase = "https://raw.githubusercontent.com/$Repo/$Branch"
$LocalRoot = $PSScriptRoot

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "  [ok] $msg" -ForegroundColor Green }
function Write-Skip($msg) { Write-Host "  [--] $msg" -ForegroundColor DarkGray }
function Write-Warn2($msg){ Write-Host "  [!]  $msg" -ForegroundColor Yellow }

function Invoke-Native([string]$exe, [string[]]$argList) {
  # Windows PowerShell 5.1 turns any stderr line (e.g. Node's [DEP0169] warning
  # from code.cmd) into a terminating NativeCommandError when stderr is redirected
  # under $ErrorActionPreference = 'Stop'. Relax it locally and check $LASTEXITCODE.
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

function Get-RepoFile([string]$name) {
  if ($LocalRoot -and (Test-Path (Join-Path $LocalRoot $name))) {
    return [IO.File]::ReadAllText((Join-Path $LocalRoot $name))
  }
  $url = "$RawBase/$name"
  try {
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing
    if ($resp.Content -is [byte[]]) { return [Text.Encoding]::UTF8.GetString($resp.Content) }
    return [string]$resp.Content
  } catch {
    throw "Failed to download $url : $($_.Exception.Message)"
  }
}

function Write-Utf8NoBom([string]$path, [string]$text) {
  [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))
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

function Read-ExtensionList([string]$text) {
  $map = [ordered]@{}
  $section = 'core'
  foreach ($raw in ($text -split "`r?`n")) {
    $line = $raw.Trim()
    if ($line -match '^#\s*\[([\w-]+)\]') {
      $section = $Matches[1].ToLower()
      if (-not $map.Contains($section)) { $map[$section] = New-Object System.Collections.Generic.List[string] }
      continue
    }
    if ($line -eq '' -or $line.StartsWith('#')) { continue }
    if (-not $map.Contains($section)) { $map[$section] = New-Object System.Collections.Generic.List[string] }
    $map[$section].Add($line.ToLower())
  }
  return $map
}

function Test-FontInstalled([string]$family) {
  $keys = @(
    'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts',
    'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
  )
  foreach ($k in $keys) {
    if (Test-Path $k) {
      $props = (Get-ItemProperty $k).PSObject.Properties.Name
      if ($props | Where-Object { $_ -like "$family*" }) { return $true }
    }
  }
  return $false
}

# ------------------------------------------------------------------ main ---
try {
  if ([Net.ServicePointManager]::SecurityProtocol -notmatch 'Tls12') {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  }

  Write-Host "VS Code setup by @banan2114" -ForegroundColor Magenta
  if ($DryRun) { Write-Warn2 'Dry run: nothing will be changed' }

  $ed = Resolve-Editor $Editor
  if (-not $ed.Cli) {
    throw "'$Editor' CLI not found. Install the editor, or in it run: Ctrl+Shift+P -> 'Shell Command: Install ''$Editor'' command in PATH'"
  }
  Write-Ok "Editor: $($ed.Cli)"

  # --- extensions ---
  if (-not $SkipExtensions) {
    Write-Step 'Extensions'
    $list = Read-ExtensionList (Get-RepoFile 'extensions.txt')

    if ($Minimal) { $wanted = @('core') }
    elseif (($Sections -join ',').Trim().ToLower() -eq 'all') { $wanted = @($list.Keys) }
    elseif ($Sections.Count -gt 0) {
      $wanted = @('core') + ($Sections | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
    }
    else { $wanted = @($list.Keys | Where-Object { $_ -ne 'personal' }) }
    $wanted = $wanted | Select-Object -Unique

    foreach ($s in $wanted) {
      if (-not $list.Contains($s)) { Write-Warn2 "Unknown section '$s'. Available: $(@($list.Keys) -join ', ')" }
    }

    $listRes = Invoke-Native $ed.Cli @('--list-extensions')
    $installed = @($listRes.Stdout | ForEach-Object { $_.Trim().ToLower() } | Where-Object { $_ })
    $failed = @()

    foreach ($s in $wanted) {
      if (-not $list.Contains($s)) { continue }
      Write-Host "  [$s]" -ForegroundColor DarkCyan
      foreach ($id in $list[$s]) {
        if ($installed -contains $id) { Write-Skip "$id (already installed)"; continue }
        if ($DryRun) { Write-Ok "$id (would install)"; continue }
        $res = Invoke-Native $ed.Cli @('--install-extension', $id)
        if ($res.ExitCode -eq 0) { Write-Ok $id } else { Write-Warn2 "$id - install failed"; $failed += $id }
      }
    }
    if ($failed.Count -gt 0) {
      Write-Warn2 "Failed: $($failed -join ', '). Try installing them manually (Ctrl+Shift+X)."
    }
  }

  # --- settings + css ---
  if (-not $SkipSettings) {
    Write-Step 'Settings'

    $cssPath = Join-Path $CssDir 'vibrancy.css'
    $cssForSettings = $cssPath -replace '\\', '/'
    $settingsText = (Get-RepoFile 'settings.json').Replace('{{VIBRANCY_CSS}}', $cssForSettings)
    $cssText = Get-RepoFile 'vibrancy.css'
    $settingsPath = Join-Path $ed.UserDir 'settings.json'

    if ($DryRun) {
      Write-Ok "would write $cssPath"
      Write-Ok "would back up and replace $settingsPath"
    }
    else {
      New-Item -ItemType Directory -Force -Path $CssDir | Out-Null
      Write-Utf8NoBom $cssPath $cssText
      Write-Ok "vibrancy.css -> $cssPath"

      New-Item -ItemType Directory -Force -Path $ed.UserDir | Out-Null
      if (Test-Path $settingsPath) {
        $backup = Join-Path $ed.UserDir ("settings.backup-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
        Copy-Item $settingsPath $backup
        Write-Ok "backup -> $backup"
      }
      Write-Utf8NoBom $settingsPath $settingsText
      Write-Ok "settings.json -> $settingsPath"
    }
  }

  # --- font ---
  Write-Step 'Font'
  if (Test-FontInstalled 'Cascadia Code') { Write-Ok 'Cascadia Code is installed' }
  else {
    $wingetCmd = Get-Command winget -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($InstallFont -and $wingetCmd) {
      if ($DryRun) { Write-Ok 'would run: winget install --id Microsoft.CascadiaCode -e' }
      else {
        $res = Invoke-Native $wingetCmd.Source @('install', '--id', 'Microsoft.CascadiaCode', '-e', '--silent', '--accept-package-agreements', '--accept-source-agreements')
        if ($res.ExitCode -eq 0) { Write-Ok 'Cascadia Code installed' }
        else {
          Write-Warn2 'winget could not install Cascadia Code. Download: https://github.com/microsoft/cascadia-code/releases'
          Write-Warn2 'Unzip, select the .ttf files -> right click -> "Install for all users".'
        }
      }
    }
    elseif ($InstallFont) {
      Write-Warn2 'winget not found - update "App Installer" from the Microsoft Store or download the font manually.'
      Write-Warn2 'https://github.com/microsoft/cascadia-code/releases'
    }
    else {
      Write-Warn2 'Cascadia Code not found. Download: https://github.com/microsoft/cascadia-code/releases'
      Write-Warn2 'Unzip, select the .ttf files -> right click -> "Install for all users".'
      Write-Warn2 'Or re-run with -InstallFont to get it from winget.'
    }
  }

  # --- next steps ---
  Write-Step 'Almost done - enable the blur manually:'
  Write-Host @"
  1. Open VS Code.
  2. Ctrl+Shift+P -> "Enable Vibrancy" (it may ask for admin rights).
  3. Fully close VS Code and open it again.

  After every VS Code update: Ctrl+Shift+P -> "Reload Vibrancy".
  To roll back: "Disable Vibrancy" first, then restore settings.backup-*.json.
"@
} finally {
  $ErrorActionPreference = $prevErrorActionPreference
}
