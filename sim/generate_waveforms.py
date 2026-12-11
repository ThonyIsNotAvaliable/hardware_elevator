#!/usr/bin/env python3
"""
Gera 12 imagens PNG de formas de onda (uma por cenario do PDF / tb_building_controller.vhd)
a partir dos artefatos compilados em sim/work_building e da simulacao GHDL com --vcd-enums.
"""

from __future__ import annotations

import os
import re
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Dict, List, Optional, Sequence, Tuple

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Polygon, Rectangle


SCRIPT_DIR = Path(__file__).resolve().parent
ROOT_DIR = SCRIPT_DIR.parent
WORK_DIR = SCRIPT_DIR / "work_building"
OUT_DIR = SCRIPT_DIR / "imagens_de_forma_de_onda"
BUILD_SCRIPT = SCRIPT_DIR / "sim_building.sh"

TIME_UNITS_TO_NS = {
    "fs": 1e-6,
    "ps": 1e-3,
    "ns": 1.0,
    "us": 1e3,
    "ms": 1e6,
    "s": 1e9,
}


@dataclass(frozen=True)
class SignalSpec:
    path: str
    label: str
    kind: str  # "bit", "vec3", "floor", "floorset", "enum"


@dataclass(frozen=True)
class ScenarioSpec:
    number: int
    slug: str
    title: str
    subtitle: str
    signals: Tuple[SignalSpec, ...]


def sig(path: str, label: str, kind: str) -> SignalSpec:
    return SignalSpec(path=path, label=label, kind=kind)


S_CLK = sig("tb_building_controller.clk", "clk", "bit")
S_RST = sig("tb_building_controller.rst", "rst", "bit")
S_HUP = sig("tb_building_controller.hall_call_up", "hall_call_up", "floorset")
S_HDN = sig("tb_building_controller.hall_call_down", "hall_call_down", "floorset")
S_LVAL = sig("tb_building_controller.local_req_valid", "local_req_valid", "vec3")

S_E0_LV = sig("tb_building_controller.dut.e0_local_request_valid", "e0_local_req_valid", "bit")
S_E0_LF = sig("tb_building_controller.dut.e0_local_request_floor", "e0_local_req_floor", "floor")
S_E1_LV = sig("tb_building_controller.dut.e1_local_request_valid", "e1_local_req_valid", "bit")
S_E1_LF = sig("tb_building_controller.dut.e1_local_request_floor", "e1_local_req_floor", "floor")

S_E0_FL = sig("tb_building_controller.dut.e0_floor", "e0_floor", "floor")
S_E1_FL = sig("tb_building_controller.dut.e1_floor", "e1_floor", "floor")
S_E2_FL = sig("tb_building_controller.dut.e2_floor", "e2_floor", "floor")

S_E0_ST = sig("tb_building_controller.dut.e0_state", "e0_state", "enum")
S_E1_ST = sig("tb_building_controller.dut.e1_state", "e1_state", "enum")
S_E2_ST = sig("tb_building_controller.dut.e2_state", "e2_state", "enum")

S_E0_DR = sig("tb_building_controller.dut.e0_direction", "e0_direction", "enum")
S_E1_DR = sig("tb_building_controller.dut.e1_direction", "e1_direction", "enum")
S_E2_DR = sig("tb_building_controller.dut.e2_direction", "e2_direction", "enum")

S_E0_PD = sig("tb_building_controller.dut.e0_pending", "e0_pending", "floorset")
S_E1_PD = sig("tb_building_controller.dut.e1_pending", "e1_pending", "floorset")
S_E2_PD = sig("tb_building_controller.dut.e2_pending", "e2_pending", "floorset")

S_E0_SD = sig("tb_building_controller.dut.e0_service_done", "e0_service_done", "bit")
S_E1_SD = sig("tb_building_controller.dut.e1_service_done", "e1_service_done", "bit")
S_E2_SD = sig("tb_building_controller.dut.e2_service_done", "e2_service_done", "bit")

S_E0_SF = sig("tb_building_controller.dut.e0_serviced_floor", "e0_serviced_floor", "floor")
S_E1_SF = sig("tb_building_controller.dut.e1_serviced_floor", "e1_serviced_floor", "floor")

