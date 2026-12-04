@echo off
setlocal
title Pulse - compilar para Windows
cd /d "%~dp0"
if exist ".venv\Scripts\activate.bat" call ".venv\Scripts\activate.bat"
python -m pip install -r requirements.txt
if errorlevel 1 goto :error
python -c "import hid; print('HID:', hid.__file__)"
if errorlevel 1 goto :error
pyinstaller Pulse.spec --noconfirm --clean
if errorlevel 1 goto :error
echo Pulse pronto em dist\Pulse\Pulse.exe
pause
exit /b 0
:error
echo Falha na compilacao. Confira as mensagens acima.
pause
exit /b 1
