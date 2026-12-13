# Сканы UI и адресный поиск панелей

Инвентаризация мест, где скрипт обходит Panorama UI/DOM. Цель — не сканировать экран
целиком, а искать конкретную панель по известному id/классу и кешировать промахи.

Актуально на коммит `6dd6443` (ветка `2.6.6`). Номера строк могут смещаться — искать по
именам функций.

## Что уже сделано

| Изменение | Где |
|---|---|
| Свежая сложность: lobby JSON + число из `AscensionLevelBadge.AscensionValue`; чтение только когда пик готов | `difficulty.lua` → `read_fresh` |
| Кеш корня `DotaHud` + негативный кеш отсутствующих панелей (0.5 с) | `modules/selfplay/hud.lua` → `hud_panel` |
| То же для панелей пика/дерева/абилок | `modules/build_stats.lua` → `find` |
| Удалены мёртвые полные обходы `OPEN_LOOSE_AUG_JS` и `toggle_pin_by_slot_js` | `modules/build.lua` |
| Лимит глубины 12 для Aghanim `findByType` | `fight.lua` → `invoker_pick_aghanim` |

## Самые дорогие сканы

| Файл / функция | Что ищет | Как ищет | Частота | Прямой путь |
|---|---|---|---|---|
| `difficulty.lua` `read_badge_difficulty` | число сложности (`AscensionValue`) | прямой путь `DarkCarnivalHeroSelect`/`DarkCarnivalGameHUD` → `AscensionLevelBadge` | ~1/с на пике | прямой id (сделано) |
| `modules/build.lua` `read_shop` | золото, карты, скроллы, LTO, life/reroll, крафты | `each_child` по картам, глубина 14 | 1/с, форс 0.35/с при покупках | корни известны, id карт/строк — нет |
| `modules/build.lua` `read_offer` | имя/цена/скидка/пин/компоненты/примочки карты | обход поддерева карты | на каждую карту | нужны id строк и кнопки пина |
| `modules/build.lua` `read_augment` | название/редкость/строки примочки | обход depth 14 | на примочку/строку | часть id уже используется |
| `modules/build.lua` `gold` | золото | id (`Currency`, `ShopCurrency`…) → обход шапки | до 1/0.8 с | id валюты уже есть; fallback-обход — цена |
| `modules/build.lua` `read_craftable_specials` | контейнеры рецептов | 22 × `FindChildTraverse` + обход depth 4 | 1/с, кеш 0.85 с | id контейнера после дампа |
| `modules/selfplay/hud.lua` `hud_panel` | `DarkCarnivalGameHUD`, `StageObjectiveList`, `CustomUIRoot` | `FindChildTraverse` без негативного кеша | **10 Гц** | кеш промахов (сделано) |
| `modules/build_stats.lua` `find` / `read_pick` | панели пика, дерева, абилок | `FindChildTraverse` + обход `HeroPicker` | 0.75–2 с | кеш промахов (сделано); id карт — нет |
| `modules/tg_party.lua` `read_post_game_ui` | победа/поражение, длительность, урон, игроки | 3 корня, глубина 13, до 1500 узлов | 0.35 с после матча | id контейнера пост-гейма после дампа |
| `modules/autoplay.lua` `READY_BTN_JS` | кнопка Ready | известные id → полный JS-обход depth 11 | до 8 попыток | сначала известные id из Lua |
| `achievements/dashboard.lua` `scan_dashboard` | ачивки/сувениры/реликвии | 4 корня, глубина 14 | только по кнопке | сузить до `AchievementList` + `Tooltips` |
| `achievements/dashboard.lua` `capture_live_tooltip` | активный тултип и его строки | Lua depth 12 + JS depth 10 | 0.65 с вне игры / 2 с в игре | известные id уже есть; кешировать |
| `fight.lua` `invoker_pick_aghanim` | `DOTAAghanimUpgradePicker`, `DOTAAghsStatusDisplay` | JS-обход всего HUD без лимита | при выборе | лимит глубины (сделано) |

## Известные id, которые уже используются

`BasicItemsContainer`, `EnchantmentScrollsContainer`, `LimitedTimeOffersContainer`,
`LifeItem`, `RerollItem`, `ItemComponentContainer`, `InventoryAugmentGrid`,
`InventoryGrid`, `CellSockets`, `AugmentGear`, `AugmentAbilityImage`,
`TitleAugmentDetails`, `HeroPicker`, `TeamPlayers`, `HeroImage`, `Blessings`, `Rows`,
`DarkCarnivalHeroSelect`, `HeroSelectHeader`, `AscensionLevelBadge`, `AscensionValue`,
`abilities`, `AbilityImage`, `StageObjectiveList`,
`DarkCarnivalGameHUD`, `PartyMembers`, `PendingInvitesSection`, `PopupManager`,
`AchievementList`, `AchievementStatusRow`, `DarkCarnivalAchievementTooltip`,
`__dc_ach_bridge`, `DOTAAghanimUpgradePicker`, `DOTAAghsStatusDisplay`,
`UpgradeList`, `ConfirmButton`, `RerollItem`.

## Правила для новых UI-чтений

1. `Panorama.GetPanelByName("DotaHud", false)` — один раз, корень кешировать.
2. Сначала известный id через `FindChildTraverse`; полный обход — только fallback.
3. Промахи кешировать (`false` + TTL 0.3–0.5 с), иначе отсутствующая панель вызывает
   полный обход на каждом тике.
4. Не обходить `CustomUIRoot` / `DotaHud` целиком в `OnFrame`/`OnUpdate`.
5. JS-обходы: обязательный лимит глубины и быстрый путь по известным id.
6. Для каждого нового ридера сначала снять один dev-дамп id/классов нужного поддерева.

## Что нужно для перехода на адресный поиск

Один dev-only дамп (Developer Mode) по корням:

- карточка товара в магазине: id строки, цены, кнопки пина, контейнера компонентов;
- контейнер пост-гейма и его лейблы (урон, босс-урон, лечение, золото);
- бейдж сложности;
- info-кнопка строки достижения;
- кнопка Ready на экране пика.

После дампа заменить обходы на `FindChildTraverse("<id>")` и убрать fallback-обходы.

## Открытые кандидаты (по приоритету)

1. `build.lua`: `read_offer` / `read_augment` / `gold` header fallback / `read_craftable_specials`.
2. `tg_party.lua`: `read_post_game_ui` + `parse_player_column`.
3. `autoplay.lua`: `READY_BTN_JS` — прямые id в Lua до JS.
4. `achievements/dashboard.lua`: сузить `scan_dashboard` до `AchievementList` и `Tooltips`.
5. `build.lua`: `read_grid` — кешировать ячейки/сокеты между чтениями.