S_A0 = sig("tb_building_controller.dut.sig_e0_assign_valid", "e0_assign_valid", "bit")
S_A1 = sig("tb_building_controller.dut.sig_e1_assign_valid", "e1_assign_valid", "bit")
S_A2 = sig("tb_building_controller.dut.sig_e2_assign_valid", "e2_assign_valid", "bit")
S_AF = sig("tb_building_controller.dut.sig_assign_floor", "assign_floor", "floor")
S_AD = sig("tb_building_controller.dut.sig_assign_dir", "assign_direction", "enum")

S_SPU = sig("tb_building_controller.dut.scheduler.po.reg_pending_up", "sched_pend_up", "floorset")
S_SPD = sig("tb_building_controller.dut.scheduler.po.reg_pending_down", "sched_pend_down", "floorset")
S_SAU = sig("tb_building_controller.dut.scheduler.po.reg_assigned_up", "sched_assign_up", "floorset")
S_SAD = sig("tb_building_controller.dut.scheduler.po.reg_assigned_down", "sched_assign_down", "floorset")

# Sinais internos PO / PC (E0 e E1)
S_E0_LOAD_L = sig("tb_building_controller.dut.elevator0.load_local_request", "e0.pc_load_local", "bit")
S_E0_LOAD_G = sig("tb_building_controller.dut.elevator0.load_global_request", "e0.pc_load_global", "bit")
S_E0_CLR = sig("tb_building_controller.dut.elevator0.clear_current_request", "e0.pc_clear_req", "bit")
S_E0_MUP = sig("tb_building_controller.dut.elevator0.move_up", "e0.pc_move_up", "bit")
S_E0_DEN = sig("tb_building_controller.dut.elevator0.door_timer_enable", "e0.pc_door_en", "bit")
S_E0_RAC = sig("tb_building_controller.dut.elevator0.request_at_current", "e0.po_req_at_cur", "bit")
S_E0_RAB = sig("tb_building_controller.dut.elevator0.request_above", "e0.po_req_above", "bit")
S_E0_DTD = sig("tb_building_controller.dut.elevator0.door_timer_done", "e0.po_door_done", "bit")

S_E1_MUP = sig("tb_building_controller.dut.elevator1.move_up", "e1.pc_move_up", "bit")
S_E1_MDN = sig("tb_building_controller.dut.elevator1.move_down", "e1.pc_move_down", "bit")
S_E1_CLR = sig("tb_building_controller.dut.elevator1.clear_current_request", "e1.pc_clear_req", "bit")
S_E1_RAC = sig("tb_building_controller.dut.elevator1.request_at_current", "e1.po_req_at_cur", "bit")
S_E1_RAB = sig("tb_building_controller.dut.elevator1.request_above", "e1.po_req_above", "bit")
S_E1_RBL = sig("tb_building_controller.dut.elevator1.request_below", "e1.po_req_below", "bit")


