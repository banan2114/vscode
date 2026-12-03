# VS Code setup by @banan2114

Тёмный минималистичный VS Code с прозрачным размытым фоном (acrylic), иконками **Symbols** и **Fluent Icons** и шрифтом **Cascadia Code**.

![screenshot](screenshot.png)

## Быстрая установка

**Windows** (PowerShell):

```powershell
irm https://raw.githubusercontent.com/banan2114/vscode-config/main/install.ps1 | iex
```

**macOS / Linux**:

```bash
curl -fsSL https://raw.githubusercontent.com/banan2114/vscode-config/main/install.sh | bash
```

Скрипт:

1. ставит расширения из [`extensions.txt`](extensions.txt) (уже установленные пропускает);
2. **сохраняет копию** твоего `settings.json` (`settings.backup-<дата>.json`) и заменяет его;
3. кладёт [`vibrancy.css`](vibrancy.css) в `~/.vscode-config/` и сам прописывает путь к нему в настройки;
4. проверяет, установлен ли шрифт Cascadia Code.

> Перед запуском скрипта из интернета его стоит прочитать: [`install.ps1`](install.ps1), [`install.sh`](install.sh).

## После установки: включи размытие

Расширение Vibrancy нельзя включить из скрипта, это делается вручную:

1. Открой VS Code.
2. `Ctrl+Shift+P` → **Enable Vibrancy** (может запросить права администратора).
3. Полностью закрой VS Code и открой снова.

После **каждого обновления VS Code** выполняй `Ctrl+Shift+P` → **Reload Vibrancy**.

## Только внешний вид, без лишних расширений

Расширения в `extensions.txt` разбиты на секции. Секция `core` ставится всегда, `personal` не ставится по умолчанию.

| Секция | Что внутри |
|---|---|
| `core` | Symbols, Fluent Icons, Vibrancy |
| `tools` | Error Lens, Better Comments, Project Manager |
| `lua` | Lua (sumneko), StyLua |
| `cpp` | C/C++, CMake Tools |
| `python` | Python, Pylance, debugpy |
| `web` | ESLint, Prettier, Live Preview |
| `dotnet` | C#, C# Dev Kit, NuGet Gallery |
| `github` | Pull Requests, GitHub Actions |
| `remote` | Remote SSH, WSL, Dev Containers, Container Tools, Docker |
| `personal` | мои личные расширения, ставятся только по явному запросу |

**Windows:**

```powershell
# только внешний вид
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/banan2114/vscode-config/main/install.ps1))) -Minimal

# выбранные секции
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/banan2114/vscode-config/main/install.ps1))) -Sections tools,lua
```

**macOS / Linux:**

```bash
curl -fsSL https://raw.githubusercontent.com/banan2114/vscode-config/main/install.sh | bash -s -- --minimal
curl -fsSL https://raw.githubusercontent.com/banan2114/vscode-config/main/install.sh | bash -s -- --sections tools,lua
```

### Все параметры

| PowerShell | bash | Что делает |
|---|---|---|
| `-Minimal` | `--minimal` | только `core` |
| `-Sections a,b` | `--sections a,b` | только выбранные секции (+ `core`) |
| `-Editor codium` | `--editor codium` | `code`, `code-insiders`, `codium`, `cursor` |
| `-SkipExtensions` | `--skip-extensions` | не ставить расширения |
| `-SkipSettings` | `--skip-settings` | не трогать `settings.json` |
| `-DryRun` | `--dry-run` | показать, что будет сделано, ничего не меняя |

## Установка из клона

```bash
git clone https://github.com/banan2114/vscode-config
cd vscode-config
./install.sh            # macOS / Linux
.\install.ps1           # Windows
```

## Настройка под себя

- **Прозрачность фона:** `vscode_vibrancy.opacity` (`0` = максимально прозрачно, `1` = непрозрачно).
- **Плотность всплывающих окон и меню:** последние две цифры цвета в `vibrancy.css` (`c0` ≈ 75%, `f2` ≈ 95%, `ff` = непрозрачно).
- **Тип размытия** (`vscode_vibrancy.type`, только Windows):
  - `acrylic-classic` — чистое размытие без дымки, работает и в неактивном окне;
  - `acrylic` — размытие с дымкой Windows 11, выключается, когда окно неактивно.

После правок: **Reload Vibrancy** и полный перезапуск VS Code.

## Откат

1. `Ctrl+Shift+P` → **Disable Vibrancy**. Сделай это **до** удаления расширения, иначе изменения в файлах VS Code останутся.
2. В папке настроек переименуй `settings.backup-<дата>.json` обратно в `settings.json`:
   - Windows: `%APPDATA%\Code\User\`
   - macOS: `~/Library/Application Support/Code/User/`
   - Linux: `~/.config/Code/User/`

## Известные ограничения

- **Контекстные меню без размытия.** VS Code рисует их в shadow DOM, куда CSS не достаёт, поэтому у меню плотный фон.
- **`acrylic-classic` на Windows 11** может не обновлять картинку позади окна в реальном времени.
- **Видео и игры позади окна** могут не попадать в размытие из-за аппаратного ускорения.

## Для себя: обновить репозиторий

```powershell
.\export.ps1
git diff
git commit -am "update config"
```

`export.ps1`:

- копирует текущий `settings.json` и заменяет путь к css на `{{VIBRANCY_CSS}}`;
- **убирает цвета, которые Vibrancy записывает сам** (у других людей он создаст их заново при включении);
- убирает личные настройки из списка `$PrivateKeys`;
- копирует `vibrancy.css`;
- показывает расширения, которых нет в `extensions.txt`, и предупреждает, если в настройках есть что-то похожее на токены и пароли.

## Структура

```
settings.json     настройки VS Code ({{VIBRANCY_CSS}} подставляется при установке)
vibrancy.css      стили для размытия и всплывающих окон
extensions.txt    расширения по секциям
install.ps1       установщик для Windows
install.sh        установщик для macOS / Linux
export.ps1        выгрузка своих настроек в репозиторий
```
