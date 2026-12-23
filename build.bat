@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"
echo [1/2] 正在打包图形界面版...
pyinstaller -F -w -n "WeChat-Multi-Open" --hidden-import psutil src\wechat_multi.py
if errorlevel 1 goto :err
echo [2/2] 正在打包命令行版...
pyinstaller -F -n "wxmulti" --hidden-import psutil src\wechat_multi.py
if errorlevel 1 goto :err
echo.
echo 打包完成：dist\WeChat-Multi-Open.exe 和 dist\wxmulti.exe
exit /b 0
:err
echo 打包失败，请检查 Python / PyInstaller 是否已安装。
pause
exit /b 1