SCENARIOS: Tuple[ScenarioSpec, ...] = (
    ScenarioSpec(
        1, "inicializacao",
        "Cenário 1 — Inicialização após Reset",
        "Todos os elevadores (E0, E1, E2) iniciam no andar 0, em IDLE, DIR_IDLE e sem solicitações pendentes",
        (S_CLK, S_RST, S_E0_FL, S_E0_ST, S_E0_DR, S_E0_PD, S_E1_FL, S_E1_ST, S_E1_PD, S_E2_FL, S_E2_ST, S_E2_PD, S_SAU, S_SAD),
    ),
    ScenarioSpec(
        2, "solicitacao_local_simples",
        "Cenário 2 — Solicitação Local Simples (E0 → andar 10)",
        "Interação PO/PC no atendimento local de E0 ao andar 10: registro, subida, abertura de portas e retorno a IDLE",
        (S_CLK, S_RST, S_E0_LV, S_E0_LF, S_E0_PD, S_E0_LOAD_L, S_E0_MUP, S_E0_RAB, S_E0_RAC, S_E0_CLR, S_E0_DEN, S_E0_DTD, S_E0_FL, S_E0_ST, S_E0_DR, S_E0_SD),
    ),
    ScenarioSpec(
        3, "multiplas_solicitacoes_locais",
        "Cenário 3 — Múltiplas Solicitações Locais (E0 → 5, 12, 20)",
        "Atendimento sequencial na mesma direção sem retornar ao andar 0 entre paradas, evidenciando sinais PO/PC",
        (S_CLK, S_RST, S_E0_LV, S_E0_LF, S_E0_PD, S_E0_MUP, S_E0_RAB, S_E0_RAC, S_E0_CLR, S_E0_DTD, S_E0_FL, S_E0_ST, S_E0_DR, S_E0_SD, S_E0_SF),
    ),
    ScenarioSpec(
        4, "direcoes_opostas",
        "Cenário 4 — Solicitações em Direções Opostas (E1: 16 → 22 → 8)",
        "E1 em deslocamento ascendente recebe pedidos para 22 e 8; conclui subida até 22 antes de inverter para 8",
        (S_CLK, S_RST, S_E1_LV, S_E1_LF, S_E1_PD, S_E1_MUP, S_E1_MDN, S_E1_RAB, S_E1_RBL, S_E1_RAC, S_E1_CLR, S_E1_FL, S_E1_ST, S_E1_DR, S_E1_SD, S_E1_SF),
    ),
    ScenarioSpec(
        5, "chamada_global_mesmo_andar",
        "Cenário 5 — Chamada Global no Mesmo Andar (E0 no 7, hall_call_up(7))",
        "Escalonador atribui chamada de subida no andar 7 para E0 parado no 7; portas abrem sem movimento vertical",
        (S_CLK, S_RST, S_HUP, S_SPU, S_SAU, S_A0, S_AF, S_AD, S_E0_LOAD_G, S_E0_RAC, S_E0_CLR, S_E0_FL, S_E0_ST, S_E0_SD, S_E1_FL, S_E2_FL),
    ),
    ScenarioSpec(
        6, "escolha_proximidade",
        "Cenário 6 — Escolha por Proximidade (E0=2, E1=15, E2=28; up(12))",
        "Após posicionamento inicial, chamada externa no andar 12 é atribuída ao elevador mais próximo (E1)",
        (S_CLK, S_RST, S_HUP, S_SPU, S_SAU, S_A0, S_A1, S_A2, S_AF, S_AD, S_E0_FL, S_E0_ST, S_E1_FL, S_E1_ST, S_E1_SD, S_E2_FL, S_E2_ST),
    ),
    ScenarioSpec(
        7, "escolha_direcao",
        "Cenário 7 — Escolha por Direção (E0↑ no 4, E1↓ no 14, E2=25; up(9))",
        "Chamada de subida no andar 9 prioriza E0 em movimento ascendente compatível, atendendo 9 antes do destino local 20",
        (S_CLK, S_RST, S_HUP, S_A0, S_A1, S_A2, S_AF, S_AD, S_E0_FL, S_E0_DR, S_E0_ST, S_E0_SF, S_E1_FL, S_E1_DR, S_E1_ST, S_E2_FL, S_E2_ST),
    ),
    ScenarioSpec(
        8, "chamadas_concorrentes",
        "Cenário 8 — Chamadas Concorrentes (up: 3, 19 | down: 11, 27)",
        "Registro simultâneo de chamadas externas, despacho sem duplicação e operação paralela dos três elevadores",
        (S_CLK, S_RST, S_HUP, S_HDN, S_SPU, S_SPD, S_A0, S_A1, S_A2, S_AF, S_E0_FL, S_E0_ST, S_E1_FL, S_E1_ST, S_E2_FL, S_E2_ST),
    ),
    ScenarioSpec(
        9, "empate_elevadores",
        "Cenário 9 — Empate entre Elevadores (E0=8, E1=12; up(10) → E0)",
        "Distância igual (|10-8| = |12-10| = 2) resolvida deterministicamente pelo menor índice (E0)",
        (S_CLK, S_RST, S_HUP, S_SPU, S_SAU, S_A0, S_A1, S_A2, S_AF, S_AD, S_E0_FL, S_E0_ST, S_E0_SD, S_E1_FL, S_E1_ST, S_E2_FL),
    ),
    ScenarioSpec(
        10, "limites_andar",
        "Cenário 10 — Limites de Andar (inválidos 33..63, up(32), down(0) e extremos)",
        "Entradas inválidas são ignoradas sem alterar o sistema; em seguida E1 atende os limites válidos 32 e 0",
        (S_CLK, S_RST, S_E1_LV, S_E1_LF, S_HUP, S_HDN, S_SPU, S_SPD, S_E1_PD, S_E1_MUP, S_E1_MDN, S_E1_FL, S_E1_ST, S_E1_SD, S_E0_FL, S_E2_FL),
    ),
    ScenarioSpec(
        11, "sobrecarga_solicitacoes",
        "Cenário 11 — Sobrecarga e Inserção Dinâmica de Solicitações",
        "Novos pedidos locais (E0→12, E1→6, E2→9) e chamadas externas (up 14, down 3) durante deslocamento sem perda",
        (S_CLK, S_RST, S_LVAL, S_HUP, S_HDN, S_A0, S_A1, S_A2, S_AF, S_E0_PD, S_E0_FL, S_E0_ST, S_E1_PD, S_E1_FL, S_E1_ST, S_E2_PD, S_E2_FL, S_E2_ST),
    ),
    ScenarioSpec(
        12, "ausencia_starvation",
        "Cenário 12 — Ausência de Starvation (down(30) + rajada contínua em 2..8)",
        "Chamada distante de descida no andar 30 é atendida mesmo com sucessivas chamadas próximas nos andares 2 a 8",
        (S_CLK, S_RST, S_HUP, S_HDN, S_SPD, S_SAD, S_A0, S_A1, S_A2, S_AF, S_E0_FL, S_E0_ST, S_E1_FL, S_E1_ST, S_E2_FL, S_E2_ST),
    ),
)


