@echo off
setlocal
set VIVADO=C:\Xilinx\Vivado\2024.1\bin\vivado.bat
if not exist "%VIVADO%" set VIVADO=C:\Xilinx\2025.1\Vivado\bin\vivado.bat
if not exist "%VIVADO%" (echo ERROR: Vivado 2024.1 or 2025.1 not found & exit /b 1)
call "%VIVADO%" -mode batch -nojournal -nolog -source "%~dp0scripts\run_vga_bridge_xsim.tcl"
if errorlevel 1 (echo TEST FAILED & exit /b 1)
echo Inspect the simulation log for TEST_PASS.
