# Environment - Fortune Crack
VERIFIED: no

## Installed
- Python 3.10 и git доступны; studio.py status работает из папки игры.
- studioigor найден в C:/Users/Playrix/.codex/skills/studioigor.
- Godot 4.7.2 обнаружен через открытое окно; CLI --version проверен. Игра запущена из редактора, меню и сцена осмотрены.

## Agent integrations
- Код проекта доступен. Подключение Godot MCP и захват кадров не проверены.

## Commands
- RUN / TEST / BUILD / CAPTURE / EDITOR: не настроены; команды нельзя считать проверенными.

## Pitfalls
- Общий реестр user-choices/projects.md недоступен для записи; локальные файлы состояния созданы, status работает из корня игры.
- Проверка только статическая; игровой запуск и производительность не подтверждены.

- На Windows запускать studio.py с `python -X utf8`: стандартная cp1251 вызывает ошибку вывода стрелок.
- Git инициализирован, но сохранение исходного коммита заблокировано записью .git/index.lock; надёжная точка восстановления пока не создана.

## Проверка 2026-12-06
- Godot: C:/Users/Playrix/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64.exe.
- Запуск из редактора F5 подтвердил меню и сцену существующего сохранения. В прочитанном журнале запуска ошибок не обнаружено; полная проверка веток не проведена.
- Проверенные TEST/BUILD/CAPTURE пока не настроены; VERIFIED остаётся no.

## Findings regression
TEST: python -X utf8 tests/run_findings_check.py --godot "C:/Users/Playrix/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64.exe"
CAPTURE: python -X utf8 tests/run_findings_check.py --godot "C:/Users/Playrix/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64.exe" --capture
- Команды создают изолированную копию в .studioigor/checks и проверяют защиту сохранения. Кадр и log остаются в напечатанной папке Evidence.
- Последний rendered check: failures=0; предупреждение shader cache описано в PLAYTESTS.md.
- Общие BUILD и полный игровой CAPTURE ещё не проверены, VERIFIED остаётся no.

## Windows export — verified 2026-12-07
- export_presets.cfg: Windows Desktop, x86_64 release, embedded PCK, excludes sources/tests/preview.
- Template: %APPDATA%/Godot/export_templates/4.7.2.stable/windows_release_x86_64.exe.
- BUILD: Godot CLI --headless --path . --export-release "Windows Desktop" build/FortuneCrack.exe. In the restricted tool environment set process TMP/TEMP to .studioigor/checks/export-temp.
- Standalone headless smoke launch: build/FortuneCrack.exe --headless --quit-after 5 --log-file <writable project log>; exit 0.
- TEST/CAPTURE runner now copies and imports the real GLB assets in its isolated project.
