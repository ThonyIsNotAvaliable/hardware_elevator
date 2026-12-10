@echo off
setlocal

set "FLAGS=--std=08"
set "WORK_DIR=sim\work"
set "LOG_DIR=sim\logs"
set "WAVE_FILE=sim\waves_elevator.ghw"

if not exist "%WORK_DIR%" mkdir "%WORK_DIR%"
if not exist "%LOG_DIR%" mkdir "%LOG_DIR%"

echo === Analisando arquivos VHDL ===
ghdl -a %FLAGS% --workdir="%WORK_DIR%" src\elevator_pkg.vhd || goto :erro
ghdl -a %FLAGS% --workdir="%WORK_DIR%" src\elevator_datapath.vhd || goto :erro
ghdl -a %FLAGS% --workdir="%WORK_DIR%" src\elevator_control_unit.vhd || goto :erro
ghdl -a %FLAGS% --workdir="%WORK_DIR%" src\elevator_controller.vhd || goto :erro

ghdl -a %FLAGS% --workdir="%WORK_DIR%" tb\tb_elevator_controller.vhd || goto :erro

echo === Elaborando testbench ===
ghdl -e %FLAGS% --workdir="%WORK_DIR%" tb_elevator_controller || goto :erro

echo === Executando simulacao ===
ghdl -r %FLAGS% --workdir="%WORK_DIR%" tb_elevator_controller ^
  --ieee-asserts=disable-at-0 ^
  --wave="%WAVE_FILE%" ^
  --stop-time=10us 2>&1 | powershell -NoProfile -Command "$input | Tee-Object -FilePath '%LOG_DIR%\sim_elevator.log'"

echo.
echo Concluido! Log salvo em %LOG_DIR%\sim_elevator.log
pause
exit /b 0

:erro
echo.
echo [ERRO] Falha durante a compilacao ou elaboracao do VHDL.
pause
exit /b 1
