# Playtests

One session — one section. The user's feedback — verbatim. The first question is always "is it fun?".

<!--
## PT-01 — 2026-09-28 — M01 Drift (gym)
- build: <commit> · run: `<command>`
- what we tried: …
- is it fun? … · feedback (verbatim): …
- conclusions → actions: …
-->

## Self-check FC06 — 2026-12-06
- Проверено в отдельном проекте Fortune Crack Checks; тестовый SAVE_PATH направлен внутрь копии. Игровое сохранение пользователя не использовалось.
- Смешанный раскол ID 5,8,15,46,114,170: 3 находки, 2 необычные записки, поставка +46. Журнал хранит каждую находку отдельно и полные тексты.
- Save/load: совпали журнал, маски чертежей, страницы навыков, ID оставшихся и подобранных печенек, размещение поставок. Старое сохранение без поля журнала загружается.
- Автоматическая проверка: failures=0. Визуально осмотрен кадр мастерской, текст помещается, журнал прокручиваемый.
- Кадр: .studioigor/checks/findings-eqef8683/findings-workshop.png.
- Рендерер сообщил о недоступной папке shader cache в sandbox; кадр отрисован. Это ограничение проверки, не подтверждение ошибки игровой логики.
- Пользовательский плейтест: ожидается; fun/locked не выставлены.
- Попробовать: открыть Tab, получить несколько частей одним ударом, прочитать записку в журнале, продолжить сохранение.

## Self-check blank cookies — 2026-12-06
- 20000 outcomes checked: 70.315% blank, 16.665% prediction. Workshop finds can occur without a note; all three quest-gold slots remained gold; every crack still gives currency.
- Mixed-strike and save/load regression passed (failures=0). Visual capture inspected: blank-cookie result shows no empty-note card.
- Rendered check has the same sandbox shader-cache warning; game logic checks passed.
- User playtest pending: try single cracks and a grouped strike, check that a found prediction remains readable after the next blank.

## Self-check room stock — 2026-12-06
- Изолированная сцена на 300000: startup ~3.94 с. Границы центров печенья x=-23.61..32.62 при стенах -25 и 34; верхняя граница с анимируемой поставкой 7.445 при потолке 8.
- Проверены 5 подборов: 7.77/8.39/13.43/8.57/45.48 мс. Полная запись 37–38 мс; не делается после каждого подбора. Это небольшая проба, не стабильный p95/FPS.
- Проверены очередь сохранения и её сброс при открытии меню. Прогресс после сброса прочитан и совпал.
- Реальный fixture старой раскладки: 72000 ID, из них 5 в руках, total=123, layout_version=2. После загрузки: 299995 в куче, те же 5 в руках, total=123; повторное чтение нового сохранения совпало. Старые координаты другой сетки отброшены.
- LOOT_CHECK, FINDINGS_CHECK и STOCK_MIGRATION_CHECK завершились с failures=0.
- Визуально проверен кадр .studioigor/checks/findings-ilq9qfql/blank-cookie.png. Во время рендера остаётся известное ограничение доступа к shader cache в sandbox.
- Пользовательский тест ещё нужен: F5 → продолжить; пройти к верстаку и конвейеру, подобрать край, дождаться автосохранения и продолжить игру после перезапуска.

## Pile shore correction — 2026-12-06
- Отзыв пользователя дословно: «местами печенье все еще лежит неестественными стенами». Скриншот показывает узкую высокую перемычку возле зоны конвейера.
- Причина в коде: прямоугольные исключения обрывали заполненные столбцы; ранее спад высоты был только у стартового прохода.
- Первая попытка с более широким спадом не прошла проверку потолка (8.93 при высоте комнаты 8); не принята.
- Итоговая настройка: общий спад вокруг всех исключений; проверка поверхности в пределах 0.65 м от свободных зон не нашла высоких стопок. Максимальный верх с поставкой 7.719 < 7.8. Остальные проверки находок, сохранений и миграций: failures=0.
- Визуально осмотрены старт, зона конвейера и место у приказа: .studioigor/checks/findings-ixor7hk_/blank-cookie.png, conveyor-shore.png, rear-shore.png.
- У конвейера вместо узкой вертикальной колонны виден широкий склон; изображение у приказа остаётся плотной высокой насыпью. Реальное ощущение осыпания и длительный разбор в этой итерации не подтверждены.
- Пользовательский плейтест ожидается; новая форма не помечена locked.

