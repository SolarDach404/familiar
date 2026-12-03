@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
title Installation de Familiar Perso
set "QUIET="
if /i "%~1"=="/rebuild" set "QUIET=1"
set "STEP=demarrage"

if not exist "package.json" (
  echo Ce dossier n'est pas le projet complet : package.json est introuvable.
  echo Utilisez le dossier familiar-perso issu de familiar-perso.zip.
  pause
  exit /b 1
)

echo.
echo  ================================================
echo    Installation de Familiar Perso
echo  ================================================
echo.
echo  Ce script installe ce qui manque, puis compile l'application.
echo  Premiere fois : 20 a 40 minutes. Une validation Windows peut s'afficher.
echo.

set "STEP=Node.js"
where node >nul 2>nul
if errorlevel 1 (
  call :needwinget
  if errorlevel 1 exit /b 1
  echo [1/6] Installation de Node.js...
  winget install -e --id OpenJS.NodeJS.LTS --accept-package-agreements --accept-source-agreements
  call :refresh
) else (
  echo [1/6] Node.js : deja installe.
)

set "STEP=Rust"
where cargo >nul 2>nul
if errorlevel 1 (
  call :needwinget
  if errorlevel 1 exit /b 1
  echo [2/6] Installation de Rust...
  winget install -e --id Rustlang.Rustup --accept-package-agreements --accept-source-agreements
  call :refresh
  call rustup default stable
) else (
  echo [2/6] Rust : deja installe.
)

set "STEP=Outils C++"
set "HAVEVS="
set "VSW=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if exist "%VSW%" for /f "usebackq delims=" %%i in (`"%VSW%" -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "HAVEVS=1"
if not defined HAVEVS (
  call :needwinget
  if errorlevel 1 exit /b 1
  echo [3/6] Installation des outils de compilation C++. Tres long, plusieurs Go...
  winget install -e --id Microsoft.VisualStudio.2022.BuildTools --accept-package-agreements --accept-source-agreements --override "--passive --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
) else (
  echo [3/6] Outils C++ : deja installes.
)

set "STEP=WebView2"
reg query "HKLM\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" >nul 2>nul
if errorlevel 1 reg query "HKCU\Software\Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}" >nul 2>nul
if errorlevel 1 (
  call :needwinget
  if errorlevel 1 exit /b 1
  echo [4/6] Installation de WebView2...
  winget install -e --id Microsoft.EdgeWebView2Runtime --accept-package-agreements --accept-source-agreements
) else (
  echo [4/6] WebView2 : deja installe.
)

where node >nul 2>nul || goto :needrestart
where cargo >nul 2>nul || goto :needrestart

set "STEP=npm install"
echo [5/6] Installation des dependances du projet...
call npm.cmd install --no-audit --no-fund
if errorlevel 1 goto :fail

set "STEP=icones"
if not exist "src-tauri\icons\icon.ico" (
  if not exist "icone.png" goto :fail
  call npm.cmd run tauri icon icone.png
  if errorlevel 1 goto :fail
)

set "STEP=compilation"
echo [6/6] Compilation de l'application. Patience...
call npm.cmd run build
if errorlevel 1 goto :fail

echo.
echo  Termine !
if defined QUIET exit /b 0
echo  Pour lancer Familiar Perso : double-clic sur LANCER.bat
echo  L'installeur s'ouvre maintenant si vous voulez l'installer sur ce PC.
for %%f in ("src-tauri\target\release\bundle\nsis\*.exe") do start "" "%%f"
echo.
pause
exit /b 0

:needwinget
where winget >nul 2>nul
if not errorlevel 1 exit /b 0
echo.
echo  Un outil manque et winget est introuvable.
echo  Installez "Programme d'installation d'application" depuis le Microsoft Store,
echo  puis relancez INSTALLER.bat.
pause
exit /b 1

:refresh
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine')+';'+[Environment]::GetEnvironmentVariable('Path','User')"`) do set "PATH=%%i;%PATH%"
exit /b

:needrestart
echo.
echo  Les outils viennent d'etre installes mais Windows ne les voit pas encore.
echo  Fermez cette fenetre, puis double-cliquez de nouveau sur INSTALLER.bat.
pause
exit /b 1

:fail
echo.
echo  Une erreur est survenue a l'etape : %STEP%
echo  Copiez le message d'erreur affiche plus haut et envoyez-le moi.
pause
exit /b 1