def ensure_compiled() -> None:
    cf_file = WORK_DIR / "work-obj08.cf"
    if not cf_file.exists():
        subprocess.run([str(BUILD_SCRIPT)], check=True)


def parse_time_to_ns(token: str) -> float:
    m = re.fullmatch(r"([0-9]+(?:\.[0-9]+)?)(fs|ps|ns|us|ms|s)", token.strip())
    if not m:
        raise ValueError(f"Unidade de tempo inesperada: {token}")
    return float(m.group(1)) * TIME_UNITS_TO_NS[m.group(2)]


def run_simulation_vcd(vcd_path: Path) -> List[Tuple[int, str, float]]:
    cmd = [
        "ghdl", "-r", "--std=08", f"--workdir={WORK_DIR}",
        "tb_building_controller",
        "--ieee-asserts=disable-at-0",
        "--assert-level=error",
        f"--vcd={vcd_path}",
        "--vcd-enums",
        "--stop-time=15us",
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True, check=True)
    combined = proc.stdout + "\n" + proc.stderr

    starts: List[Tuple[int, str, float]] = []
    end_ns: Optional[float] = None

    pat_start = re.compile(r"@([^:]+):\(report note\): === Iniciando Cenario (\d+) - ([^=]+) ===")
    pat_end = re.compile(r"@([^:]+):\(report note\): RESULTADO FINAL: (\w+)")

    for line in combined.splitlines():
        ms = pat_start.search(line)
        if ms:
            t_ns = parse_time_to_ns(ms.group(1))
            starts.append((int(ms.group(2)), ms.group(3).strip(), t_ns))
        me = pat_end.search(line)
        if me:
            end_ns = parse_time_to_ns(me.group(1))
            if me.group(2) != "APROVADO":
                raise RuntimeError(f"Simulacao nao aprovada: {line}")

    if len(starts) != 12 or end_ns is None:
        raise RuntimeError(f"Esperados 12 cenarios e resultado final; obtidos {len(starts)} cenarios.")

    starts.sort(key=lambda x: x[0])
    windows: List[Tuple[int, str, float]] = []
    for idx, (num, name, t_start) in enumerate(starts):
        t_end = starts[idx + 1][2] if idx + 1 < len(starts) else end_ns
        windows.append((num, name, t_start))
        # guarda fim no retorno separado? melhor retornar (num, t_start, t_end)
    return [(starts[i][0], starts[i][2], starts[i + 1][2] if i + 1 < len(starts) else end_ns) for i in range(12)]


