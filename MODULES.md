# Dark Carnival — модульная версия

## Раскладка

```text
%cheat_dir%/scripts/
  dark_carnival.lua              -- entry: return require("DarkCarnaval.main")
  script_updater.lua             -- универсальный updater для любых скриптов

  DarkCarnaval/
    main.lua                     -- bootstrap: версия, __require, ENV, сборка колбэков
    menu.lua                  -- меню
    shared.lua                -- общий blackboard
    net.lua                   -- CustomGameEvent / base64 / KV
    item_ids.lua              -- ID предметов
    hero_plan.lua             -- планы героев
    fight.lua                 -- общий бой/касты/предметы
    stats.lua                 -- dc-build-brain
    modules/
      selfplay.lua
      autoplay.lua
      combo.lua
      sniper.lua
      build.lua
      stats.lua
      updater.lua
      helper.lua
```

`scripts/dark_carnival.lua` — единственный файл, который чит загружает сам.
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

## Универсальный updater

`script_updater.lua` не знает про Dark Carnival. Он умеет:

```lua
local updater = require("script_updater")

updater.check_for_updates(
    target_path,
    current_version,
    remote_url_file_version,
    remote_url_new_script,
    done,
    validate
)

updater.update_all(manifest_url, current_version, done, validate)
```

`done(ok, reason, version)` вызывается по завершении.
`validate(target, body)` — необязательная проверка скачанного файла.

`update_all` скачивает манифест, сравнивает `version`, затем обновляет все
файлы из `files`, делает `.backup`, пишет `.tmp`, атомарно заменяет и после
успеха перезагружает скрипты через `Engine.ReloadScriptSystem()`.

### Манифест

```json
{
  "version": "2.5.6",
  "base": "https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/",
  "files": [
    {"target": "scripts/dark_carnival.lua", "source": "scripts/dark_carnival.lua"},
    {"target": "scripts/DarkCarnaval/main.lua", "source": "scripts/DarkCarnaval/main.lua"},
    {"target": "scripts/DarkCarnaval/menu.lua", "source": "scripts/DarkCarnaval/menu.lua"},
    {"target": "scripts/DarkCarnaval/fight.lua", "source": "scripts/DarkCarnaval/fight.lua"},
    {"target": "scripts/script_updater.lua", "source": "script_updater.lua"},
    {"target": "scripts/DarkCarnaval/modules/selfplay.lua", "source": "scripts/DarkCarnaval/modules/selfplay.lua"}
  ]
}
```

`target` — путь относительно `%cheat_dir%`. `source` — путь относительно
`base`. Обычно они совпадают, если релизная папка повторяет структуру чита.

### Включение

`configs/dc_updater.ini`:

```ini
manifest_url=https://raw.githubusercontent.com/Wintreist/dark-carnaval/main/manifest.json
```

Репозиторий: `https://github.com/Wintreist/dark-carnaval`.

Если `manifest_url` пуст, кнопка «Проверить» пишет, что манифест не задан,
и ничего не скачивает.

## Выпуск новой версии

1. Поднять `DC_VERSION` в `DarkCarnaval/main.lua`.
2. Сложить релиз с той же структурой:
   ```text
   dark_carnival.lua
   DarkCarnaval/main.lua
   DarkCarnaval/...lua
   DarkCarnaval/modules/...lua
   ```
3. Сгенерировать `manifest.json`: `version` = `DC_VERSION`, `base` = URL
   релизной папки, `files` = все файлы, которые должны обновиться.
4. Опубликовать `manifest.json`.
5. В игре: **Обновления → Проверить** (или дождаться авто-проверки).

Если добавился новый модуль — добавь его в `files` манифеста.
