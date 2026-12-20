@echo off
title OCS AI Answer Helper - Setup

set LOG_FILE=%~dp0start_log.txt
echo ============================================= >"%LOG_FILE%"
echo   OCS Startup Log                        >>"%LOG_FILE%"
echo   %DATE% %TIME%                          >>"%LOG_FILE%"
echo ============================================= >>"%LOG_FILE%"

echo =============================================
echo   OCS AI Answer Helper - Setup Guide
echo =============================================
echo.

echo [STEP 0] Script started >>"%LOG_FILE%"

setlocal enabledelayedexpansion

REM ====== 1. Python Path Detection ======
echo [1/4] Python Path Setup...
echo [STEP 1] Detecting Python... >>"%LOG_FILE%"
set PYTHON=

REM Auto-detect common Python paths (single-line if, no brackets, most robust)
echo     Checking common paths...
echo [STEP 1] Auto detect... >>"%LOG_FILE%"

if exist "C:\Users\HP\AppData\Local\Programs\Python\Python313\python.exe" set PYTHON=C:\Users\HP\AppData\Local\Programs\Python\Python313\python.exe
if exist "C:\Users\HP\AppData\Local\Programs\Python\Python312\python.exe" set PYTHON=C:\Users\HP\AppData\Local\Programs\Python\Python312\python.exe
if exist "C:\Python313\python.exe" set PYTHON=C:\Python313\python.exe
if exist "C:\Python312\python.exe" set PYTHON=C:\Python312\python.exe

REM Dynamic check under current user's LOCALAPPDATA (works on any machine)
if exist "%LOCALAPPDATA%\Programs\Python\Python313\python.exe" set PYTHON=%LOCALAPPDATA%\Programs\Python\Python313\python.exe
if exist "%LOCALAPPDATA%\Programs\Python\Python312\python.exe" set PYTHON=%LOCALAPPDATA%\Programs\Python\Python312\python.exe
if exist "%LOCALAPPDATA%\Programs\Python\Python311\python.exe" set PYTHON=%LOCALAPPDATA%\Programs\Python\Python311\python.exe

if not "!PYTHON!"=="" (
    echo     [OK] Python found: !PYTHON!
    echo [OK] Auto detect: !PYTHON! >>"%LOG_FILE%"
    goto :PY_VALIDATE
)

REM Auto-detect failed, ask for manual input
echo     [X] Auto detect failed, please enter path manually
echo [STEP 1] Auto detect failed >>"%LOG_FILE%"

:ASK_PYTHON
echo.
echo     Please enter Python path (e.g. C:\Python313\python.exe)
echo     Or enter a directory path (will auto-add python.exe)
echo     (Leave empty or enter 0 to exit)
echo.
set /p PYTHON_PATH="Path: "
echo [INPUT] PYTHON_PATH = "!PYTHON_PATH!" >>"%LOG_FILE%"

if "!PYTHON_PATH!"=="" goto :EXIT_NO_PATH
if "!PYTHON_PATH!"=="0" goto :EXIT_NO_PATH

echo !PYTHON_PATH! | findstr /i "\.exe$" >nul
if !errorlevel! neq 0 (
    if exist "!PYTHON_PATH!\python.exe" (
        set PYTHON=!PYTHON_PATH!\python.exe
        echo     [OK] Auto-completed python.exe
        echo [OK] Auto-completed: !PYTHON! >>"%LOG_FILE%"
        goto :PY_VALIDATE
    )
)

if exist "!PYTHON_PATH!" (
    set PYTHON=!PYTHON_PATH!
    echo     [OK] Valid path
    echo [OK] Manual input: !PYTHON! >>"%LOG_FILE%"
    goto :PY_VALIDATE
)

echo     [X] Invalid path, please try again
echo [X] Invalid: "!PYTHON_PATH!" >>"%LOG_FILE%"
goto :ASK_PYTHON

:EXIT_NO_PATH
echo [X] No path or cancelled >>"%LOG_FILE%"
echo.
echo [X] Exiting
pause
exit /b 1

:PY_VALIDATE
REM Make sure PYTHON is actually set and the file exists
if "!PYTHON!"=="" goto :ASK_PYTHON
if not exist "!PYTHON!" goto :ASK_PYTHON
echo [STEP 1] Python OK: !PYTHON! >>"%LOG_FILE%"
echo     [OK] Python ready
echo.

REM ====== 2. Check Dependencies ======
echo [2/4] Checking dependencies...
echo [STEP 2] Check playwright >>"%LOG_FILE%"

"!PYTHON!" "%~dp0_check_deps.py" >"%TEMP%\ocs_deps_check.txt" 2>&1
echo [STEP 2] _check_deps.py exit code: !errorlevel! >>"%LOG_FILE%"

set /p DEPS_STATE=<"%TEMP%\ocs_deps_check.txt"
echo [STEP 2] DEPS_STATE = [!DEPS_STATE!] >>"%LOG_FILE%"

if "!DEPS_STATE!"=="missing" goto :INSTALL_DEPS

