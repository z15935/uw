@echo off
cd /d "%~dp0"
..\runtime\python.exe -B verify.py
pause
