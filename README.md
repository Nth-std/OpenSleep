# OpenSleep [Ru/En]

Простое приложение для **macOS и Windows** с одной кнопкой: **ноутбук не уходит в сон даже с закрытой крышкой**, а экран просто гаснет — без блокировки и без пароля при каждом включении.

## Возможности

- **Одна кнопка ВКЛ/ВЫКЛ** — режим «не спать с закрытой крышкой»
- **Экран гаснет** при закрытии крышки: гамма-коррекция + подсветка панели уходит в настоящий ноль (без синего свечения на не-Mini-LED матрицах), при открытии всё возвращается
- **Без пароля**: при первом включении один раз вводится пароль, дальше — молча (правило NOPASSWD только для нужных команд `pmset`)
- **Значок в панели меню** (луна 🌙): клик — показать окно; крестик / Cmd+Q — приложение исчезает, но продолжает работать в фоне
- Переключатель «Значок в панели меню» прямо в окне
- Статус и слежение восстанавливаются при перезапуске приложения
- **Универсальный бинарь** (Apple Silicon + Intel), поддерживается macOS 11+
- **Windows-версия** (WPF): [OpenSleep-Windows.zip](../../releases) — то же самое: обычное окно, таймер сна, `.exe` запускается без установки чего-либо (подробности в [OpenSleep-Windows/README.md](OpenSleep-Windows/README.md))
- **Интерфейс на русском, английском или испанском** — язык выбирается автоматически по языку системы

## Установка

1. Скачайте `OpenSleep.zip` из последнего [релиза](../../releases)
2. Распакуйте и перетащите `OpenSleep.app` в «Программы»
3. При первом запуске: правый клик → «Открыть» (приложение без подписи разработчика)
4. Нажмите **ВКЛЮЧИТЬ** и введите пароль администратора один раз

### Требования: macOS 11 Big Sur и новее, Apple Silicon и Intel

### Windows

Для Windows есть графическая версия (WPF, `.exe` — ничего ставить не нужно): скачайте `OpenSleep-Windows.zip` из [релиза](../../releases), распакуйте и запустите `OpenSleep.exe` (подробности в [OpenSleep-Windows/README.md](https://github.com/Nth-std/OpenSleep/blob/main/OpenSleep-Windows/README.md)).

## Сборка из исходников

Нужен только Xcode Command Line Tools (`xcode-select --install`):

```sh
sh build.sh
```

## Как это работает

| Задача | Механизм |
|---|---|
| Не спать с закрытой крышкой | `sudo pmset -a disablesleep 1/0` |
| Один раз ввести пароль | Правило `/etc/sudoers.d/opensleep` (NOPASSWD только для `pmset -a disablesleep 0/1`) |
| Определение крышки | Опрос `AppleClamshellState` в `IOPMrootDomain` (ioreg) |
| Погасить экран без блокировки | Гамма-таблица `CGSetDisplayTransferByTable` → 0, при открытии — восстановление |

## Удаление

```sh
killall OpenSleep                        # завершить приложение
sudo rm /etc/sudoers.d/opensleep         # убрать правило без пароля
sudo pmset -a disablesleep 0             # вернуть обычный сон (если режим был включён)
```

## ⚠️ Внимание

С закрытой крышкой MacBook охлаждается хуже. Не оставляйте включённое приложение надолго, если ноутбук лежит в чехле или на мягкой поверхности.

## English

**OpenSleep** — one button for **macOS and Windows**: your laptop won't sleep even with the lid closed, the screen just dims (no lock screen), and brightness returns when you open it.

- One ON/OFF button; moon icon in the menu bar — click to show the window, ✕ / Cmd+Q hides the app while it keeps working in the background
- No password needed after the first one (a NOPASSWD rule scoped to `pmset` is installed once)
- The screen goes truly dark on lid close: gamma tables + the panel backlight is set to zero (no glow on non-mini-LED displays); lid state is polled from `AppleClamshellState`; an idle-sleep assertion (`caffeinate`) keeps the system awake; the sleep setting self-heals if macOS resets it
- Toggle the menu-bar icon in the window; mode and watcher survive app restarts

- UI in Russian, English or Spanish — picked automatically from the system language
- Windows version (WPF): [OpenSleep-Windows.zip](../../releases) — the same thing: a plain window with a sleep timer, a standalone `.exe` with nothing to install (see [OpenSleep-Windows/README.md](OpenSleep-Windows/README.md))
### Install

Download `OpenSleep.zip` from [Releases](../../releases), unzip and drag `OpenSleep.app` to Applications. First launch: right-click → Open (the app is unsigned). Press **ВКЛЮЧИТЬ** (Enable) and enter your admin password once — that's the last time.

Requires macOS 11 Big Sur or newer, Apple Silicon and Intel are both supported.

### Windows

A Windows GUI version is also available (WPF, a standalone `.exe` - nothing to install): grab `OpenSleep-Windows.zip` from [Releases](../../releases), unzip and run `OpenSleep.exe` - see [OpenSleep-Windows/README.md](https://github.com/Nth-std/OpenSleep/blob/main/OpenSleep-Windows/README.md) for details.

### Build

```sh
sh build.sh
```

### Uninstall

```sh
killall OpenSleep
sudo rm /etc/sudoers.d/opensleep
sudo pmset -a disablesleep 0
```

⚠️ A closed lid traps heat — don't leave the Mac running in a bag or on a soft surface.

## License

[MIT](LICENSE)
