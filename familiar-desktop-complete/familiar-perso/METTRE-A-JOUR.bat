@echo off
chcp 65001 >nul
setlocal EnableExtensions
cd /d "%~dp0"
title Mise a jour de Familiar Perso

rem Utilisation : double-clic (cherche mise-a-jour.zip a cote de ce fichier)
rem ou glisser-deposer un zip de mise a jour sur ce fichier.
set "FP_ZIP=%~1"
if "%FP_ZIP%"=="" set "FP_ZIP=%~dp0mise-a-jour.zip"
set "FP_DEST=%~dp0"

if not exist "package.json" (
  echo Ce dossier n'est pas le projet complet : package.json est introuvable.
  pause
  exit /b 1
)
if not exist "%FP_ZIP%" (
  echo Fichier de mise a jour introuvable : %FP_ZIP%
  echo Placez mise-a-jour.zip dans ce dossier, ou glissez-le sur METTRE-A-JOUR.bat.
  pause
  exit /b 1
)

echo Sauvegarde de src et src-tauri\src dans le dossier "sauvegardes"...
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $d=$env:FP_DEST; $b=Join-Path $d ('sauvegardes\'+(Get-Date -Format 'yyyyMMdd-HHmm')); New-Item -ItemType Directory $b -Force | Out-Null; Copy-Item (Join-Path $d 'src') (Join-Path $b 'src') -Recurse; Copy-Item (Join-Path $d 'src-tauri\src') (Join-Path $b 'src-tauri-src') -Recurse"
if errorlevel 1 (
  echo La sauvegarde a echoue : mise a jour annulee, rien n'a ete modifie.
  pause
  exit /b 1
)

echo Application de la mise a jour...
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; $t=Join-Path $env:TEMP 'fp-maj'; Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue; Expand-Archive -LiteralPath $env:FP_ZIP -DestinationPath $t -Force; $c=@(Get-ChildItem $t); if ($c.Count -eq 1 -and $c[0].PSIsContainer) { $s=$c[0].FullName } else { $s=$t }; Copy-Item (Join-Path $s '*') -Destination $env:FP_DEST -Recurse -Force; Remove-Item $t -Recurse -Force"
if errorlevel 1 (
  echo La copie a echoue. Vos anciens fichiers sont dans le dossier "sauvegardes".
  pause
  exit /b 1
)

echo Mise a jour appliquee. Recompilation...
call "%~dp0INSTALLER.bat" /rebuild
if errorlevel 1 exit /b 1
if exist "src-tauri\target\release\familiar-perso.exe" start "" "src-tauri\target\release\familiar-perso.exe"
exit /b 0
