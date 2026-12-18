# OpenSleep для Windows

Одна кнопка: **ноутбук не засыпает даже с закрытой крышкой**. Плюс таймер: ставишь, например, 20 минут — закрываешь крышку — через 20 минут ноутбук сам уходит в сон.

Язык интерфейса подхватывается автоматически: русский / English / Español.

## Запуск

1. Скачайте `OpenSleep-Windows.zip` из [релиза](../../releases) и распакуйте
2. Двойной клик по **`OpenSleep.bat`**
3. Согласитесь на запрос администратора (UAC) — он нужен, чтобы поменять действие крышки (один раз на каждый запуск)
4. Нажмите **ВКЛЮЧИТЬ** — теперь крышку можно закрыть

## Как это работает

| Задача | Механизм |
|---|---|
| Не спать с закрытой крышкой | `powercfg`: действие крышки «Действие не требуется» (LIDACTION 0) |
| Не засыпать по бездействию | Win32 `SetThreadExecutionState` (ES_CONTINUOUS + ES_SYSTEM_REQUIRED) |
| Таймер | Обратный отсчёт в окне; по истечении — возврат настроек и сон (`SetSuspendState`) |
| Отмена таймера | ✕ рядом с обратным отсчётом |

При закрытии окна приложение возвращает стандартное поведение (сон при закрытии крышки).

## Требования

- Windows 10 / 11 (x64), PowerShell 5.1 (встроен)
- Устанавливать ничего не нужно — скрипт работает «как есть»

## Удаление

Просто не запускайте скрипт (и удалите папку). Постоянных изменений в системе нет: настройки питания возвращаются при выключении режима или закрытии окна.

## ⚠️ Внимание

С закрытой крышкой ноутбук охлаждается хуже. Не оставляйте включённое приложение надолго, если ноутбук лежит в сумке или на мягкой поверхности.

---

## English

One button: **the laptop won't sleep even with the lid closed**. Plus a timer: set e.g. 20 minutes, close the lid — after 20 minutes the laptop goes to sleep by itself. UI language follows Windows (RU/EN/ES).

### Run

1. Download `OpenSleep-Windows.zip` from [Releases](../../releases) and unzip
2. Double-click **`OpenSleep.bat`**
3. Accept the administrator (UAC) prompt — it is required to change the lid-close action (once per run)
4. Press **TURN ON** — now you can close the lid

### How it works

| Goal | Mechanism |
|---|---|
| No sleep with lid closed | `powercfg`: lid action = "Do nothing" (LIDACTION 0) |
| No idle sleep | Win32 `SetThreadExecutionState` (ES_CONTINUOUS + ES_SYSTEM_REQUIRED) |
| Timer | In-window countdown; on expiry restores settings and suspends (`SetSuspendState`) |
| Cancel timer | ✕ next to the countdown |

Closing the window restores the default lid behaviour.

### Requirements

Windows 10 / 11 (x64) with built-in PowerShell 5.1. Nothing to install.

### Uninstall

Just stop running the script (and delete the folder). No persistent changes: power settings are restored when you turn the mode off or close the window.

⚠️ A closed lid traps heat — don't leave the laptop running in a bag or on a soft surface.

> Note: the Windows version is new and tested only by static review — if something misbehaves, [open an issue](../../issues).
