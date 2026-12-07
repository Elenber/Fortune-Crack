# Design - Fortune Crack

## Mechanics
| id | mechanic | tier | pillar | status | scene | notes |
|---|---|---|---|---|---|---|
| M01 | Подбор и раскол | mvp | Ощущение | playtest | kitchen.tscn | Уже реализовано; нужен текущий плейтест |
| M02 | Куча, осыпание, коллизии | mvp | Масштаб | playtest | kitchen.tscn | MultiMesh и собственная модель опор; одиночные печенья без блокировки |
| M03 | Коллекция предсказаний | mvp | Поиск | playtest | kitchen.tscn | 212 записок; 120 обычных, 64 необычных, 16 редких, 6 эффектов, 6 золотых |
| M04 | Предсказания-знания и навыки | mvp | Поиск | playtest | kitchen.tscn | Одно предсказание открывает весь рецепт или ветку навыка; уровни покупаются за крошки |
| M05 | Баффы и проклятия | mvp | Поиск | playtest | kitchen.tscn | Включая добавление 24–48 печенек |
| M06 | Конвейер | full | Масштаб | playtest | kitchen.tscn | Реализован; темп и полезность не проверены |

## Game designer ideas
| id | idea | why it's fun | cost S/M/L | point (phase) | status |
|---|---|---|---|---|---|

## Progression and meta
- Четыре инструмента с вместимостью 1/3/6/12; чертёж и оплата нужны для следующего инструмента.
- Три навыка; страницы находятся в печенье, улучшения расходуют валюту.
- Контракты дают дополнительные средства; сбор коллекции и золотые записки дают долгую цель.

## Economy
- Источник: расколотое печенье и бонусы контрактов. Расходы: инструменты, навыки, конвейер.
- Шансы и цены сейчас находятся в скриптах; темп до первого улучшения не измерен.

## Changelog
| date | what | why |
|---|---|---|
| 2026-12-06 | Зафиксирована существующая реализация | Подключение studioigor без изменения геймплея |

## Iteration — 2026-12-06
- FC06: найденные части, страницы и новые необычные/редкие/золотые записки сохраняются в журнал последних 80 событий в мастерской. Уведомления показываются последовательно; до 8 ожидающих, остальные доступны в журнале.
- При открытии мастерской виден журнал; золотые карточки по-прежнему временно показывают полный текст поверх него. Шансы и стоимость улучшений не изменены.

## Blank cookies — 2026-12-06
- По просьбе пользователя предсказания становятся особыми находками. Без записки: 70% вместо 7%; обычные/необычные/редкие предсказания суммарно: 17% вместо 80%; баффы/проклятия: прежние 13%.
- Шансы частей чертежей, страниц и деталей независимы от записки и не меняются. Квестовое золото проверяется до случайного исхода.
- Пустой раскол даёт крошки и короткий статус, не открывает большую карточку и не перебивает предыдущую записку. При групповом ударе виден счётчик печенья без записок.
- Ожидаемая полная коллекция 16 редких записок теперь около 21215 расколов вместо 4508 (модель независимых выпадений). Это настройка для плейтеста, не утверждённый финальный баланс.

## Room stock expansion — 2026-12-06
- По просьбе пользователя стартовый запас увеличен с 72000 до 300000 печенек (4.17 раза). Максимальный запас с поставками — 480000.
- Насыпь расширена до округлого прямоугольника почти во всю комнату; оставлены стартовый проход, подход к верстаку, приказу и конвейеру. К стартовому проходу идёт спад высоты.
- Версия раскладки 3: старые координаты скатывания пересобираются, ID/коллекция/покупки сохраняются; недостающие новые ID добавляются до 300000.
- Подбор, раскол и производство объединяют полные автосохранения с интервалом 1 с. Меню, потеря фокуса и обычное закрытие сбрасывают ожидающее сохранение; покупки и смена дела по-прежнему сохраняются сразу.
- При аварийном завершении между автосохранениями может потеряться до примерно секунды последних действий. Полная запись всё ещё синхронная; редкие пики не объявляются устранёнными.

## Stock adjustment — 2026-12-06
- По просьбе пользователя базовый запас снижен с 300000 до 275000. Форма комнаты и лимит дополнительных поставок сохранены.
- Сохранения с прежним базовым запасом однократно теряют до 25000 ещё не подобранных обычных печенек. Квестовые ID, печенье в руках/очередях и прогресс не удаляются; целевой базовый запас записывается отдельно, чтобы не повторять уменьшение.
- Проверены новая сцена, переход с 72000 и уменьшение с 300000; все проверки failures=0. Свидетельства: .studioigor/checks/findings-e0lz4ue_/check.log.

