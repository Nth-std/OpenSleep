# OpenSleep для Windows

Графическое приложение (WPF, .NET Framework 4.0) — `.exe` запускается на любом Windows 10/11 без установки чего-либо.

## Запуск

1. Скачайте `OpenSleep-Windows.zip` из последнего [релиза](../../releases)
2. Распакуйте и запустите `OpenSleep.exe`
3. Windows SmartScreen: «Подробнее» → «Выполнить в любом случае» (приложение без подписи)
4. Нажмите **ВКЛЮЧИТЬ** — крышка закрылась, ноутбук продолжает работать, экран выключается
5. Таймер: 15/30/60 минут или своё число (1–720), после отсчёта ноутбук уйдёт в сон

Обычное окно с системными кнопками «Свернуть» и «Закрыть». При закрытии окна режим автоматически выключается и настройки крышки восстанавливаются.

## Как это работает

- `PowerWriteAC/DCValueIndex` (powrprof.dll): действие при закрытии крышки → «Действие не требуется» (0), при выключении возвращает прежнее значение (1 — сон)
- `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED)`: отмена сна по бездействию
- `SetSuspendState(false, false, false)`: сон по таймеру
- При закрытии окна / завершении процесса всё восстанавливается автоматически

## Требования

- Windows 10/11 (x64), .NET Framework 4.x — уже есть в системе
- Права администратора не нужны (в отличие от версии на PowerShell)

## Сборка из исходников

Нужен [.NET SDK](https://dotnet.microsoft.com/download):

```sh
dotnet build -c Release
```

Готовый `OpenSleep.exe` появится в `bin/Release/net40/`.

## ⚠️ Внимание

При включённом режиме с закрытой крышкой ноутбук продолжает работать и **греется** — не оставляйте его в сумке или под подушкой.

## English

# OpenSleep for Windows

A WPF GUI app (.NET Framework 4.0) — the `.exe` runs on any Windows 10/11 with nothing to install.

### Run

1. Download `OpenSleep-Windows.zip` from [Releases](../../releases)
2. Unzip and run `OpenSleep.exe`
3. SmartScreen: «More info» → «Run anyway» (the app is unsigned)
4. Press the toggle — you can now close the lid, the laptop keeps running with the display off
5. Timer: 15/30/60-minute presets or a custom value (1–720); when it ends the laptop goes to sleep

A normal window with native Minimize and Close buttons. Closing the window always disables the mode and restores lid settings.

### How it works

- `PowerWriteAC/DCValueIndex` (powrprof.dll): lid-close action → «Do nothing» (0), restored to the previous value (1 — sleep) on disable
- `SetThreadExecutionState(ES_CONTINUOUS | ES_SYSTEM_REQUIRED)`: no idle sleep
- `SetSuspendState(false, false, false)`: timer-triggered sleep
- Everything is restored automatically when the window closes / the process exits

### Requirements

- Windows 10/11 (x64), .NET Framework 4.x — already included in the OS
- No admin rights required (unlike the old PowerShell version)

### Build

Install the [.NET SDK](https://dotnet.microsoft.com/download), then:

```sh
dotnet build -c Release
```

The built `OpenSleep.exe` lands in `bin/Release/net40/`.

### ⚠️ Warning

With the mode on and the lid closed the laptop keeps running and **gets hot** — never leave it in a bag or under a blanket.
