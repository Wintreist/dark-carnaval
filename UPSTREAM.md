# Обновления upstream

Наши правки хранятся отдельно от кода автора: мы не «перезаписываем новую версию
своим файлом», а переносим один патч на новый тег upstream через git.

## Что где лежит

| Что | Значение |
|---|---|
| `upstream` (remote) | `https://github.com/vovchikscripts/dark-carnival-update.git` |
| `main` | актуальный upstream + наши правки |
| `upstream-import` | коммит «Импорт upstream X» (файл приведён к корню репо), база для rebase |
| `ours-2.5.1` | старый снимок 2.5.1 + наши правки (для истории) |
| `patches/dark_carnival-ours.patch` | текущий патч наших правок в формате `git am` / `git apply` |
| теги `dark-carnival-vX.Y.Z` | официальные версии автора |

Файл автора в его репозитории лежит в `dark_carnival/dark_carnival.lua`.
В нашем репозитории — в корне: `dark_carnival.lua` (так его ждёт чит).

## Как обновить (полный цикл)

```bat
git fetch upstream --tags --force
update-upstream.cmd dark-carnival-v2.5.4
```

Скрипт `update-upstream.cmd`:

1. создаёт ветку `import-<tag>` из тега автора;
2. переносит файл в корень (`git mv`) и удаляет `latest.txt`;
3. делает коммит «Импорт upstream …»;
4. запускает `git rebase --onto import-<tag> upstream-import main` —
   то есть переносит наш единственный патч на новый upstream.

Если rebase остановился на конфликтах:

```bat
:: правим dark_carnival.lua, убираем маркеры <<<<<<< ======= >>>>>>>
git add dark_carnival.lua
git rebase --continue
```

После успеха:

```bat
git branch -f upstream-import import-<tag>
:: проверка синтаксиса
node <local-tools>\check2.js
:: пересобрать патч-файл
cmd /c "git format-patch -1 main --stdout > patches\dark_carnival-ours.patch"
:: задеплоить в чит
copy /Y dark_carnival.lua <cheat_dir>\scripts\dark_carnival.lua
```

Затем удалить временную ветку импорта: `git branch -D import-<tag>`.

## ВАЖНО: автообновление в чите

Встроенный автообновлятор (меню **Обновления → Автообновление**) заменяет
`scripts\dark_carnival.lua` официальной версией и **стирает наши правки**.
Именно это произошло при выходе 2.5.4.

Рекомендуется:

- выключить «Автообновление» в меню чита;
- обновляться только через этот репозиторий и деплоить собранный `main`.

Если автообновление остаётся включённым, после каждого апдейта нужно заново
применить патч (повторить цикл выше) и задеплоить файл.

## Наши правки (что внутри патча)

- удержание открытого выхода (защёлки, HP ≤ 30%, R'shan, союзники);
- R'shan = `npc_dota_cosmic_roshan` (включая dormant) + диагностика `[Rshan]`;
- Снайпер: Assassinate только с примочкой; общий кастер — только по боссам;
- не уступать «внешнему доджеру» безымянным ордерам чужих скриптов;
- сход с плит при старте раунда;
- heartbeat `[State]` для диагностики залипаний;
- из авто-пика убрана логика билетов.
