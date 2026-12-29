@echo off
setlocal
cd /d "%~dp0"
py -3 "Swap\swap_image.py" %*
echo.
pause
