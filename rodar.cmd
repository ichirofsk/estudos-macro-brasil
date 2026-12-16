@echo off
REM Roda o fluxo do Caderno Macro sem precisar mudar a ExecutionPolicy do Windows.
REM Exemplos:  rodar.cmd -Modo noticias    rodar.cmd -Modo briefing -Publicar
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0herdr\scripts\rodar-fluxo.ps1" %*
