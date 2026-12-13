# Dark Carnival — модульная версия

## Раскладка

```text
%cheat_dir%/scripts/
  DarkCarnaval.lua               -- entry: return require("DarkCarnaval.main")
  script_updater.lua             -- универсальный updater для любых скриптов

  DarkCarnaval/
    main.lua                     -- bootstrap: версия, __require, ENV, сборка колбэков
    menu.lua                  -- меню
    shared.lua                -- общий blackboard
    net.lua                   -- CustomGameEvent / base64 / KV
    item_ids.lua              -- ID предметов
    hero_plan.lua             -- планы героев
    fight.lua                 -- общий бой/касты/предметы
    dev.lua                   -- общий Developer Mode gate + логи
    difficulty.lua            -- сложность (lobby JSON + AscensionLevelBadge)
    stats_data.lua            -- dc-build-brain
    update.lua                -- панель обновлений + MANIFEST_URL
    modules/
      selfplay/
        main.lua                    -- bootstrap: собирает DCSP и подключает под-модули
        ui.lua                      -- тексты и меню Self-Play
        state.lua                   -- run, now/log/hot_log, perf-счётчики, set_task
        dodger.lua                  -- координация со встроенным доджером Umbrella
        orders.lua                  -- ордера, move_to, walk_to, диалоги
        hud.lua                     -- HUD-цели, события, level-up
        world.lua                   -- сканы мира, A*, дроп, аванпосты, диалоги
        combat.lua                  -- боевой шаг, касты, додж, spotlight
        objectives.lua              -- опциональные цели
        sideshows.lua               -- Globe/Rope/Cannon/Brawl и сбор наград
        brain.lua                   -- stage_step, think, питомцы, On*-колбэки
      autoplay.lua
      build.lua
      build_stats.lua
      achievements/           -- ачивки: состояние, трекер, Dashboard-скан, меню
        store.lua             -- состояние + кэш dc_ach_cache.json
        tracker.lua           -- сувениры/реликвии/Diff 5+
        dashboard.lua         -- сканы Dashboard и (i)-тултипов
        data.lua              -- сборка assets.ach
        ui.lua                -- меню, статусы, очередь тултипов
        main.lua              -- OnGCMessage/OnFrame/OnUpdate/OnGameEnd
      tg_party.lua            -- Telegram и пати
      first_run.lua           -- стартовые настройки Umbrella
      heroes/                 -- герой-специфичная логика
        main.lua              -- реестр героев, подключается одним модулем из main.lua
        base.lua              -- базовый класс поведения героя (общие методы + переопределения)
        tank_base.lua         -- базовый класс танков: врыв в толпу, приоритет капитанов
        sniper.lua            -- Assassinate: шестерёнка у «Скилы в бою»
        arc_warden.lua        -- Flux/Magnetic Field/Spark Wraith/Runic Infusion + Tempest Double
        troll_warlord.lua     -- Battle Trance только при HP < 40%
        venomancer.lua        -- Gale/Snakekiss/Plague Ward/Noxious Plague
        kunkka.lua            -- Torrent/Tidebringer positioning/Ghost Ship; X Marks never
        axe.lua               -- танк: врывается в толпу, Berserker's Call, Culling Blade; <40% HP отходит
        legion_commander.lua  -- танк: Overwhelming Odds, Press the Attack, арена Gladiators Unite
        timbersaw.lua         -- наследует танковое поведение
        mars.lua              -- наследует танковое поведение
```

`modules/heroes/tank_base.lua` наследует обычный `base.lua` и задаёт повышенные параметры
для танков (`engage_mult`, `kite_hp`, `kite_close_mult`) и общий `attack_step`, который
врывается в самую плотную толпу, приоритетно бьёт капитанов/героев/боссов и отходит ниже
40% HP. Axe, Legion Commander, Timbersaw и Mars создают поведение через
`TankBase.new({...})` и переопределяют только свои способности/особые состояния (например,
удержание арены у Legion Commander).

