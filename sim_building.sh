#!/usr/bin/env bash

FLAGS="--std=08"
WORK_DIR="./sim/work"
LOG_DIR="./sim/logs"
WAVE_FILE="./sim/waves_building.ghw"

mkdir -p "$WORK_DIR" "$LOG_DIR"

ghdl -a $FLAGS --workdir="$WORK_DIR" src/elevator_pkg.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/elevator_datapath.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/elevator_control_unit.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/elevator_controller.vhd

ghdl -a $FLAGS --workdir="$WORK_DIR" src/scheduler_datapath.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/scheduler_control_unit.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/global_scheduler.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" src/building_controller.vhd

ghdl -a $FLAGS --workdir="$WORK_DIR" tb/tb_building_controller.vhd

ghdl -e $FLAGS --workdir="$WORK_DIR" tb_building_controller

ghdl -r $FLAGS --workdir="$WORK_DIR" tb_building_controller \
  --ieee-asserts=disable-at-0 \
  --wave="$WAVE_FILE" \
  --stop-time=15us | tee "$LOG_DIR/sim_building.log"

