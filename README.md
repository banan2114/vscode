# VS Code setup

[![checks](https://github.com/banan2114/vscode/actions/workflows/check.yml/badge.svg)](https://github.com/banan2114/vscode/actions/workflows/check.yml)

A dark, minimal VS Code with a translucent acrylic background, **Symbols** file icons, **Fluent** product icons and **Cascadia Code**. Works with VS Code, Insiders, VSCodium and Cursor on Windows, macOS and Linux.

<!-- Drop a real screenshot.png into the repo root and uncomment: -->
<!-- ![screenshot](screenshot.png) -->

## Install

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/banan2114/vscode/main/install.ps1 | iex
```

**macOS / Linux**:

```bash
curl -fsSL https://raw.githubusercontent.com/banan2114/vscode/main/install.sh | bash
```

The script installs the extensions from [`extensions.txt`](extensions.txt) (existing ones are skipped), backs up your `settings.json` to `settings.backup-<date>.json`, replaces it, copies [`vibrancy.css`](vibrancy.css) to `~/.vscode/` and checks for Cascadia Code; add `-InstallFont` / `--install-font` to also install the font. Read it before running: [`install.ps1`](install.ps1), [`install.sh`](install.sh).

### Turn on the blur

1. `Ctrl+Shift+P` → **Enable Vibrancy** (may ask for admin rights).
2. Fully quit VS Code and open it again.

After every VS Code update: `Ctrl+Shift+P` → **Reload Vibrancy**. On Linux the blur needs a compositor (KWin, Hyprland, Picom); on macOS it works out of the box.

## Pick your extensions

`extensions.txt` is split into sections. `core` is always installed, `personal` only on request (`-Sections all` / `--sections all` installs everything).

| Section | Extensions |
|---|---|
| `core` | Symbols, Fluent Icons, Vibrancy |
| `tools` | Error Lens, Better Comments, Project Manager |
| `lua` / `cpp` / `python` / `web` / `dotnet` | language and tooling sets |
| `github` | Pull Requests, GitHub Actions |
| `remote` | Remote SSH, WSL, Dev Containers, Containers, Docker |
| `personal` | my own extensions, skipped by default |

**Windows:**

```powershell
$s = "https://raw.githubusercontent.com/banan2114/vscode/main/install.ps1"
& ([scriptblock]::Create((irm $s))) -Minimal
& ([scriptblock]::Create((irm $s))) -Sections tools,lua
```

**macOS / Linux:**

```bash
s=https://raw.githubusercontent.com/banan2114/vscode/main/install.sh
curl -fsSL $s | bash -s -- --minimal
curl -fsSL $s | bash -s -- --sections tools,lua
```

### Options

| PowerShell | bash | Effect |
|---|---|---|
| `-Minimal` | `--minimal` | `core` only |
| `-Sections a,b` | `--sections a,b` | selected sections (+ `core`); `all` = everything |
| `-Editor codium` | `--editor codium` | `code`, `code-insiders`, `codium`, `cursor` |
| `-InstallFont` | `--install-font` | install Cascadia Code (winget / brew) |
| `-SkipExtensions` | `--skip-extensions` | don't install extensions |
| `-SkipSettings` | `--skip-settings` | leave `settings.json` alone |
| `-DryRun` | `--dry-run` | show the plan, change nothing |

## Customize

- **Window opacity:** `vscode_vibrancy.opacity` (`0` = fully transparent, `1` = solid).
- **Pop-ups and menus:** the variables at the top of `vibrancy.css` — `--glass-rgb`, `--glass-alpha`, `--menu-alpha`, `--glass-blur`.
- **Blur type** (Windows): `acrylic-classic` — no Win 11 tint, stays on in inactive windows; `acrylic` — Win 11 blur with tint, off when inactive.

Run **Reload Vibrancy** and restart VS Code after changes.

## Rollback

`Ctrl+Shift+P` → **Disable Vibrancy** **before** uninstalling the extension, then rename `settings.backup-<date>.json` back to `settings.json` in `%APPDATA%\Code\User\` (Windows), `~/Library/Application Support/Code/User/` (macOS) or `~/.config/Code/User/` (Linux).

## Known limitations

- **Context menus aren't blurred:** VS Code renders them in a shadow DOM that CSS can't reach.
- **`acrylic-classic` on Windows 11** may not refresh the content behind the window in real time.
- **Video and games behind the window** may not show up in the blur because of hardware acceleration.

## Files

```
settings.json     VS Code settings ({{VIBRANCY_CSS}} is filled in on install)
vibrancy.css      blur and pop-up styles
extensions.txt    extensions by section
install.ps1/.sh   installers for Windows / macOS / Linux
export.ps1        owner-only: pulls the current setup back into the repo
.github/          CI: shell syntax, settings.json, extensions.txt, README links
```

Owner workflow: `.\export.ps1`, review with `git diff`, commit. It swaps the CSS path for `{{VIBRANCY_CSS}}`, strips the colours Vibrancy writes itself, drops `$PrivateKeys`, and warns about extensions missing from `extensions.txt` or values that look like secrets.

## License

[Unlicense](LICENSE) — public domain.
