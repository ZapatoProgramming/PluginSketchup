@echo off
rem Instala SketchUp Agent Bridge en OpenCode. Abrelo con doble clic.
chcp 65001 >nul
cd /d "%~dp0"

where node >nul 2>nul
if errorlevel 1 (
  echo Falta Node.js. Descarga la version LTS de https://nodejs.org, instalala
  echo y vuelve a abrir este archivo.
  start "" "https://nodejs.org/es/download"
) else (
  node "archivos\instalar.mjs"
)

echo.
pause
