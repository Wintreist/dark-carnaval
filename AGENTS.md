# AGENTS.md — правила проекта Dark Carnival

## 1. Что это за проект

Модульная версия скрипта Dark Carnival для Umbrella Cheat (Dota 2).

- Наш репозиторий: `https://github.com/Wintreist/dark-carnaval`
- Upstream авторов: `https://github.com/vovchikscripts/dark-carnival-update`
- Файл автора: `dark_carnival/dark_carnival.lua`
- Ветка для работы и релизов: `main`

Мы **не** перезаписываем новую версию авторов своим файлом. При выходе upstream
сравниваем теги и переносим нужные изменения в соответствующие модули.

## 2. Раскладка репозитория

```text
DarkCarnaval.lua              -- entry, который загружает чит
script_updater.lua            -- универсальный updater (не привязан к DC)
manifest.json                 -- манифест автообновления
DarkCarnaval/
  main.lua                    -- bootstrap: DC_VERSION, ENV, сборка On*-колбэков
  menu.lua                    -- меню/вкладки
  shared.lua                  -- общий blackboard
  net.lua                     -- CustomGameEvent / base64 / KV
  item_ids.lua                -- ID предметов
  hero_plan.lua               -- планы героев
  fight.lua                   -- общий бой/касты/предметы
  hero_brains.lua             -- профильные мозги 29 героев (порт upstream v3.0)
  reactive.lua                -- 60 Гц слой сейвов/диспелов (порт upstream v3.0)
  team.lua                    -- роли/формация 4-ботов (порт upstream v3.0)
  dev.lua                     -- общий Developer Mode gate + логи
  difficulty.lua              -- сложность (lobby JSON + AscensionLevelBadge)
  stats_data.lua              -- dc-build-brain
  update.lua                  -- панель обновлений + MANIFEST_URL
  modules/
    selfplay.lua
    autoplay.lua
    build.lua
    build_stats.lua           -- отрисовка статистики героев/дерева
    tg_party.lua              -- Telegram и пати
    first_run.lua             -- стартовые настройки Umbrella
    achievements/             -- ачивки/сувениры/реликвии
      store.lua               -- состояние + кэш dc_ach_cache.json
      tracker.lua             -- сувениры/реликвии/Diff 5+
      dashboard.lua           -- сканы Dashboard и (i)-тултипов
      data.lua                -- сборка assets.ach
      ui.lua                  -- меню, статусы, очередь тултипов
      main.lua                -- OnGCMessage/OnFrame/OnUpdate/OnGameEnd
    heroes/                   -- герой-специфичная логика
      main.lua                -- реестр всех героев (подключается из main.lua)
      base.lua                -- базовый класс поведения героя
      tank_base.lua           -- базовый класс танков
      sniper.lua              -- Assassinate: шестерёнка у «Скилы в бою»
      arc_warden.lua          -- Flux/Magnetic Field/Spark Wraith/Runic Infusion + Tempest Double
      troll_warlord.lua       -- Battle Trance только при HP < 40%
      venomancer.lua          -- Gale/Snakekiss/Plague Ward/Noxious Plague
      kunkka.lua              -- Torrent/Tidebringer/Ghost Ship; X Marks never
      axe.lua                 -- танк: врыв в толпу, Berserker's Call, Culling Blade
      legion_commander.lua    -- танк: Overwhelming Odds, Press the Attack, арена ульты
      timbersaw.lua           -- наследует танковое поведение
      mars.lua                -- наследует танковое поведение
docs/
  MODULES.md                  -- устройство модулей и updater
  UPSTREAM.md                 -- процесс обновления upstream
  DARK_CARNIVAL_API.md        -- API билетов/актов
tools/
  make_manifest.js            -- чистый JSON-манифест
  make_manifest.cmd
  update-upstream.cmd         -- diff upstream-версий
```

Имена файлов внутри `DarkCarnaval/` — короткие, без приставки `dc_`.
Callback-модули лежат только в `DarkCarnaval/modules/`.

## 3. Как работает загрузка

- Чит автоматически загружает только верхний уровень `scripts/*.lua`.
  Подпапки `scripts/` **не** сканируются.
- Поэтому entry `DarkCarnaval.lua` обязателен, но он должен оставаться тонким:
  ```lua
  local ok, suite = pcall(require, "DarkCarnaval.main")
  if ok and type(suite) == "table" then return suite end
  return {}
  ```
