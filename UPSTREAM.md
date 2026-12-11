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
| `backup-main-2.5.4` | снимок `main` до перехода на 2.5.5 (для истории) |
| `patches/dark_carnival-ours.patch` | текущий кумулятивный патч наших правок (`git diff` / `git apply`) |
| теги `dark-carnival-vX.Y.Z` | официальные версии автора |

Файл автора в его репозитории лежит в `dark_carnival/dark_carnival.lua`.
В нашем репозитории — в корне: `dark_carnival.lua` (так его ждёт чит).

## Как обновить (полный цикл)

```bat
git fetch upstream --tags --force
update-upstream.cmd dark-carnival-v2.5.5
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
cmd /c "git diff upstream-import main -- dark_carnival.lua > patches\dark_carnival-ours.patch"
:: задеплоить в чит
copy /Y dark_carnival.lua <cheat_dir>\scripts\dark_carnival.lua
```

Затем удалить временную ветку импорта: `git branch -D import-<tag>`.

## Презентационная версия (для авторов)

Ветка `presentation` собрана от чистого upstream 2.5.5 и содержит только
выбранные доработки:

1. Снайпер + Training Scope (авто-добивание, стаки/урон, резерв маны,
   приоритет примочек) + правки общего кастера для снайпера;
2. Legion Commander (follow при готовой ульте, стойка в арене Gladiators Unite,
   на босс-этапах LC/арена игнорируются);
3. управление призывами/клонами/иллюзиями (Control Units);
4. чужие безымянные ордера не блокируют Self-Play (порядок героев уже есть
   в upstream 2.5.5, поэтому отдельная правка не нужна);
5. фарм билетов Dark Carnival (опрос акта/инвентаря, сортировка авто-пика).

Патч: `patches/dark_carnival-presentation.patch` — применяется к чистому
upstream 2.5.5. Готовый файл: `git show presentation:dark_carnival.lua`.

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

- удержание открытого выхода: защёлки, уход при HP ≤ 30%, 2+ союзниках за дверью,
  R'shan у двери, без лута под давлением; в последние секунды — приоритет входа;
- R'shan = `npc_dota_cosmic_roshan` (включая dormant): не цель, проход в дверь,
  спринт от зоны захвата;
- Снайпер + Training Scope (только Sniper): авто-добивание капитанов, учёт стаков
  и урона, резерв маны под Assassinate, приоритет примочек Assassinate и Training
  Scope, Aghanim's Scepter как core, редкая/легендарная примочка вместо нового
  сувенира у Door Prize/Crumpy;
- общий кастер: Assassinate только по боссам; Shrapnel раскладывается по разным
  кучам, Take Aim не жмётся при врагах ближе ~700;
- Legion Commander: follow при готовой ульте, стойка в арене Gladiators Unite,
  на босс-этапах LC/арена игнорируются;
- управление призывами/клонами/иллюзиями (Control Units);
- Rolling Globe: самостоятельный сбор attribute-томов и сердец с уклонением;
- выход в центр арены после кнопок/airlock; после ревайва у выхода — возврат в центр;
- магазин: кэш craft-контейнера, rate-limit текстового скана, `[ShopDiag]` под Perf Log;
- исправлен порядок героев в авто-пике; чужие безымянные ордера не блокируют Self-Play;
- фарм билетов Dark Carnival: опрос выбранного акта (`active_season_id`) и его
  `token_inventory` через `CMsgClientToGCOverworldGetUserData`; переключатель
  «Фармить дефицитные билеты» над списком героев выбирает из отмеченных героя
  с самыми дефицитными билетами (маппинг герой→билеты из
  `darkcarnival_act1/act2.vdata`);
- диагностика `[State]`/`[Rshan]` только под Debug Log.
