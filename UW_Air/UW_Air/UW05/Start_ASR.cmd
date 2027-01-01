@echo off
setlocal
cd /d "%~dp0"
set "PYTHONUTF8=1"
set "PYTHONNOUSERSITE=1"
set "PYTHONPATH="
chcp 65001 >nul
set "PY=python"
where py >nul 2>nul
if not errorlevel 1 (
    py -3.11 -c "import sys;assert sys.maxsize>2**32" >nul 2>nul
    if not errorlevel 1 set "PY=py -3.11"
)
%PY% -c "import sys; assert sys.version_info[:2]==(3,11) and sys.maxsize>2**32" >nul 2>nul
if errorlevel 1 (
    echo Please install Python 3.11 x64 for Windows with pip.
    goto fail
)
if not exist "asr\.packages\.ready" (
    %PY% -m pip install --no-index --disable-pip-version-check --no-compile --ignore-installed --upgrade --find-links "asr\wheels" --target "asr\.packages" vosk==0.3.45
    if errorlevel 1 goto fail
    type nul > "asr\.packages\.ready"
)
if /i "%~1"=="test" (
    %PY% -B asr\evaluate.py
) else if /i "%~1"=="check" (
    %PY% -B asr\subtitles.py
) else (
    %PY% -B asr\subtitles.py --play
)
if errorlevel 1 goto fail
if "%~1"=="" pause
exit /b 0
:fail
if "%~1"=="" pause
exit /b 1
