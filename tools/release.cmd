@echo off
setlocal
node "%~dp0release.js" %*
if errorlevel 1 exit /b 1
node "%~dp0make_manifest.js"
if errorlevel 1 exit /b 1
echo.
echo Next:
echo   git add DarkCarnaval/main.lua manifest.json
echo   git commit -m "Версия ..."
echo   git push origin main