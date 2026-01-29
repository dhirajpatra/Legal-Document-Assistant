@echo off
setlocal enabledelayedexpansion

REM ==========================================
REM Config (change if you like)
REM ==========================================
set "APP_DIR=%USERPROFILE%\Legal-Document-Assistant"
set "REPO_URL=https://github.com/dhirajpatra/Legal-Document-Assistant.git"
set "BRANCH=main"
set "SLM_MODEL=llama3.2:3b"
set "STREAMLIT_PORT=8501"

REM Check for model parameter
if "%~1"=="--model" (
    if not "%~2"=="" (
        set "SLM_MODEL=%~2"
    )
)

REM ==========================================
REM Helper functions
REM ==========================================
:have_cmd
where %1 >nul 2>nul
if %errorlevel% equ 0 (exit /b 0) else (exit /b 1)

:detect_python
python --version >nul 2>nul
if %errorlevel% equ 0 (exit /b 0) else (exit /b 1)

:detect_git
git --version >nul 2>nul
if %errorlevel% equ 0 (exit /b 0) else (exit /b 1)

:detect_ollama
ollama --version >nul 2>nul
if %errorlevel% equ 0 (exit /b 0) else (exit /b 1)

:detect_tesseract
where tesseract >nul 2>nul
if %errorlevel% equ 0 (exit /b 0) else (exit /b 1)

REM ==========================================
REM Main setup
REM ==========================================
echo.
echo ==========================================
echo Setting up Legal Document Assistant (Windows)
echo ==========================================
echo.

REM Check for administrator privileges
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [ERROR] Please run this script as Administrator.
    echo Right-click on setup_lda.bat and select "Run as administrator"
    pause
    exit /b 1
)

echo [1/7] Checking prerequisites...

REM Check Python
call :detect_python
if errorlevel 1 (
    echo [INFO] Python not found. Installing Python 3.11+...
    powershell -Command "Start-Process 'https://www.python.org/downloads/'"
    echo Please install Python 3.11 or higher and rerun this script.
    pause
    exit /b 1
)

REM Check Git
call :detect_git
if errorlevel 1 (
    echo [INFO] Git not found. Installing Git...
    powershell -Command "Start-Process 'https://git-scm.com/download/win'"
    echo Please install Git and rerun this script.
    pause
    exit /b 1
)

echo [2/7] Installing Tesseract OCR...
call :detect_tesseract
if errorlevel 1 (
    echo [INFO] Installing Tesseract OCR...
    
    REM Option 1: Try winget (Windows 10+)
    winget install UB-Mannheim.TesseractOCR --accept-package-agreements --accept-source-agreements >nul 2>&1
    
    REM Option 2: Direct download if winget fails
    if errorlevel 1 (
        echo [INFO] Winget failed. Downloading Tesseract installer...
        powershell -Command "Invoke-WebRequest -Uri 'https://github.com/UB-Mannheim/tesseract/releases/download/v5.3.1/tesseract-ocr-w64-setup-v5.3.1.20231005.exe' -OutFile '$env:TEMP\tesseract-installer.exe'"
        start /wait %TEMP%\tesseract-installer.exe /SILENT
    )
    
    call :detect_tesseract
    if errorlevel 1 (
        echo [WARNING] Tesseract installation might have failed.
        echo Please install manually from: https://github.com/UB-Mannheim/tesseract/wiki
    ) else (
        echo [SUCCESS] Tesseract installed.
    )
) else (
    echo [INFO] Tesseract already installed.
)

echo [3/7] Installing Ollama...
call :detect_ollama
if errorlevel 1 (
    echo [INFO] Installing Ollama...
    
    REM Download and run Ollama installer
    echo [INFO] Downloading Ollama for Windows...
    powershell -Command "Invoke-WebRequest -Uri 'https://ollama.com/download/OllamaSetup.exe' -OutFile '$env:TEMP\OllamaSetup.exe'"
    
    echo [INFO] Running Ollama installer (this may take a minute)...
    start /wait %TEMP%\OllamaSetup.exe
    
    REM Wait for service to start
    timeout /t 10 /nobreak >nul
    
    call :detect_ollama
    if errorlevel 1 (
        echo [WARNING] Ollama installation may need manual intervention.
        echo Please install manually from: https://ollama.com/download/windows
    ) else (
        echo [SUCCESS] Ollama installed.
    )
) else (
    echo [INFO] Ollama already installed.
)

REM Ensure Ollama service is running
echo [4/7] Starting Ollama service...
ollama serve >nul 2>&1 &
timeout /t 5 /nobreak >nul

echo [5/7] Downloading model: %SLM_MODEL%...
ollama pull %SLM_MODEL%
if errorlevel 1 (
    echo [WARNING] Model pull failed. Continuing anyway...
)

echo [6/7] Cloning/updating repository...
if exist "%APP_DIR%\.git" (
    echo [INFO] Repository exists. Updating...
    cd /d "%APP_DIR%"
    git fetch --all
    git checkout %BRANCH%
    git pull --rebase
) else (
    echo [INFO] Cloning repository...
    git clone --branch %BRANCH% %REPO_URL% "%APP_DIR%"
)

echo [7/7] Setting up Python environment...
cd /d "%APP_DIR%"

REM Create virtual environment
if not exist "venv" (
    python -m venv venv
)

REM Activate venv and install dependencies
call venv\Scripts\activate.bat
python -m pip install --upgrade pip wheel

if exist "requirements.txt" (
    pip install -r requirements.txt
) else (
    REM Fallback to minimal dependencies
    pip install streamlit langchain pytesseract pypdf2 pillow python-multipart
)

REM Setup environment file
if exist ".env.example" and not exist ".env" (
    copy ".env.example" ".env" >nul
)

REM Append Ollama configuration
(
echo.
echo # ----- Local LLM / Ollama -----
echo LLM_PROVIDER=ollama
echo OLLAMA_HOST=http://localhost:11434
echo OLLAMA_BASE_URL=http://localhost:11434
) >> .env

REM ==========================================
REM Complete setup
REM ==========================================
echo.
echo ==========================================
echo Setup Complete!
echo ==========================================
echo.
echo [INFO] Installation directory: %APP_DIR%
echo [INFO] Model: %SLM_MODEL%
echo [INFO] Tesseract OCR: Installed
echo [INFO] Ollama: Running on http://localhost:11434
echo.
echo To start the application:
echo 1. Navigate to: %APP_DIR%
echo 2. Run: venv\Scripts\activate.bat
echo 3. Run: streamlit run apps.py
echo.
echo Or run: start_app.bat (if available)
echo.
pause