echo     [OK] playwright already installed
echo [STEP 2] OK >>"%LOG_FILE%"
goto :DEPS_DONE

:INSTALL_DEPS
echo     [X] Missing dependencies (playwright, requests), installing...
echo [STEP 2.1] Installing playwright+requests... >>"%LOG_FILE%"
"!PYTHON!" -m pip install playwright requests -i https://pypi.tuna.tsinghua.edu.cn/simple
echo [STEP 2.1] pip exit: !errorlevel! >>"%LOG_FILE%"
if !errorlevel! neq 0 (
    echo     [X] pip install failed, retrying...
    echo [STEP 2.2] pip retry... >>"%LOG_FILE%"
    "!PYTHON!" -m pip install playwright requests
    echo [STEP 2.2] pip retry exit: !errorlevel! >>"%LOG_FILE%"
)
echo     Installing browser engine (first time, please wait)...
echo [STEP 2.3] Installing chromium... >>"%LOG_FILE%"
"!PYTHON!" -m playwright install chromium
echo [STEP 2.3] chromium done >>"%LOG_FILE%"

:DEPS_DONE
echo.

REM ====== 3. Select Backend ======
echo [3/4] Choose answer backend:
echo [STEP 3] Select backend >>"%LOG_FILE%"
echo.
echo     1 - DeepSeek Web (needs account, free)
echo     2 - Ollama Local (needs local setup)
echo     3 - Doubao Web (needs login, free)
echo     4 - ModelScope API (free token, no browser)
echo.
set /p BACKEND="Enter number (1/2/3/4): "
echo [INPUT] BACKEND = "!BACKEND!" >>"%LOG_FILE%"

REM ---- Ask port (multi-instance support) ----
set PORT=8080
echo.
set /p PORT_INPUT="Enter service port (default 8080, e.g. 8080/8081/8082): "
if not "%PORT_INPUT%"=="" (
    set PORT=%PORT_INPUT%
)
echo [INPUT] PORT = "!PORT!" >>"%LOG_FILE%"

if "%BACKEND%"=="1" goto :BACKEND_DEEPSEEK
if "%BACKEND%"=="2" goto :BACKEND_OLLAMA
if "%BACKEND%"=="3" goto :BACKEND_DOUBAO
if "%BACKEND%"=="4" goto :BACKEND_MODELSCOPE

echo [X] Invalid input: "!BACKEND!" >>"%LOG_FILE%"
echo.
echo [X] Invalid input, please enter 1, 2, 3 or 4
pause
exit /b 1

REM ====== ModelScope ======
:BACKEND_MODELSCOPE
echo [STEP 4] ModelScope >>"%LOG_FILE%"
echo.
echo     [OK] Selected ModelScope API backend
echo.
echo [4/4] Checking token...
"!PYTHON!" "%~dp0_check_modelscope.py" >"%TEMP%\ocs_ms_token.txt" 2>nul
set /p MS_STATE=<"%TEMP%\ocs_ms_token.txt"
echo [TOKEN] ModelScope: "!MS_STATE!" >>"%LOG_FILE%"
if "!MS_STATE!"=="ok" goto :MS_START

echo     [X] ModelScope token not configured
echo.
echo     Get free token: https://modelscope.cn/my/myaccesstoken
echo     (Login modelscope.cn, create access token, copy ms-... here)
echo.
set /p MS_TOKEN="Paste your token: "
echo [INPUT] MS_TOKEN = "!MS_TOKEN!" >>"%LOG_FILE%"
if "!MS_TOKEN!"=="" goto :MS_START
"!PYTHON!" "%~dp0_check_modelscope.py" "!MS_TOKEN!" >"%TEMP%\ocs_ms_token.txt" 2>nul
set /p MS_STATE=<"%TEMP%\ocs_ms_token.txt"
echo [TOKEN] After save: "!MS_STATE!" >>"%LOG_FILE%"
if "!MS_STATE!"=="ok" goto :MS_START
echo     [X] Token invalid, but service will still start (check modelscope_token.txt later)

:MS_START
echo.
echo ============================================
echo  Starting ModelScope API backend...
echo ============================================
echo [START] app.py (ModelScope) >>"%LOG_FILE%"
echo.
"!PYTHON!" "%~dp0app.py" --mode modelscope --port !PORT!
echo [EXIT] app.py exited >>"%LOG_FILE%"
pause
exit /b 0

REM ====== DeepSeek ======
:BACKEND_DEEPSEEK
echo [STEP 4] DeepSeek >>"%LOG_FILE%"
echo.
echo     [OK] Selected DeepSeek Web backend
echo.
echo [4/4] Checking login status...
"!PYTHON!" "%~dp0_check_login.py" >"%TEMP%\ocs_login_check.txt" 2>nul
set /p LOGIN_STATE=<"%TEMP%\ocs_login_check.txt"
echo [LOGIN] DeepSeek: "!LOGIN_STATE!" >>"%LOG_FILE%"
if "!LOGIN_STATE!"=="need_login" goto :DEEPSEEK_LOGIN
echo     [OK] DeepSeek login detected
goto :DEEPSEEK_START

