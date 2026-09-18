@echo off
chcp 65001 >nul
cd /d "%~dp0"

echo [1/4] 检查 uv 管理的 Python 3.13 ...
where uv >nul 2>&1
if errorlevel 1 goto :nouv
uv python install 3.13
if errorlevel 1 goto :fail

echo [2/4] 定位基础解释器 ...
rem 只从 uv 的安装目录里挑，绝不能用 uv python find —— 它会优先返回本项目 .venv 的
rem python.exe（--no-project 也拦不住），那样后面 venv --clear 会去删正在运行的自己，报 WinError 5。
set "PYROOT=%UV_PYTHON_INSTALL_DIR%"
if defined PYROOT goto :resolve
for /f "usebackq delims=" %%i in (`uv python dir 2^>nul`) do set "PYROOT=%%i"
if not defined PYROOT goto :badbase

:resolve
set "BASEPY="
for /f "usebackq delims=" %%i in (`powershell -NoProfile -Command "Get-ChildItem -Path (Join-Path $env:PYROOT 'cpython-3.13*\python.exe') -ErrorAction SilentlyContinue | Where-Object { Test-Path (Join-Path $_.DirectoryName 'Lib\os.py') } | Sort-Object FullName | Select-Object -First 1 -ExpandProperty FullName"`) do set "BASEPY=%%i"
if not defined BASEPY goto :badbase
echo %BASEPY% | findstr /i /c:".venv" >nul
if not errorlevel 1 goto :badbase

:checkbase
"%BASEPY%" -c "import encodings, venv" >nul 2>&1
if not errorlevel 1 goto :havebase
echo       现有解释器不可用，重新下载 ...
uv python install --reinstall 3.13
if errorlevel 1 goto :fail
"%BASEPY%" -c "import encodings, venv" >nul 2>&1
if errorlevel 1 goto :badbase

:havebase
echo       基础解释器: %BASEPY%

echo [3/4] 重建虚拟环境 .venv ...
"%BASEPY%" -m venv --clear "%~dp0.venv"
if errorlevel 1 goto :fail

echo [4/4] 安装依赖 (requests / pyyaml) ...
"%~dp0.venv\Scripts\python.exe" -m pip install -U pip
if errorlevel 1 goto :fail
"%~dp0.venv\Scripts\python.exe" -m pip install -r "%~dp0requirements.txt"
if errorlevel 1 goto :fail

"%~dp0.venv\Scripts\python.exe" -c "import requests, yaml" >nul 2>&1
if errorlevel 1 goto :fail

echo.
echo [OK] 环境就绪。IDE 里请选择: .venv\Scripts\python.exe
echo.
pause
exit /b 0

:nouv
echo [X] 未找到 uv 命令。请先安装 uv，或手动准备 Python 3.13 后执行:
echo       python -m venv .venv
echo       .venv\Scripts\python.exe -m pip install -r requirements.txt
echo.
pause
exit /b 1

:badbase
echo [X] 没能定位可用的 Python 3.13 基础解释器。
echo     请手动执行并重试: uv python install --reinstall 3.13
echo.
pause
exit /b 1

:fail
echo.
echo [X] 步骤失败，请把上面的报错发给我。
echo.
pause
exit /b 1