def parse_vcd(vcd_path: Path, wanted_paths: Sequence[str]) -> Tuple[float, Dict[str, List[Tuple[float, str]]]]:
    wanted_set = set(wanted_paths)
    scope_stack: List[str] = []
    id_to_paths: Dict[str, List[str]] = {}
    timescale_ns = 1e-6  # fallback 1fs

    with vcd_path.open("r", encoding="utf-8", errors="replace") as f:
        # Header
        while True:
            line = f.readline()
            if not line:
                break
            s = line.strip()
            if not s:
                continue
            if s.startswith("$timescale"):
                ts_tokens = s.split()
                if len(ts_tokens) >= 2 and ts_tokens[1] != "$end":
                    ts_str = ts_tokens[1]
                else:
                    ts_str = f.readline().strip()
                m = re.match(r"(\d+)\s*(fs|ps|ns|us|ms|s)", ts_str)
                if m:
                    timescale_ns = int(m.group(1)) * TIME_UNITS_TO_NS[m.group(2)]
            elif s.startswith("$scope"):
                parts = s.split()
                if len(parts) >= 3:
                    scope_stack.append(parts[2])
            elif s.startswith("$upscope"):
                if scope_stack:
                    scope_stack.pop()
            elif s.startswith("$var"):
                parts = s.split()
                # $var type width id ref [slice] $end
                if len(parts) >= 5:
                    var_id = parts[3]
                    ref = parts[4].split("[")[0]
                    full_path = ".".join(scope_stack + [ref])
                    if full_path in wanted_set:
                        id_to_paths.setdefault(var_id, []).append(full_path)
            elif s.startswith("$enddefinitions"):
                break

        missing = wanted_set - {p for ps in id_to_paths.values() for p in ps}
        if missing:
            raise KeyError(f"Sinais nao encontrados no VCD: {sorted(missing)}")

        traces: Dict[str, List[Tuple[float, str]]] = {p: [] for p in wanted_set}
        cur_time_ns = 0.0

        for line in f:
            s = line.strip()
            if not s or s.startswith("$"):
                continue
            if s[0] == "#":
                cur_time_ns = int(s[1:]) * timescale_ns
                continue

            if s[0] in ("b", "B", "s", "S", "r", "R"):
                parts = s.split(maxsplit=1)
                if len(parts) != 2:
                    continue
                val_raw, var_id = parts[0][1:], parts[1]
            else:
                val_raw, var_id = s[0], s[1:]

            if var_id not in id_to_paths:
                continue

            for path in id_to_paths[var_id]:
                tr = traces[path]
                if not tr or tr[-1][1] != val_raw:
                    tr.append((cur_time_ns, val_raw))

    return timescale_ns, traces


def slice_trace(
    trace: List[Tuple[float, str]], t_start: float, t_end: float
) -> List[Tuple[float, float, str]]:
    if not trace:
        return [(t_start, t_end, "?")]

    # Valor ativo em t_start
    init_val = trace[0][1]
    for t, v in trace:
        if t <= t_start:
            init_val = v
        else:
            break

    points: List[Tuple[float, str]] = [(t_start, init_val)]
    for t, v in trace:
        if t_start < t < t_end:
            if points[-1][1] != v:
                points.append((t, v))

    segments: List[Tuple[float, float, str]] = []
    for i, (t0, val) in enumerate(points):
        t1 = points[i + 1][0] if i + 1 < len(points) else t_end
        if t1 > t0:
            segments.append((t0, t1, val))
    return segments


def format_bus_value(raw: str, kind: str) -> str:
    if kind == "enum":
        return raw.upper()
    if kind == "floor":
        if any(c in raw.lower() for c in ("u", "x", "z", "-")):
            return "X"
        return str(int(raw, 2))
    if kind == "vec3":
        return raw
    if kind == "floorset":
        # GHDL VCD MSB-first para [32:0] -> bit 0 eh MSB = andar 32, bit -1 eh andar 0
        if any(c in raw.lower() for c in ("u", "x", "z", "-")):
            return "X"
        padded = raw.zfill(33)
        floors = [32 - i for i, ch in enumerate(padded) if ch == "1"]
        floors.reverse()
        if not floors:
            return "∅"
        if len(floors) <= 4:
            return "{" + ",".join(str(x) for x in floors) + "}"
        return "{" + ",".join(str(x) for x in floors[:3]) + f",+{len(floors)-3}" + "}"
    return raw


