@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
title Familiar Perso
set "EXE=src-tauri\target\release\familiar-perso.exe"

if not exist "package.json" (
  echo Ce dossier n'est pas le projet complet : package.json est introuvable.
  echo Utilisez le dossier familiar-perso issu de familiar-perso.zip.
  pause
  exit /b 1
)

if /i "%~1"=="dev" goto :dev

rem Outils ou dependances manquants : installation complete.
if not exist "node_modules" goto :install
where cargo >nul 2>nul
if errorlevel 1 goto :install

rem Pas encore compile : on compile (version finale, plus rapide a l'usage que le mode dev).
if not exist "%EXE%" goto :rebuild

rem Code plus recent que l'application compilee : on recompile.
powershell -NoProfile -Command "$e=(Get-Item '%EXE%').LastWriteTime; $n=Get-ChildItem 'src','src-tauri\src','src-tauri\Cargo.toml','src-tauri\tauri.conf.json','package.json' -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -gt $e } | Select-Object -First 1; if ($n) { exit 1 } else { exit 0 }"
if errorlevel 1 goto :rebuild

start "" "%EXE%"
exit /b 0

:rebuild
echo Nouvelle version a compiler (quelques minutes)...
call "%~dp0INSTALLER.bat" /rebuild
if errorlevel 1 exit /b 1
if exist "%EXE%" start "" "%EXE%"
exit /b 0

:dev
echo Lancement en mode developpement...
echo Premiere fois : 5 a 10 minutes. Quitter : bouton Quitter ou Ctrl+Alt+Q.
call npm.cmd run dev
echo.
echo Familiar Perso s'est arrete. Si un message d'erreur est affiche plus haut,
echo copiez-le et envoyez-le moi.
pause
exit /b

:install
echo Premiere utilisation : installation des outils necessaires...
call "%~dp0INSTALLER.bat"
exit /b
