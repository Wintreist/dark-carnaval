@echo off
setlocal
if "%~1"=="" (
  echo Usage: update-upstream.cmd ^<upstream-tag^>
  echo Example: update-upstream.cmd dark-carnival-v2.5.4
  exit /b 1
)
set TAG=%~1
set IMP=import-%TAG%

git fetch upstream --tags --force || exit /b 1

git switch -c %IMP% %TAG% || exit /b 1
git mv dark_carnival/dark_carnival.lua dark_carnival.lua || exit /b 1
git rm -q latest.txt 2>nul
git commit -m "Import upstream %TAG% (root layout)" || exit /b 1

echo.
echo Rebasing our patches onto %IMP% ...
git rebase --onto %IMP% upstream-import main
if errorlevel 1 (
  echo.
  echo Rebase stopped on conflicts. Resolve dark_carnival.lua, then run:
  echo    git add dark_carnival.lua
  echo    git rebase --continue
  echo After it finishes:
  echo    git branch -f upstream-import %IMP%
  echo    node <local-tools>\check2.js
  echo    cmd /c "git format-patch -1 main --stdout ^> patches\dark_carnival-ours.patch"
  echo    copy /Y dark_carnival.lua %%APPDATA%%\<cheat_dir>\scripts\dark_carnival.lua
  exit /b 1
)

git branch -f upstream-import %IMP%
echo.
echo Done: main is now %TAG% + our patches.
echo Next:
echo    node <local-tools>\check2.js
echo    cmd /c "git format-patch -1 main --stdout ^> patches\dark_carnival-ours.patch"
echo    copy /Y dark_carnival.lua %%APPDATA%%\<cheat_dir>\scripts\dark_carnival.lua
