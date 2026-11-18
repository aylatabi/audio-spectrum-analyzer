@echo off
setlocal
set VIVADO=C:\Xilinx\2025.1\Vivado\bin\vivado.bat
if not exist "%VIVADO%" (echo ERROR: Vivado not found at %VIVADO% & exit /b 1)
call "%VIVADO%" -mode batch -nojournal -nolog -source "%~dp0scripts\run_vga_bridge_xsim.tcl"
if errorlevel 1 (echo TEST FAILED & exit /b 1)
echo Inspect the simulation log for TEST_PASS.