## Pile shores — 2026-12-06
- Исправлены резкие срезы насыпи на границах свободных зон. Общая дистанция до прохода, зоны конвейера и места у приказа теперь задаёт плавное понижение высоты.
- Узкие перемычки между свободными зонами получают меньшую высоту вместо высоких одиночных столбов. Число печенек остаётся 275000.
- LAYOUT_VERSION=4: старое расположение пересобирается при продолжении; удалённые ID, найденные записки и прогресс сохраняются. Координаты скатывания версии 3 больше не используются.

## Larger warehouse — 2026-12-06
- По просьбе пользователя увеличено пространство: ширина 59 → 75 м, глубина 20 → 28 м, потолок 8 → 13 м. Передняя мастерская и точка старта остаются в прежней доступной зоне.
- Пятно насыпи расширено с полуосей 28×9 до 36×12; центр сдвинут глубже в склад. Запас остаётся 275000, края понижаются у переднего и заднего проходов, конвейера и его подхода.
- Приказ, окно и стена коллекции перенесены на новую заднюю стену вместе с точками взаимодействия. Добавлены два ряда потолочного света с увеличенной дальностью.
- LAYOUT_VERSION=5 пересобирает старые позиции, сохраняя ID, прогресс и количество уже разобранного печенья. Высота сброса поставки ограничивается текущим потолком, а не старым числом 7.3.

## Carrying and cracking progression — 2026-12-06
User request: start with a single held cookie and a slightly slower crack, then unlock more simultaneous pickups and faster cracking.

| Tool | Base capacity (held/pickup/strike) | Windup | Recovery | Full cycle, no bonuses |
|---|---:|---:|---:|---:|
| Руки | 1 | 0.65 s | 0.25 s | 0.90 s |
| Щипцы | 3 | 0.56 s | 0.23 s | 0.79 s |
| Молоток | 6 | 0.48 s | 0.20 s | 0.68 s |
| Пресс | 12 | 0.40 s | 0.17 s | 0.57 s |

- Previously hands took 0.47+0.24=0.71 s; new start is about 27% slower.
- Хват levels 1/2/3 add a total capacity bonus of +1/+3/+6 to the equipped tool and widen its pickup radius. It no longer grants a hidden windup reduction.
- Ритм levels 1/2/3 reduce both windup and recovery by 15/30/45%; parts and temporary buffs apply on top. No-bonus max tool+skills: 18 cookies per 0.3135 s cycle.
- Чутьё, fragment/page drop rates, tool/skill prices and found-page requirements remain as before. No automatic unlocks from a crack counter were added.
- Held capacity now equals current pickup/strike capacity instead of a fixed 30; repeated clicks and sorter collection use the same limit. Existing carried overflow is retained and must be consumed before picking up more.
- Workshop tool rows show current skill-adjusted capacity and full cycle time; tooltips separate windup and recovery. HUD shows the actual carrying limit.
- Skill effects are separated: grip changes capacity; rhythm changes speed. Existing purchases, levels, fragment/page masks and spent currency are retained by the current save format.

## Whole knowledge predictions — 2026-12-06
- Пользователь утвердил замену фрагментов чертежей и страниц навыков предсказаниями-знаниями и отдельную страницу открытий.
- 11 знаний: 3 инструмента, Хват/Ритм/Чутьё, конвейер, автоматический пресс, сортировщик, автоподача и приёмник. Один рецепт открывается одной найденной запиской целиком.
- Содержимое зависит от seed и cookie_id. Знания будущих ступеней можно найти заранее; покупка проверяет предыдущий инструмент/устройство и крошки. На повторах не выдаётся другой недостающий рецепт.
- Навык требует одно знание для всей ветки; три уровня приобретаются по прежним ценам 80/260/800. Старт и эффекты вместимости/скорости остаются прежними.
- Инструменты по прежним ценам 60/450/1800. Машины: конвейер 200 → автоматический пресс 350 → сортировщик 600 → автоподача 1400. Приёмник 45 после конвейера. До установки пресса линия может хранить очередь, но не обрабатывает печенье.
- K открывает полноэкранную страницу; кнопка также есть в мастерской. Esc/K/Tab закрывают её и возвращают предыдущий экран. Знания показывают предсказание, эффект, стоимость, зависимости и кнопку создания/улучшения.
- Неизвестные рецепты скрыты за ???; известные проходят статусы «Знание найдено», «Доступно создание», «Создано». Для навыков показан уровень.
- Знания получают отдельную карточку и звуковой сигнал. Полные тексты остаются на странице и в журнале находок. Обычная коллекция из 212 записок остаётся отдельной от знаний.
- Миграция: любой ранее найденный фрагмент открывает соответствующее знание целиком, любая страница/купленный уровень открывает ветку навыка. Построенные линии получают уже работавшие устройства без повторной оплаты. Исторические траты и покупки сохраняются.
- Legacy masks/pages остаются в формате сохранения только для совместимости; новые находки и активные интерфейсы не требуют их собирать.

