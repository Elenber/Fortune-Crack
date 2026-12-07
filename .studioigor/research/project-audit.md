# Project audit — 2026-12-06
Исходный код и визуальный осмотр меню/сцены; подробности и границы проверки в ../../PROJECT_REVIEW.md.
Главный вывод: длительность зачистки не согласована с числом этапов прогрессии.
Источники:
- https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html
- https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html
Применение: измерить сохранения, увеличение MultiMesh и выбор элементов линии; оптимизировать только подтверждённые узкие места.
