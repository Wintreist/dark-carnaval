# Модульная версия Dark Carnival

## Раскладка

```text
%cheat_dir%/
  scripts/
    dark_carnival.lua          -- bootstrap: версия, __require, ENV, сборка On*-колбэков
  dc_modules/
    dc_menu.lua                -- меню
    dc_shared.lua              -- общий blackboard
    dc_net.lua                 -- CustomGameEvent / base64 / KV
    dc_item_ids.lua            -- ID предметов
    dc_hero_plan.lua           -- планы героев
    dc_fight.lua               -- общий бой/касты/предметы
    dc_stats.lua               -- dc-build-brain
    dc_updater.lua             -- обновление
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

Почему модули не в `scripts/`: чит автоматически загружает `scripts/*.lua` как
самостоятельные скрипты. Если положить туда модули с `On*`-колбэками, они
зарегистрируются второй раз. `scripts/` — только точка входа; `dc_modules/`
подключается через `require`.

`require("dc_modules.dc_menu")` работает потому, что `package.path` чита
включает `%cheat_dir%/?.lua`.

## Как устроен модуль

Каждый файл возвращает фабрику:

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

Bootstrap создаёт общий `ENV` и подключает модули:

```lua
__loaders["assets.dc_menu"] = function() return require("dc_modules.dc_menu")(ENV) end
__modules[#__modules + 1] = {"selfplay", require("dc_modules.modules.selfplay")(ENV)}
```

## Обновление одного файла

В `dc_modules/dc_updater.lua`:

```lua
check_for_updates(script_name, current_version, remote_url_file_version, remote_url_new_script, done)
```

- читает `remote_url_file_version` (содержимое — строка версии);
- если версия равна `current_version`, возвращает `latest`;
- иначе скачивает `remote_url_new_script`, делает `.backup`, пишет `.tmp`
  и атомарно заменяет целевой файл.

Пример:

```lua
check_for_updates(
    "scripts/dark_carnival.lua",
    "2.5.5",
    "https://example.com/dc/latest.txt",
    "https://example.com/dc/dark_carnival.lua",
    function(ok, reason, version)
        Log.Write("update: " .. tostring(ok) .. " " .. tostring(reason) .. " " .. tostring(version))
    end
)
```

## Обновление main + всех модулей

Манифест `manifest.json`:

```json
{
  "version": "2.5.6",
  "base": "https://example.com/dc/dark-carnival-v2.5.6/",
  "files": [
    {"target": "scripts/dark_carnival.lua", "source": "dark_carnival.lua"},
    {"target": "dc_modules/dc_menu.lua", "source": "dc_modules/dc_menu.lua"},
    {"target": "dc_modules/dc_fight.lua", "source": "dc_modules/dc_fight.lua"},
    {"target": "dc_modules/modules/selfplay.lua", "source": "dc_modules/modules/selfplay.lua"}
  ]
}
```

Вызов:

```lua
dc_update_all(manifest_url, DC_VERSION, function(ok, reason, version)
    Log.Write("update all: " .. tostring(ok) .. " " .. tostring(reason))
end)
```

`dc_update_all`:

1. скачивает манифест и сравнивает `version` с текущей;
2. последовательно скачивает все `files`;
3. проверяет main (`DC_VERSION` + `return suite`) и модули (`return function`);
4. делает `.backup`, пишет `.tmp`, заменяет файл;
5. после успеха вызывает `Engine.ReloadScriptSystem()` через `U.reload_at`.

Пути `target` — относительно `%cheat_dir%` (например, `scripts/dark_carnival.lua`
и `dc_modules/...`).

## Настройка автообновления

В `configs/dc_updater.ini`:

```ini
manifest_url=https://example.com/dc/manifest.json
```

Если `manifest_url` задан, кнопка «Проверить» и авто-проверка используют
`dc_update_all`. Если пуст — остаётся старая GitHub-логика (обновляет только
один файл, без `dc_modules`).

## Выпуск новой версии

1. Поднять `DC_VERSION` в `scripts/dark_carnival.lua`.
2. Положить в тег/папку `dark_carnival.lua` и всю папку `dc_modules/`.
3. Сгенерировать `manifest.json`: `version` = `DC_VERSION`, `base` = URL
   тега/папки, `files` = все файлы, которые должны обновиться.
4. Опубликовать `manifest.json`.
5. В игре: **Обновления → Проверить** (или дождаться авто-проверки).

Если добавился новый модуль — обязательно добавь его в `files` манифеста.