:DEEPSEEK_LOGIN
echo     [X] DeepSeek login not detected
echo.
echo     Step 1: Starting Edge browser (will open DeepSeek login page)
pause
echo [STEP 4.1] Starting browser >>"%LOG_FILE%"
start "" msedge --user-data-dir="%~dp0edge_profile" --no-first-run "https://chat.deepseek.com"
echo.
echo     Step 2: Login to your DeepSeek account in the browser
echo     Step 3: Close the browser after login, then press any key here
pause
echo     [OK] Login status saved
echo [OK] DeepSeek login done >>"%LOG_FILE%"
echo     [INFO] Closing Edge background processes to release profile lock...
taskkill /f /im msedge.exe >nul 2>&1
echo [OK] Edge processes closed >>"%LOG_FILE%"

:DEEPSEEK_START
echo.
echo ============================================
echo  Starting DeepSeek backend...
echo ============================================
echo [START] app.py (DeepSeek) >>"%LOG_FILE%"
echo.
"!PYTHON!" "%~dp0app.py" --port !PORT!
echo [EXIT] app.py exited >>"%LOG_FILE%"
pause
exit /b 0

REM ====== Ollama ======
:BACKEND_OLLAMA
echo [STEP 4] Ollama >>"%LOG_FILE%"
echo.
echo     [OK] Selected Ollama local backend
echo.
echo [4/4] Checking Ollama status...
curl -s http://localhost:11434 >nul 2>&1
if %errorlevel% neq 0 goto :OLLAMA_NOT_RUNNING

echo     [OK] Ollama is running
echo [OK] Ollama running >>"%LOG_FILE%"
"!PYTHON!" "%~dp0_check_ollama.py" >"%TEMP%\ocs_ollama_models.txt" 2>nul
set /p OLLAMA_MODELS=<"%TEMP%\ocs_ollama_models.txt"
if "!OLLAMA_MODELS!"=="none" goto :OLLAMA_NO_MODELS
echo     [OK] Available models: %OLLAMA_MODELS%
echo [OK] Models: %OLLAMA_MODELS% >>"%LOG_FILE%"
goto :OLLAMA_START

:OLLAMA_NOT_RUNNING
echo     [X] Ollama is not running
echo     If Ollama is installed, start it from the Start Menu
echo [X] Ollama not running >>"%LOG_FILE%"
pause
goto :OLLAMA_START

:OLLAMA_NO_MODELS
echo     [X] No models found
echo     Please run: ollama pull qwen2.5:7b
echo [X] Ollama no models >>"%LOG_FILE%"
pause

:OLLAMA_START
echo.
echo ============================================
echo  Starting Ollama backend...
echo ============================================
echo [START] app.py (Ollama) >>"%LOG_FILE%"
echo.
"!PYTHON!" "%~dp0app.py" --mode ollama --port !PORT!
echo [EXIT] app.py exited >>"%LOG_FILE%"
pause
exit /b 0

REM ====== Doubao ======
:BACKEND_DOUBAO
echo [STEP 4] Doubao >>"%LOG_FILE%"
echo.
echo     [OK] Selected Doubao Web backend
echo.
echo [4/4] Checking login status...
"!PYTHON!" "%~dp0_check_login.py" >"%TEMP%\ocs_login_check.txt" 2>nul
set /p LOGIN_STATE=<"%TEMP%\ocs_login_check.txt"
echo [LOGIN] Doubao: "!LOGIN_STATE!" >>"%LOG_FILE%"
if "!LOGIN_STATE!"=="need_login" goto :DOUBAO_LOGIN
echo     [OK] Doubao login detected
goto :DOUBAO_START

:DOUBAO_LOGIN
echo     [X] Doubao login not detected
echo.
echo     Step 1: Starting Edge browser (will open Doubao login page)
pause
echo [STEP 4.1] Starting browser >>"%LOG_FILE%"
start "" msedge --user-data-dir="%~dp0edge_profile" --no-first-run "https://www.doubao.com/chat"
echo.
echo     Step 2: Login to your Doubao account in the browser
echo     Step 3: Close the browser after login, then press any key here
pause
echo     [OK] Login status saved
echo [OK] Doubao login done >>"%LOG_FILE%"
echo     [INFO] Closing Edge background processes to release profile lock...
taskkill /f /im msedge.exe >nul 2>&1
echo [OK] Edge processes closed >>"%LOG_FILE%"

:DOUBAO_START
echo.
echo     [INFO] Releasing any Edge profile locks...
taskkill /f /im msedge.exe >nul 2>&1
echo.
echo ============================================
echo  Starting Doubao backend...
echo ============================================
echo [START] app.py (Doubao) >>"%LOG_FILE%"
echo.
"!PYTHON!" "%~dp0app.py" --mode doubao --port !PORT!
echo [EXIT] app.py exited >>"%LOG_FILE%"
pause
exit /b 0
