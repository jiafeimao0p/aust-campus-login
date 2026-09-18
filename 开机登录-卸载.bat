@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "PY=%~dp0.venv\Scripts\python.exe"

rem Re-entry guard: see 开机登录-安装.bat. Keep rem lines ASCII-only.
if "%~1"=="--elev" goto :elevated

net session >nul 2>&1
if not errorlevel 1 goto :elevated

echo 卸载开机登录服务需要管理员权限，正在请求提权...
powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs -ArgumentList '--elev'"
exit /b 1

:elevated
if not exist "%PY%" goto :novenv
"%PY%" -c "import requests, yaml" >nul 2>&1
if errorlevel 1 goto :badenv
"%PY%" "%~dp0AutoLogin.py" --uninstall-boot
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