## Self-check larger warehouse — 2026-12-06
- Изолированный запуск, 275000: startup ~4.74 с. Границы центров печенья x=-31.60..40.58 внутри стен -33..42; верх с анимируемой поставкой ~7.99 при потолке 13.
- SHORE_CHECK: высоких стопок у границ свободных зон не найдено. LOOT_CHECK/FINDINGS_CHECK/STOCK_MIGRATION_CHECK: failures=0.
- Осмотрены стартовый ракурс, зона конвейера и новая задняя стена: .studioigor/checks/findings-egyu5dk4/blank-cookie.png, conveyor-shore.png, rear-shore.png. У насыпи виден пологий край и свободное пространство над ней.
- Журнал рендера содержит известное ограничение shader cache sandbox. Длительный плейтест и FPS не проверялись.
- Проверка игроком: F5 → Продолжить; пройти по переднему/заднему проходу, открыть мастерскую и коллекцию, проверить впечатление масштаба.

## Self-check progression — 2026-12-06
- Pure progression checks: new state has capacity 1 and cycle 0.90 s; each tool increases capacity and reduces cycle; grip purchases increase capacity without changing cycle; rhythm purchases reduce cycle without changing capacity.
- Buying skills requires found pages. Purchased levels/tool/spent currency survive a config roundtrip; max capacity 18, no-parts full cycle 0.3135 s.
- Real scene path: tool=щипцы and grip level 1 picked four cookies, a second pickup did not bypass the limit, _strike processed all four. Legacy saved overflow of five cookies remains intact and blocks further pickups at capacity one.
- Save, loot, shore and stock migrations passed: failures=0. Headless evidence: .studioigor/checks/findings-_bed8pk0/check.log.
- Workshop capture visually inspected: .studioigor/checks/findings-d99ulr59/findings-workshop.png. Rows show 1/3/6/12 and 0.90/0.79/0.68/0.57 s; HUD shows 1/1.
- User playtest pending: new game, try picking a second cookie before cracking; assess slower first crack; find/purchase grip and rhythm and compare.

## Self-check knowledge progression — 2026-12-06
- Тестируется новая схема: без знания нельзя купить инструмент/устройство; предсказание открывает весь рецепт; позднее знание не обходит цепочку покупок; одна записка о навыке разрешает три платных уровня.
- Миграция legacy balance_version=2: неполные маски двух инструментов, одна страница навыка, линия второй партии и старый допуск автоподачи превратились в 7 знаний. Исторические расходы 777 сохранены, повторное чтение нового формата совпало.
- В реальной сцене открыта страница знаний и через её обработчик созданы конвейер и пресс. Пресс не выдаётся бесплатно вместе с линией. Старые сцены, находки, перенос запасов и вместимость продолжают проходить проверки.
- Осмотрены knowledge-page.png и knowledge-machines.png в .studioigor/checks/findings-9l8o6ist/: известный рецепт, неизвестные записи, доступное создание, заблокированная зависимость и прокрутка.
- Исправлен перенос заголовка в вертикальную колонку; повторный кадр читается целиком. Известное ограничение shader cache sandbox остаётся в rendered check; ошибок игровой логики после исправлений не найдено.
- Пользовательский тест ожидается: F5 → Продолжить → K; найти предсказание, создать открытый инструмент или устройство, проверить последовательность линии.

## Self-check rarity and duplicates — 2026-12-06
- 128 seeds × first 200 cookie IDs: average 1.328125 unique random knowledge; only 3 seeds had a late recipe (hand press/sorter/autofeed).
- Two different cookies carrying the same prediction: second batch returns no display card, does not reset current text/timer, and does not count a new discovery.
- Mixed duplicate buff + new normal: new normal chosen, buff remains active. Duplicate golden prediction: no card, gold-source quest progression retained.
- Knowledge/skill purchases, save conversion, pile shores and stock migrations continue passing; all failures=0.
- Evidence: .studioigor/checks/findings-qdbam358/check.log. User playtest of long-term pace remains pending.