- `require("DarkCarnaval.menu")` работает, потому что `package.path` чита
  включает `scripts/?.lua`.
- `_G` в песочнице скрыт (`nil`). Не использовать `_G.X`; прямые глобальные
  имена и `require` работают.
- `loadfile`, `dofile`, `load` недоступны. Не строить на них загрузку кода.
- `io.open` доступен для чтения/записи файлов.

## 4. Правила модулей

Каждый модуль возвращает фабрику:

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

- `DarkCarnaval/main.lua` создаёт `ENV` и передаёт его модулям.
- Библиотеки подключаются через `__require("assets.menu")`,
  `__require("assets.fight")` и т.д. (ключи `assets.*`).
- Callback-модули подключаются в `main.lua` через
  `require("DarkCarnaval.modules.<name>")(ENV)`.
- Одна зона ответственности на модуль. Не возвращать монолит.
- Не добавлять `dc_` к именам файлов внутри `DarkCarnaval/`.

## 5. Логи

- Диагностические логи пишутся **только при включённом Developer Mode**:
  ```lua
  Menu.Find("SettingsHidden", "", "", "", "Main", "Developer Mode")
  ```
- `[Tickets]`, `[DCAutoplay]`, `[DarkCarnaval] suite loaded`,
  `[script_updater] ...` — только под Developer Mode.
- Ошибки загрузки/обновления можно писать всегда, но без спама.
- Не добавлять периодические логи в обычном режиме.

## 6. Билеты Dark Carnival

- `CMsgDOTAGetEventPoints` должен содержать `account_id`.
  Без него GC отдаёт пустой ответ (level 0, нет `active_season_id`).
- `account_id` вычисляется из текущей Steam-сессии:
  ```lua
  GC.GetSteamID() - 76561197960265728
  ```
  и кэшируется после первого успешного получения. Никогда не хардкодить.
- Активный акт: `active_season_id` из ответа.
- Инвентарь билетов: `CMsgClientToGCOverworldGetUserData`
  с `overworld_id`:
  - сезон 1 → 11
  - сезон 2 → 12
- Запросы событийные: старт, выбор героя, конец матча, переключение тумблера,
  ответ GC. Без постоянного polling.
- Если ответ по очкам не пришёл после reload, используется backoff-ретрай
  (1/2/5/10/15 секунд, затем раз в 15 секунд), пока `gc.known` не станет true.
- Последний известный сезон кэшируется в `dc_tickets/season` и используется
  сразу, чтобы overworld-запрос не ждал ответа GC. Ответ GC корректирует его,
  если акт сменился.

## 7. Автообновление

- `script_updater.lua` — универсальный модуль:
  `check_for_updates`, `update_all`, `attach`, `tick`.
  Внутри не должно быть Dark Carnival-специфики.
- Виджет обновления создаёт сам `script_updater.attach({ parent = group, ... })`.
- URL и манифест зашиты в `DarkCarnaval/update.lua`:
  ```lua
  local MANIFEST_URL = "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json"
  ```
- `manifest.json` содержит:
  - `version`
  - `base`
  - `repo`, `ref`
  - `directories` — папки, которые надо синхронизировать
  - `files` — только файлы вне директорий (entry и `script_updater.lua`)
- Для `directories` updater запрашивает GitHub tree API:
  ```text
  https://api.github.com/repos/OWNER/REPO/git/trees/REF?recursive=1
  ```
  Поэтому **не** нужно перечислять файлы `DarkCarnaval/` в манифесте и
  **не** нужен `tree.json`.
- JSON генерируется только через `tools/make_manifest.js` / `.cmd`
  (`JSON.stringify(..., 2)`). Не генерировать манифест PowerShell-ом.
- Если версия в манифесте равна `DC_VERSION`, обновления нет.
- При ошибке обновления выполняется автоматический откат: `.backup`
  возвращаются на место, новые файлы удаляются, reload не вызывается.
- После успешного обновления всех файлов `.backup` удаляются.
- После успешного обновления вызывается `Engine.ReloadScriptSystem()`.

## 8. Релиз новой версии

