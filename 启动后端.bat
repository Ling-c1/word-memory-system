@echo off
chcp 65001 >nul
title 单词记忆系统 - 后端服务
cd /d "%~dp0server"

echo ============================================================
echo   英语单词记忆系统 - 后端服务启动
echo ============================================================
echo.

REM 检查 MySQL 是否在运行
sc query MySQL | find "RUNNING" >nul
if errorlevel 1 (
    echo [警告] MySQL 服务未运行，请先启动 MySQL
    echo.
)

REM 显示本机局域网 IP，手机 App 的「服务器设置」里要填这个地址
echo [本机局域网 IP] 手机和电脑必须在同一个 WiFi 下：
for /f "tokens=2 delims=:" %%a in ('ipconfig ^| findstr /c:"IPv4"') do (
    for /f "tokens=1" %%b in ("%%a") do echo     http://%%b:8080/api
)
echo.
echo 后端接口: http://localhost:8080/api
echo 管理后台: 13800000000 / admin123
echo.
echo 按 Ctrl+C 可停止服务
echo ============================================================
echo.

java -jar target\word-memory-server-1.0.0.jar --server.port=8080

echo.
echo [服务已停止]
pause