def enum_colors(val: str) -> Tuple[str, str]:
    v = val.upper()
    if v in ("IDLE", "DIR_IDLE"):
        return ("#f1f5f9", "#64748b")
    if v in ("MOVING_UP", "DIR_UP"):
        return ("#dcfce7", "#15803d")
    if v in ("MOVING_DOWN", "DIR_DOWN"):
        return ("#fef3c7", "#b45309")
    if v in ("DOOR_OPENING", "DOOR_OPEN", "DOOR_CLOSING"):
        return ("#e0e7ff", "#4338ca")
    return ("#fee2e2", "#b91c1c")


def draw_bit_row(
    ax: plt.Axes,
    y_center: float,
    row_h: float,
    segs: List[Tuple[float, float, str]],
    t_start: float,
    t_end: float,
    is_clk: bool = False,
) -> None:
    y_low = y_center - row_h * 0.34
    y_high = y_center + row_h * 0.34
    span = t_end - t_start

    # Linha base sutil
    ax.plot([t_start, t_end], [y_low, y_low], color="#e2e8f0", lw=0.6, zorder=1)

    xs: List[float] = []
    ys: List[float] = []
    for t0, t1, val in segs:
        if val == "1":
            y = y_high
            if not is_clk:
                ax.add_patch(
                    Rectangle((t0, y_low), t1 - t0, y_high - y_low,
                              facecolor="#dbeafe", edgecolor="none", zorder=1)
                )
        elif val == "0":
            y = y_low
        else:
            y = y_center
            ax.add_patch(
                Rectangle((t0, y_low), t1 - t0, y_high - y_low,
                          facecolor="#fee2e2", edgecolor="none", zorder=1)
            )
        xs.extend([t0, t1])
        ys.extend([y, y])

    color = "#475569" if is_clk else "#1d4ed8"
    lw = 0.65 if (is_clk and span > 400) else 1.15
    ax.plot(xs, ys, color=color, lw=lw, zorder=3, solid_capstyle="butt")


def draw_bus_row(
    ax: plt.Axes,
    y_center: float,
    row_h: float,
    segs: List[Tuple[float, float, str]],
    t_start: float,
    t_end: float,
    kind: str,
) -> None:
    y_low = y_center - row_h * 0.36
    y_high = y_center + row_h * 0.36
    span = t_end - t_start
    chamfer = min(span * 0.004, 1.8)

    for idx, (t0, t1, raw) in enumerate(segs):
        w = t1 - t0
        c_left = min(chamfer, w * 0.25) if idx > 0 else 0.0
        c_right = min(chamfer, w * 0.25) if idx + 1 < len(segs) else 0.0

        label_txt = format_bus_value(raw, kind)
        if kind == "enum":
            fill_c, edge_c = enum_colors(label_txt)
        elif kind == "floorset" and label_txt == "∅":
            fill_c, edge_c = ("#f8fafc", "#cbd5e1")
        elif kind == "vec3" and label_txt == "000":
            fill_c, edge_c = ("#f8fafc", "#cbd5e1")
        else:
            fill_c, edge_c = ("#f0fdfa", "#0f766e")

        pts = [
            (t0, y_center),
            (t0 + c_left, y_high),
            (t1 - c_right, y_high),
            (t1, y_center),
            (t1 - c_right, y_low),
            (t0 + c_left, y_low),
        ]
        poly = Polygon(pts, closed=True, facecolor=fill_c, edgecolor=edge_c, lw=0.95, zorder=2)
        ax.add_patch(poly)

        # Só imprime rótulo se o segmento tiver largura proporcional ao texto
        frac = w / span
        display = label_txt
        if frac < 0.075 and kind == "enum":
            abbrev = {
                "DOOR_OPENING": "D_OPN",
                "DOOR_OPEN": "OPEN",
                "DOOR_CLOSING": "D_CLS",
                "MOVING_UP": "UP",
                "MOVING_DOWN": "DOWN",
                "DIR_IDLE": "IDLE",
                "DIR_UP": "UP",
                "DIR_DOWN": "DN",
            }
            display = abbrev.get(display, display)

        min_frac = max(0.014, 0.0068 * len(display))
        if frac >= min_frac:
            text_color = "#0f172a" if fill_c not in ("#f8fafc",) else "#94a3b8"
            ax.text(
                0.5 * (t0 + t1), y_center, display,
                ha="center", va="center", fontsize=7.2, fontweight="medium",
                color=text_color, zorder=4, clip_on=True,
            )