`modules/heroes/base.lua` — базовый класс поведения. Общий бой, автокаст, движение и
удержание позиции остаются в `combat.lua`; герой создаёт экземпляр
`Base.new({...})`, переопределяет только нужные методы (`kite_hp`, `engage_mult`,
`kite_close_mult`, `attack_step`, `idle_step`) и регистрирует его через
`fight.register_hero_behavior()`. `fight.hero_behavior(hero)` возвращает активное
поведение; `combat.lua` применяет его пороги и отдаёт `attack_step` управление
позиционированием в бою. Старые герой-модули с `fight.register_ability_hook(...)`
продолжают работать без миграции.

`scripts/DarkCarnaval.lua` — единственный файл, который чит загружает сам.
Подпапки `scripts/` он **не** сканирует (проверено), поэтому entry обязателен,
но он занимает 3 строки:

```lua
return require("DarkCarnaval.main")
```

`require("DarkCarnaval.dc_menu")` работает потому, что `package.path` чита
включает `scripts/?.lua`.

## Как устроен модуль

Библиотеки и callback-модули возвращают фабрику:

```lua
return function(env)
    local __require = env.require
    local __reset_pchan = env.reset_pchan
    local __hero_channel_like = env.hero_channel_like
    local DC_VERSION = env.version

    local module = {}
    -- ...
    return module
end
```

`main.lua` создаёт общий `ENV` и подключает всё через `require`.

## Self-Play и DCSP

`modules/selfplay/main.lua` — тонкий загрузчик. Он создаёт таблицу `DCSP`, кладёт в неё
общие библиотеки (`fight`, `shared`, `ui`, `PAGES`, …) и последовательно
подключает под-модули из `modules/selfplay/`:

```lua
load("state")
load("dodger")
load("orders")
load("hud")
load("world")
load("combat")
load("objectives")
load("sideshows")
load("brain")
```

Каждый под-модуль — фабрика `function(env, DCSP)`. Всё, что нужно другим
модулям, экспортируется в `DCSP` в конце модуля:

```lua
DCSP.run = run
DCSP.now = now
DCSP.combat_step = combat_step
```

Внутри модуля собственные функции остаются локальными и вызывают друг друга
напрямую; обращения к чужим модулям идут через `DCSP.<name>`. Изменяемые
разделяемые значения (`path_length`, `walk_to`, `fight_step`, `sustain`,
`pick_skirt_detour`) пишутся и читаются только через `DCSP`, чтобы не
рассинхронизировать локальную копию и `DCSP`.

Порядок загрузки важен: модуль может пользоваться только тем, что уже
экспортировали предыдущие модули. Новый под-модуль добавляется в конец списка
`load(...)` и получает `DCSP` первым аргументом.

## Герой-модули

Файлы в `DarkCarnaval/modules/heroes/` содержат только логику конкретного героя
и подключаются из `main.lua`:

- `fight.register_ability_hook(pattern, cast)` — точное поведение способности
  (Arc Warden: Flux только по капитанам+, Magnetic Field под союзников,
  Spark Wraith только в толпу 5+ монстров, Runic Infusion под себя).
- `shared.hero_unit_steps` — контроллеры подконтрольных юнитов (Tempest Double).
- `shared.hero_idle_steps` — проактивные касты вне боя (Runic Infusion).

Хуки героев вызываются раньше общей эвристики `fight.cast_spell`, поэтому
герой-специфичные правила не дублируются в общем боевом коде.

## Универсальный updater

`script_updater.lua` не знает про Dark Carnival. Он сам создаёт виджет
обновления в переданной группе меню и умеет обновлять файлы/директории.

```lua
local updater = require("script_updater")
local T = updater.texts()          -- RU/EN тексты по языку чита

local group = PAGES.group(PAGES.shop, "Updates")
group:ForceLocalization(T.group)

local widget = updater.attach({
    parent = group,                -- CMenuGroup, куда положить виджет
    name = "MyScript",             -- для логов
    manifest_url = "...",
    current_version = "1.2.3",
    config = "my_script",          -- optional: ключ для времени последней проверки
})

-- в OnUpdateEx:
widget:tick()
```

Тексты, switch / label / button и дефолтная валидация уже внутри
`script_updater`. `updater.texts()` отдаёт локализованную таблицу для заголовка
группы. `texts` можно передать только если нужен кастомный набор.

