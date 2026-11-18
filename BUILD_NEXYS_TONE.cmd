@echo off
setlocal
set VIVADO=C:\Xilinx\Vivado\2024.1\bin\vivado.bat
if not exist "%VIVADO%" set VIVADO=C:\Xilinx\2025.1\Vivado\bin\vivado.bat
if not exist "%VIVADO%" (echo ERROR: Vivado 2024.1 or 2025.1 not found & exit /b 1)
call "%VIVADO%" -mode batch -nojournal -nolog -source "%~dp0scripts\build_nexys_tone.tcl"
if errorlevel 1 (echo BUILD FAILED - inspect Vivado log & exit /b 1)
echo Build completed. CHECK vivado_build\result\timing_summary.rpt before programming.
