@echo off
setlocal
set VIVADO=C:\Xilinx\2025.1\Vivado\bin\vivado.bat
if not exist "%VIVADO%" (echo ERROR: Vivado not found at %VIVADO% & exit /b 1)
call "%VIVADO%" -mode batch -nojournal -nolog -source "%~dp0scripts\build_nexys_tone.tcl"
if errorlevel 1 (echo BUILD FAILED - inspect Vivado log & exit /b 1)
echo Build completed. CHECK vivado_build\result\timing_summary.rpt before programming.
