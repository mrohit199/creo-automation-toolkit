@echo off
rem Release Package installer - double-click me.
rem Copies the tool into Creo (Windows asks for administrator rights once) and adds the mapkeys to your config.pro.
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0install.ps1"