def render_scenario(
    spec: ScenarioSpec,
    t_start: float,
    t_end: float,
    traces: Dict[str, List[Tuple[float, str]]],
    out_file: Path,
) -> None:
    n_rows = len(spec.signals)
    fig_h = max(6.2, 1.8 + n_rows * 0.44)
    fig, ax = plt.subplots(figsize=(14.5, fig_h), dpi=300, facecolor="#ffffff")
    ax.set_facecolor("#ffffff")

    row_h = 1.0
    for idx, s in enumerate(spec.signals):
        y = n_rows - 1 - idx
        if idx % 2 == 1:
            ax.axhspan(y - 0.5, y + 0.5, facecolor="#f8fafc", zorder=0)

        segs = slice_trace(traces[s.path], t_start, t_end)
        if s.kind == "bit":
            draw_bit_row(ax, y, row_h, segs, t_start, t_end, is_clk=(s.label == "clk"))
        else:
            draw_bus_row(ax, y, row_h, segs, t_start, t_end, s.kind)

    # Marca início do estímulo pós-posicionamento quando clear_stats pulsa
    cs_trace = traces.get("tb_building_controller.clear_stats", [])
    for t_ev, v_ev in cs_trace:
        if t_start < t_ev < t_end and v_ev == "1":
            ax.axvline(t_ev, color="#dc2626", ls="--", lw=1.0, zorder=5)
            ax.text(
                t_ev, n_rows - 0.48, " fim posicionamento inicial",
                color="#dc2626", fontsize=7.0, fontweight="bold",
                ha="left", va="bottom", zorder=6,
            )

    # Eixos e grade
    ax.set_xlim(t_start, t_end)
    ax.set_ylim(-0.6, n_rows - 0.4)
    ax.set_yticks(list(range(n_rows - 1, -1, -1)))
    ax.set_yticklabels([s.label for s in spec.signals], fontsize=8.5, family="monospace", color="#0f172a")

    ax.xaxis.grid(True, which="major", color="#e2e8f0", linestyle=":", linewidth=0.8, zorder=0)
    ax.set_xlabel("Tempo de simulação (ns)", fontsize=9.5, color="#1e293b", labelpad=6)
    ax.tick_params(axis="x", labelsize=8.5, colors="#334155")
    ax.tick_params(axis="y", length=0, pad=6)

    for spine in ("top", "right"):
        ax.spines[spine].set_visible(False)
    for spine in ("left", "bottom"):
        ax.spines[spine].set_color("#cbd5e1")

    fig.suptitle(
        f"{spec.title}   [{t_start:g} ns – {t_end:g} ns]",
        fontsize=12.5, fontweight="bold", color="#0f172a", y=0.975,
    )
    ax.set_title(spec.subtitle, fontsize=9.0, color="#475569", pad=12)

    fig.tight_layout(rect=[0.0, 0.0, 1.0, 0.945])
    out_file.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out_file, dpi=300, facecolor="#ffffff")
    plt.close(fig)


def main() -> int:
    ensure_compiled()

    all_paths = {s.path for sc in SCENARIOS for s in sc.signals}
    all_paths.add("tb_building_controller.clear_stats")

    with tempfile.TemporaryDirectory(prefix="ghdl_vcd_") as tmp_dir:
        vcd_path = Path(tmp_dir) / "tb_building_controller.vcd"
        print("Executando simulacao GHDL para gerar VCD com enums...")
        windows = run_simulation_vcd(vcd_path)
        print("Lendo VCD e renderizando 12 cenarios...")
        _, traces = parse_vcd(vcd_path, sorted(all_paths))

    win_map = {num: (t0, t1) for num, t0, t1 in windows}
    for sc in SCENARIOS:
        t0, t1 = win_map[sc.number]
        out_file = OUT_DIR / f"cenario_{sc.number:02d}_{sc.slug}.png"
        render_scenario(sc, t0, t1, traces, out_file)
        print(f"  [OK] {out_file.name} ({t0:g} ns -> {t1:g} ns)")

    print(f"Concluido! 12 imagens geradas em: {OUT_DIR}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
