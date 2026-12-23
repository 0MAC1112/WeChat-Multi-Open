@echo off
chcp 65001 >nul
title WeChat Multi-Open
set "N=2"
set "EXE=C:\Program Files\Tencent\Weixin\Weixin.exe"
if not exist "%EXE%" set "EXE=C:\Program Files (x86)\Tencent\Weixin\Weixin.exe"
if not exist "%EXE%" set "EXE=C:\Program Files (x86)\Tencent\WeChat\WeChat.exe"
if not exist "%EXE%" set "EXE=C:\Program Files\Tencent\WeChat\WeChat.exe"
if not exist "%EXE%" goto :noexe
tasklist /FI "IMAGENAME eq Weixin.exe" 2>nul | findstr /I /C:"Weixin.exe" >nul
if not errorlevel 1 goto :running
echo [..] 正在同时启动 %N% 个微信...
for /L %%i in (1,1,%N%) do start "" "%EXE%"
echo [OK] 已启动 %N% 个微信，稍等几秒扫码登录即可。
timeout /t 3 >nul
exit /b 0

:running
echo [ERR] 微信正在运行，请先完全退出微信后再运行本脚本。
echo       推荐使用 微信多开器.exe，它会自动退出当前微信再启动。
pause
exit /b 1

:noexe
echo [ERR] 没有找到微信: "%EXE%"
echo       请用记事本打开本文件，把 EXE 改成你的 Weixin.exe 实际路径。
pause
exit /b 1
