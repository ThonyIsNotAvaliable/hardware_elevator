#!/usr/bin/env bash

FLAGS="--std=08"
WORK_DIR="./work_building"
LOG_DIR="./logs"
WAVE_FILE="./waves/waves_building.ghw"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

set -e
set -o pipefail

mkdir -p "$WORK_DIR" "$LOG_DIR" "./waves"

ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/elevator_pkg.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/elevator_datapath.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/elevator_control_unit.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/elevator_controller.vhd

ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/scheduler_datapath.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/scheduler_control_unit.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/global_scheduler.vhd
ghdl -a $FLAGS --workdir="$WORK_DIR" ../src/building_controller.vhd

ghdl -a $FLAGS --workdir="$WORK_DIR" ../tb/tb_building_controller.vhd

ghdl -e $FLAGS --workdir="$WORK_DIR" tb_building_controller

ghdl -r $FLAGS --workdir="$WORK_DIR" tb_building_controller \
  --ieee-asserts=disable-at-0 \
  --assert-level=error \
  --wave="$WAVE_FILE" \
  --stop-time=15us | tee "$LOG_DIR/sim_building.log"