## Free construction and developer panel — 2026-12-07
- Headless regression: .studioigor/checks/findings-nj_51ut2/check.log; final rendered regression: .studioigor/checks/findings-kt4tgo8l/check.log. All assertions passed.
- Hammer action places at aimed floor point; overlapping/room-exterior/pile/workbench positions rejected; selection spends nothing. Four modules connected on the newly extended floor.
- Actual cookie IDs route one cell per tick. Content scanner matches fresh crack results; matched cookie stored, other cookie destroyed/rewarded; full side output retains stock. Filled storage cannot be dismantled.
- Saved modules restored as live nodes with stock, position/rotation/filter intact. Scanning the same cookie twice does not increase inspection count; case-2 sorter marks an actual cookie and cracking it grants gold progress.
- F9 grants crumbs/knowledge/max progression in separate dev slot; ordinary save bytes unchanged. UI blocks gameplay input; debug save restores correctly and normal slot has no debug currency.
- Existing loot/rarity/duplicate suppression, skill economy and stock/save migrations passed. Known sandbox shader-cache error only.
- Inspected free-factory.png, knowledge-page.png, construction-preview.png and development-panel.png. Lowered conveyor ghost and hid distant floating module labels after visual review.
- User test pending: restart F5, F9 → crumbs/knowledge/floor, Tab → Buildings, build conveyor → sorter with forward destroyer and right storage, E load, G select type, R retrieve. Try rotation, blocked outputs, reload and return from development session.
- Main repository has no writable git checkpoint under existing permissions; changes remain local.

## Cozy cookie asset preparation — 2026-12-07
- Downloaded actual Tripo GLB task 6c4eeb09-1de4-4293-b030-126a55da1167 (29452 triangles, 60 credits).
- Prepared whole mesh 1500 triangles, cut shells 1036/688, pile proxy 40 triangles. Base-colour texture 1024; simplified matte material avoids noisy normal-map facets.
- First export was blocked by Blender's default temporary folder; used writable project temp folder. Blender's thumbnail-cache write remains blocked but does not affect exports.
- First Godot preview had a type-inference parse error; fixed explicit String type. Final render-fixed.log exits 0 with COOKIE_GODOT_CHECK passed. All four GLBs instantiated; screenshot inspected at .studioigor/checks/cookie-lookdev/cookie-godot.png.
- Original and prepared assets remain separate from gameplay; no mass replacement or performance claim made. Physical scale and heap integration remain pending.
- Sound request moved to SYNTX.AI. Web modes inspected; documented standalone SFX generator is in @syntxaibot. Browser origin approval for Telegram was declined. No alternate Telegram surface attempted, no sound generated.

## Cozy assets integration and Windows export — 2026-12-07
- Full rendered regression passed: .studioigor/checks/findings-7bqgbz70/check.log, all failures=0. Actual source mesh, UV texture, canonical bounds, shared pile mesh, count 40/1500 and two fracture shells checked.
- Inspected cozy-cookie-gameplay.png and cozy-cookie-fracture.png from the real kitchen scene. Heap fits room/ceiling (highest 7.734m), hand/fragment textures render.
- 275000 stock migrations, carried IDs, knowledge/loot, construction routing and dev-slot isolation still pass. Reduced geometry count does not assert a measured FPS improvement.
- First export had missing pack dependencies/project.binary due an unwritable default temporary folder. Final all-resources export uses per-process TMP/TEMP pointing inside the project. Editor settings writes to AppData remain unavailable; exported runtime is unaffected.
- Final build: build/FortuneCrack.exe (single embedded-pack Windows x86_64 release). Launch from build directory with --headless --quit-after 5 returned 0 without runtime errors; .studioigor/checks/cookie-standalone.log.
- User playtest pending; no aesthetic approval recorded. New SYNTX audio not included.
