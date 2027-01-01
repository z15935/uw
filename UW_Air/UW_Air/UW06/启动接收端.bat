@echo off
cd /d "%~dp0"
title Sonar06 - Receiver
runtime\python.exe -B server.py
if errorlevel 1 pause