## Knowledge rarity and duplicate cards — 2026-12-06
- User approved tiered rarity and hiding repeated predictions.
- Per-cookie recipe odds now live explicitly in workshop_knowledge.CHANCES, with no missing-recipe reroll and no hard crack-count unlocks.

| Recipe | Chance | Mean wait from scratch (cookies; not a guarantee) |
|---|---:|---:|
| Щипцы | 0.4% | 250 |
| Хват | 0.2% | 500 |
| Ритм | 0.07% | 1429 |
| Молоток | 0.05% | 2000 |
| Конвейер | 0.06% | 1667 |
| Автоматический пресс | 0.025% | 4000 |
| Чутьё | 0.02% | 5000 |
| Приёмник | 0.015% | 6667 |
| Сортировщик | 0.008% | 12500 |
| Ручной пресс | 0.005% | 20000 |
| Автоподача | 0.004% | 25000 |

- Total random knowledge opportunities: 0.857% including duplicates. Expected unique recipes after 200/1000/3000/10000/30000: 1.37/3.90/6.29/8.82/10.37 (independent-roll model).
- The receiver's physical-roll alternative starts only after conveyor construction, preventing a near-free late recipe at the first collapse. Existing permits and found knowledge remain intact.
- Ordinary passive parts keep their prior 0.35% chance; reducing knowledge odds does not increase part drops.
- Duplicate normal/effect/golden prediction cards are suppressed. Mixed strikes choose only unseen prediction cards; an old golden/effect result cannot displace a new normal note.
- Effects and gold-source progress still apply; repeated gold retains golden break feedback without reopening its text. Supply events still show their mechanical delivery notification.
- The current readable card survives blank/duplicate cracks. Previously collected notes can still be read deliberately from the collection.

## Free modular construction and development controls — 2026-12-07
- User requested free placement, room for building, conveyors/content sorting/destruction/storage. This supersedes the fixed-zone construction sequence above.
- 1: hands, 2: construction hammer. Tab is the single workshop with Development, Buildings and Journal; K removed.
- Place on a 2m floor grid, within 7m; R rotates 90°, LMB confirms. Building checks room bounds, player, pile, fixtures and other devices. Delete dismantles an empty module and refunds its price.
- Front floor extended by 12m (~75×40m room); pile IDs/layout and existing saves remain intact.
- Conveyor 40 crumbs, destroyer 350, sorter 600, local intake 1400, storage 45. Knowledge required; multiple independent modules allowed without legacy device prerequisites.
- Output follows the arrow, connecting adjacent cells. Sorter: matching content goes right, rest forward. G cycles empty/prediction/buff/curse/gold/knowledge. Full or absent output retains its stock; one edge per 0.65s.
- E loads carried physical cookies into nearest device; R retrieves within hand capacity. Buffs/curses from automated destruction do not affect hands, as in legacy production; supply events still apply.
- Storage capacity 128, other buffers 8. Intake pulls ordinary exposed cookies within 3.2m, preserving quest caches for the player. Destroyer grants actual loot and crumbs.
- Scanning uses deterministic cookie contents without granting discoveries. Distinct scanned IDs advance case-2's objective; the qualifying physical cookie becomes gold. Queues, positions, rotations, filters and scanned IDs persist.
- Legacy paid fixed line and queued stock are retained for save compatibility. New construction never buys fixed machinery.
- F9 developer panel (debug builds only): crumbs, knowledge, maximum tools/skills, actual inventory fill, supply, effects, teleport, flight and ×10 production. First command switches to a separate _dev save; restart/Return loads normal progress.
- Flight: WASD, Space up, Shift down. Test progression never funds the ordinary save. User approval/playtest remains pending.

## Cozy assets integrated — 2026-12-07
- Tripo whole cookie is active in hands, legacy conveyor samples and modular devices; split models are used by the existing fracture effect.
- 275000-instance heap uses the 40-triangle proxy (previous procedural mesh: 136 triangles); no detailed mesh per floor cookie.
- Shared cached ArrayMeshes bake GLB node transforms and normalize to the existing 1.24×0.318×0.72 cookie frame/bottom offset -0.085. Both shells use the whole-cookie transform so the fracture remains aligned.
- Physics support bounds derive from the displayed pile mesh. IDs, stock, loot, save format and progression remain unchanged; restored piles recompute contacts.
- Textured models use a matte imported colour material; heap retains per-instance palettes/toasted shading, and gold fragments retain emission.
- Existing procedural audio remains active; SYNTX sound remains pending.
- Windows release export preset includes resources and embeds the PCK. F9 remains debug-only (F5 in editor).
