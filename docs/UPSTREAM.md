# Обновление upstream

Патч-файлов больше нет. Наш код — модульная сборка:

```text
scripts/DarkCarnaval.lua       -- entry
scripts/script_updater.lua     -- универсальный updater
scripts/DarkCarnaval/
  main.lua                     -- bootstrap
  menu.lua, shared.lua, net.lua, item_ids.lua, hero_plan.lua, fight.lua, dev.lua, difficulty.lua, stats_data.lua, ach.lua, update.lua
  modules/selfplay/main.lua, selfplay/state.lua, selfplay/world.lua, selfplay/brain.lua, ...
  modules/autoplay.lua, build.lua, build_stats.lua, achievements.lua, tg_party.lua, first_run.lua
  modules/heroes/sniper.lua, arc_warden.lua, troll_warlord.lua, venomancer.lua, kunkka.lua
```

Когда выходит новая версия автора, мы **сравниваем два тега upstream** и переносим
нужные изменения в соответствующие модули. Никакого `git rebase` патча и никакой
перезаписи наших файлов монолитом.

## Что где лежит

| Что | Значение |
|---|---|
| `upstream` (remote) | `https://github.com/vovchikscripts/dark-carnival-update.git` |
| `main` | наша модульная сборка |
| `upstream-import` | последний импортированный тег автора (база для сравнения) |
| теги `dark-carnival-vX.Y.Z` | официальные версии автора |

Файл автора лежит в его репозитории по пути
`dark_carnival/dark_carnival.lua`. У нас он разложен по `DarkCarnaval/`.

## Как обновить

```bat
git fetch upstream --tags --force
tools\update-upstream.cmd dark-carnival-v2.5.6
```

`tools\update-upstream.cmd`:

1. делает `git fetch upstream --tags --force`;
2. показывает `--stat` различий между `upstream-import` и новым тегом;
3. сохраняет полный diff в `upstream-diff.txt`;
4. ничего не применяет и не перезаписывает.

Дальше вручную:

1. открыть `upstream-diff.txt` и разобрать изменения автора;
2. перенести нужное в наши модули:

   | Что изменилось у автора | Куда переносить |
   |---|---|
   | меню, вкладки, локализация | `DarkCarnaval/menu.lua` и тексты в модулях |
   | общий blackboard/runtime | `DarkCarnaval/shared.lua` |
   | CustomGameEvent, base64, KV | `DarkCarnaval/net.lua` |
   | ID предметов | `DarkCarnaval/item_ids.lua` |
   | планы героев | `DarkCarnaval/hero_plan.lua` |
   | бой, касты, предметы | `DarkCarnaval/fight.lua` |
   | статистика dc-build-brain | `DarkCarnaval/stats_data.lua` |
   | Self-Play | `DarkCarnaval/modules/selfplay/` (main.lua + под-модули) |
   | выбор героя, Ready, билеты, выход | `DarkCarnaval/modules/autoplay.lua` |
   | Sniper / Assassinate капитанов | `DarkCarnaval/modules/heroes/sniper.lua` (шестерёнка у «Скилы в бою») |
   | Arc Warden | `DarkCarnaval/modules/heroes/arc_warden.lua` |
   | Troll Warlord | `DarkCarnaval/modules/heroes/troll_warlord.lua` |
   | Venomancer | `DarkCarnaval/modules/heroes/venomancer.lua` |
   | Kunkka | `DarkCarnaval/modules/heroes/kunkka.lua` |
   | Build Helper, магазин | `DarkCarnaval/modules/build.lua` |
   | панель статистики | `DarkCarnaval/modules/build_stats.lua` |
   | панель обновлений | `DarkCarnaval/update.lua` |
   | достижения, сувениры, реликвии | `DarkCarnaval/ach.lua`, `DarkCarnaval/modules/achievements.lua` |
   | Telegram и пати | `DarkCarnaval/modules/tg_party.lua` |

3. поднять `DC_VERSION` в `DarkCarnaval/main.lua`;
4. проверить синтаксис;
5. задеплоить в чит:
   ```text
   scripts/DarkCarnaval.lua
   scripts/script_updater.lua
   scripts/DarkCarnaval/...
   ```
6. после переноса зафиксировать новую базу:
   ```bat
   git branch -f upstream-import dark-carnival-v2.5.6
   ```

## Автообновление

Автообновление нашей сборки идёт через `script_updater.lua` и `manifest.json`,
а не через встроенный автообновлятор чита. Подробности — в `MODULES.md`.

Встроенное **Обновления → Автообновление** лучше держать выключенным: оно
заменяет официальный скрипт и не знает про нашу сборку `DarkCarnaval/`.