1. Поднять версию:
   ```powershell
   .\tools\release.cmd
   ```
   По умолчанию поднимается только последнее число (patch):
   `2.6.0 -> 2.6.1`. Minor/major (`2.7+`) — только с прямого разрешения:
   ```powershell
   .\tools\release.cmd 2.7.0 --allow-minor
   ```
2. Скрипт сам обновляет `DC_VERSION` в `DarkCarnaval/main.lua` и
   перегенерирует `manifest.json`.
3. Проверить синтаксис всех Lua-файлов.
4. Закоммитить и запушить `DarkCarnaval/main.lua`, `manifest.json` и код.
5. Создать и запушить тег `v<version>`:
   ```bash
   git tag v2.6.1
   git push origin v2.6.1
   ```
   GitHub Actions `.github/workflows/release.yml` соберёт один релизный ассет:
   - `dark-carnaval-v<version>.zip` — `DarkCarnaval.lua` + `script_updater.lua`
     + `DarkCarnaval/`.
6. Для ручной установки: скачать полный zip и распаковать в
   `<cheat_dir>/scripts/`, заменив старые файлы.
7. Задеплоить в чит (если обновляешь локально):
   ```text
   scripts/DarkCarnaval.lua
   scripts/script_updater.lua
   scripts/DarkCarnaval/...
   ```
8. Перезагрузить скрипты в чите.

Локальная сборка тех же архивов:

```powershell
.\tools\package_release.ps1
```

`dist/` в `.gitignore`.

Для реального обновления версия в манифесте должна отличаться от
`DC_VERSION` у клиента.

## 9. Обновление upstream

```bat
git fetch upstream --tags --force
tools\update-upstream.cmd dark-carnival-vX.Y.Z
```

Скрипт сохраняет diff в `upstream-diff.txt` и ничего не применяет.
Дальше:

1. разобрать diff;
2. перенести изменения в соответствующие файлы `DarkCarnaval/`;
3. если upstream уже реализовал нашу логику — оставить его вариант;
4. если у upstream этого нет — оставить нашу реализацию;
5. поднять `DC_VERSION`, собрать манифест, задеплоить;
6. зафиксировать базу:
   ```bat
   git branch -f upstream-import dark-carnival-vX.Y.Z
   ```

Не перезаписывать наши файлы новым монолитом авторов.
`upstream-diff.txt` не коммитить.

## 10. Git и коммиты

- Identity для коммитов:
  ```text
  Wintreist <49996562+Wintreist@users.noreply.github.com>
  ```
- Не коммитить настоящее имя/почту. Проверять:
  ```bash
  git log --format='%an <%ae>'
  ```
- Сообщения коммитов — по-русски, кратко и по делу.
- Не коммитить временные пробники и логи.
- `patches/` и `presentation/` больше не нужны; не восстанавливать.
- Перед пушем проверять `git status` и синтаксис.

## 11. Проверка перед деплоем

- Синтаксис Lua: проверить локальным Lua-парсером. Путь к локальным
  инструментам не хранить в репозитории.
- Для `DarkCarnaval.lua` и модулей нет `return nil`/пустого чанка.
- `manifest.json` валиден и содержит актуальный `version`.
- Новые файлы внутри `DarkCarnaval/` не требуют ручного добавления в манифест:
  они попадут через `directories` при следующем обновлении.
- После деплоя в логе (Developer Mode) должно быть:
  ```text
  loaded userscripts: DarkCarnaval.lua
  script_updater.lua
  [DarkCarnaval] suite loaded, version ...
  ```

## 12. Чего не делать

- Не делать новый монолит.
- Не добавлять `dc_` к библиотечным файлам в `DarkCarnaval/`.
- Не хардкодить `account_id` и не убирать его из `CMsgDOTAGetEventPoints`.
- Не добавлять логи вне Developer Mode.
- Не генерировать `manifest.json` через PowerShell `ConvertTo-Json`.
- Не поднимать minor/major версию без прямого разрешения. По умолчанию
  `tools\release.cmd` поднимает только patch.
- Не возвращать `tree.json` и не перечислять файлы `DarkCarnaval/` в манифесте.
- Не коммитить `upstream-diff.txt`, пробники и локальные бэкапы.
- Не коммитить абсолютные локальные пути (`D:\...`, `C:\Users\...`),
  настоящее имя/почту и account_id.
- Не пушить от имени с настоящим именем/почтой.
