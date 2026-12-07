# Technology - Fortune Crack
ENGINE: godot
ENGINE VERSION: 4.7 (config/features; установленный исполняемый файл не найден в PATH)
DIMENSION: 3D
LANGUAGE: GDScript
PLATFORMS: PC / Steam (цель пользователя; экспорт не проверен)

## Decision
- Продолжать на существующем Godot: проект уже использует его сцены, MultiMesh и GDScript.
- Смена движка не требуется для подключения процесса разработки.
- Отрисовка: GL Compatibility; куча через MultiMesh, опоры и коллизии через собственные структуры.

## Budgets
- FPS, загрузка и память при 72000 печеньях: пока не измерены.

## Project structure
- kitchen.gd: сборка сцены, взаимодействия и UI.
- fortune_state.gd / workshop_progress.gd: состояние, коллекция, экономика, сохранения.
- cookie_pile.gd / cookie_support.gd / pile_collision.gd: куча, опоры, коллизии.
- workshop_player.gd / workshop_room.gd: игрок и помещение.
- fortunes.gd / fortune_wall.gd / crack_audio.gd / conveyor_line.gd: контент, стена, звук, конвейер.
