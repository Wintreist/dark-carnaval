@echo off
setlocal
if "%~1"=="" (
  echo Usage: update-upstream.cmd ^<upstream-tag^>
  echo Example: update-upstream.cmd dark-carnival-v2.5.6
  exit /b 1
)
set TAG=%~1

git fetch upstream --tags --force || exit /b 1

echo.
echo === upstream: upstream-import -^> %TAG% ===
git --no-pager diff --stat upstream-import %TAG% -- dark_carnival/dark_carnival.lua
echo.
git diff upstream-import %TAG% -- dark_carnival/dark_carnival.lua > upstream-diff.txt
echo Full diff saved to upstream-diff.txt
echo.
echo Next:
echo   1. review upstream-diff.txt
echo   2. port the relevant changes into DarkCarnaval/ modules
echo   3. bump DC_VERSION in DarkCarnaval\main.lua
echo   4. deploy scripts\dark_carnival.lua, scripts\script_updater.lua, scripts\DarkCarnaval\
echo   5. regenerate manifest.json
echo   6. git branch -f upstream-import %TAG%
