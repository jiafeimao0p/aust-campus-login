@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "PY=%~dp0.venv\Scripts\python.exe"
if not exist "%PY%" goto :novenv
"%PY%" -c "import requests, yaml" >nul 2>&1
if errorlevel 1 goto :badenv
"%PY%" -c "from AutoLogin import disable_keepalive; ok, msg = disable_keepalive(); print(msg)"
echo.
pause
exit /b 0

:novenv
echo [X] 缺少虚拟环境: %PY%
echo     请先双击「安装依赖.bat」重建环境。
echo.
pause
exit /b 1

:badenv
echo [X] 虚拟环境已损坏（缺依赖或解释器失效）: %PY%
echo     请双击「安装依赖.bat」重建环境。
echo.
pause
exit /b 1