`attach` создаёт виджет в `parent` и возвращает `widget` с методами `:check()`
и `:tick()`. Вызов `widget:tick()` из `OnUpdateEx` перезагружает скрипты после
успешного обновления и раз в час запускает проверку.

Также доступны:

```lua
updater.check_for_updates(target_path, current_version, version_url, script_url, done, validate)
updater.update_all(manifest_url, current_version, done, validate, name)
```

`done(ok, reason, version)` вызывается по завершении.
`validate(target, body)` — необязательная проверка скачанного файла.

`update_all` скачивает манифест, сравнивает `version`, обновляет `files`
и целые `directories`, делает `.backup`, пишет `.tmp`, атомарно заменяет и
после успеха перезагружает скрипты через `Engine.ReloadScriptSystem()`.
При ошибке выполняется откат: `.backup` возвращаются на место, новые файлы
удаляются. После успешного обновления всех файлов `.backup` удаляются.

### Манифест

```json
{
  "version": "2.5.6",
  "base": "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/",
  "repo": "Wintreist/dark-carnaval",
  "ref": "main",
  "directories": [
    {"source": "DarkCarnaval", "target": "scripts/DarkCarnaval"}
  ],
  "files": [
    {"target": "scripts/DarkCarnaval.lua", "source": "DarkCarnaval.lua"},
    {"target": "scripts/script_updater.lua", "source": "script_updater.lua"}
  ]
}
```

`files` — явные пары. `directories` — директории: updater запрашивает
GitHub tree API:

```text
https://api.github.com/repos/OWNER/REPO/git/trees/REF?recursive=1
```

и берёт все `blob`-пути с префиксом `source/`, раскладывая их в `target/`.
Поэтому новые файлы внутри `DarkCarnaval/` не нужно вручную добавлять в
манифест — достаточно перегенерировать манифест и запушить код.

`repo`/`ref` можно не указывать: для `raw.githubusercontent.com` updater
выведет их из `base`. GitHub API работает без токена; для приватного
репозитория понадобился бы токен, которого у чита нет.

`target` — путь относительно `%cheat_dir%`. `source` — путь относительно
`base`. Обычно они совпадают, если релизная папка повторяет структуру чита.

### URL и манифест

URL зашит в `DarkCarnaval/update.lua`:

```lua
local MANIFEST_URL = "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json"
```

`DarkCarnaval/update.lua` только создаёт группу меню и вызывает
`script_updater.attach(...)`. Никакого `configs/dc_updater.ini` не нужно.
Если версия в манифесте совпадает с `DC_VERSION`, панель пишет
«последняя версия». Репозиторий: `https://github.com/Wintreist/dark-carnaval`.

## Выпуск новой версии

1. Поднять версию:
   ```powershell
   .\tools\release.cmd
   ```
   По умолчанию меняется только patch: `2.6.0 -> 2.6.1`.
   Minor/major (`2.7+`) — только с прямого разрешения:
   ```powershell
   .\tools\release.cmd 2.7.0 --allow-minor
   ```
2. Скрипт сам обновляет `DC_VERSION` в `DarkCarnaval/main.lua` и
   перегенерирует `manifest.json` (чистый JSON с двумя пробелами).
3. Проверить синтаксис.
4. Закоммитить и запушить `DarkCarnaval/main.lua`, `manifest.json` и код.
5. Создать и запушить тег:
   ```bash
   git tag v2.6.1
   git push origin v2.6.1
   ```
   GitHub Actions `.github/workflows/release.yml` соберёт один ассет релиза:
   - `dark-carnaval-v<version>.zip` — `DarkCarnaval.lua` + `script_updater.lua`
     + `DarkCarnaval/`.
6. Для ручной установки: скачать полный zip и распаковать в
   `<cheat_dir>/scripts/`, заменив старые файлы.
7. В игре: **Обновления → Проверить** (или дождаться авто-проверки).

Локальная сборка тех же архивов:

```powershell
.\tools\package_release.ps1
```

`dist/` в `.gitignore`.
