# Controlador de 3 Elevadores em VHDL

Sistema digital síncrono em **VHDL-2008** para o controle integrado de **três elevadores** (`E0`, `E1` e `E2`) em um edifício de **33 andares** (`0` a `32`), combinando **controle local** por cabine e **escalonamento global** de chamadas externas.

Projeto desenvolvido para o Trabalho Prático 2 de Circuitos Lógicos ([especificação](plan/Trabalho_Prtico2_CL.pdf)).

---

## Equipe

- **Integrantes:**
  - _Anthony Gabriel Gomes Rocha_
  - _Annita Aquino Freitas_
  - _Julia de Medeiros Borba_
  - _Matheus Lucheze Lopes_

---

## Arquitetura do Sistema

O projeto segue o modelo estrutural **Parte Operativa (PO) + Parte de Controle (PC)** tanto nos controladores locais de cada elevador quanto no escalonador global:

### Módulos (`src/` e `tb/`)

| Arquivo | Papel | Modelo |
|---|---|---|
| [`src/elevator_pkg.vhd`](src/elevator_pkg.vhd) | Constantes (`NUM_FLOORS = 33`, `NUM_ELEVATORS = 3`, `FLOOR_BITS = 6`, `DOOR_OPEN_TIME = 3`) e tipos compartilhados (`direction_t`, `elevator_state_t`, `scheduler_state_t`, `request_vector_t`, `age_t`, `owner_t`) | Pacote |
| [`src/elevator_datapath.vhd`](src/elevator_datapath.vhd) | Registradores de andar, direção, pedidos pendentes, temporizador de porta e comparadores (`request_above`, `request_below`, `request_at_current`) | PO Local |
| [`src/elevator_control_unit.vhd`](src/elevator_control_unit.vhd) | FSM local (`IDLE`, `MOVING_UP`, `MOVING_DOWN`, `DOOR_OPENING`, `DOOR_OPEN`, `DOOR_CLOSING`, `OUT_OF_SERVICE`) | PC Local |
| [`src/elevator_controller.vhd`](src/elevator_controller.vhd) | Integração estrutural da PO e PC de uma cabine | Estrutural |
| [`src/scheduler_datapath.vhd`](src/scheduler_datapath.vhd) | Registro de chamadas pendentes/atribuídas, cálculo de custo por distância/direção e contadores de idade anti-starvation | PO Global |
| [`src/scheduler_control_unit.vhd`](src/scheduler_control_unit.vhd) | FSM do escalonador (`EVALUATE`, `DISPATCH`) e geração dos pulsos `e0..e2_assigned_valid` | PC Global |
| [`src/global_scheduler.vhd`](src/global_scheduler.vhd) | Integração estrutural da PO e PC do escalonador global | Estrutural |
| [`src/building_controller.vhd`](src/building_controller.vhd) | Top-level integrando `global_scheduler` e os três elevadores (`elevator0`, `elevator1`, `elevator2`) | Top-level |
| [`tb/tb_building_controller.vhd`](tb/tb_building_controller.vhd) | Testbench principal autocontido cobrindo os 12 cenários obrigatórios | Verificação |
| [`tb/tb_elevator_controller.vhd`](tb/tb_elevator_controller.vhd) | Testbench unitário do controlador local `elevator_controller` | Verificação |

---

## Políticas de Controle e Escalonamento

- **Controle Local (Política SCAN):**
  - Enquanto se desloca (`MOVING_UP` ou `MOVING_DOWN`), o elevador atende todas as solicitações na direção atual antes de inverter o sentido.
  - Ao atingir um andar solicitado, abre e mantém as portas por `DOOR_OPEN_TIME` (`3` ciclos de clock), remove o pedido e retorna a `IDLE` caso não haja pendências.
  - Limites do prédio (`0..32`) protegidos: valores de `33..63`, `hall_call_up(32)` e `hall_call_down(0)` são tratados/ignorados.
- **Escalonador Global:**
  - **Prioridade e custo:** prioriza elevador parado no mesmo andar, seguido de elevador em movimento compatível mais próximo e, por fim, elevador disponível mais próximo.
  - **Desempate determinístico:** em caso de empate de custo, seleciona o elevador de menor índice (`E0 → E1 → E2`).
  - **Sem duplicação:** cada chamada atribuída fica vinculada a um único elevador (`owner_up` / `owner_down`) até confirmação de atendimento.
  - **Anti-starvation:** contadores de idade (`age_up`, `age_down`) incrementados no escalonador ativam prioridade (`STARVATION_LIMIT = 24`) para chamadas antigas que aguardam atendimento.

---

## Estrutura de Diretórios

```text
proj_elevador/
├── plan/
│   └── Trabalho_Prtico2_CL.pdf          # Especificação do trabalho prático
├── src/                                 # Fontes VHDL-2008 sintetizáveis
├── tb/                                  # Testbenches em VHDL
├── sim/
│   ├── sim_building.sh / .bat           # Compila e simula tb_building_controller
│   ├── sim_elevator_controller.sh / .bat# Compila e simula tb_elevator_controller
│   ├── generate_waveforms.py            # Gera as 12 imagens PNG via GHDL (--vcd-enums)
│   ├── imagens_de_forma_de_onda/        # 12 PNGs dos cenários (300 DPI, fundo branco)
│   ├── logs/                            # Logs das simulações (.log)
│   └── waves/                           # Formas de onda geradas (.ghw)
└── README.md
```

---

## Como Compilar e Simular

### Pré-requisitos

- **GHDL** com suporte a VHDL-2008 (`--std=08`)
- **GTKWave** *(opcional, para abrir os arquivos `.ghw` em `sim/waves/`)*
- **Python 3** com `matplotlib` *(apenas se quiser regerar os PNGs em `sim/imagens_de_forma_de_onda/`)*

### Linux / macOS (Bash)

```bash
# Simulação completa do edifício (12 cenários, 15 us)
./sim/sim_building.sh

# Simulação unitária do controlador local (10 us)
./sim/sim_elevator_controller.sh
```

### Windows (Prompt de Comando)

```bat
REM Simulação completa do edifício (12 cenários, 15 us)
sim\sim_building.bat

REM Simulação unitária do controlador local (10 us)
sim\sim_elevator_controller.bat
```

Os logs são salvos em `sim/logs/` e as formas de onda em `sim/waves/`.

### Regerar Imagens de Formas de Onda

```bash
# Se alterou arquivos .vhd, recompile antes com ./sim/sim_building.sh
python3 sim/generate_waveforms.py
```

---

## Cenários de Verificação (`tb_building_controller`)

A simulação completa executa os 12 cenários obrigatórios com verificação automática por `assert` (`Total de erros: 0 | RESULTADO FINAL: APROVADO`):

| # | Cenário | Janela (ns) | Forma de Onda |
|---|---|---|---|
| 1 | Inicialização após reset | `0 – 36` | [cenario_01_inicializacao.png](sim/imagens_de_forma_de_onda/cenario_01_inicializacao.png) |
| 2 | Solicitação local simples (`E0 → 10`) | `36 – 266` | [cenario_02_solicitacao_local_simples.png](sim/imagens_de_forma_de_onda/cenario_02_solicitacao_local_simples.png) |
| 3 | Múltiplas solicitações locais (`E0 → 5, 12, 20`) | `266 – 1576` | [cenario_03_multiplas_solicitacoes_locais.png](sim/imagens_de_forma_de_onda/cenario_03_multiplas_solicitacoes_locais.png) |
| 4 | Solicitações em direções opostas (`E1: 16 → 22 → 8`) | `1576 – 2206` | [cenario_04_direcoes_opostas.png](sim/imagens_de_forma_de_onda/cenario_04_direcoes_opostas.png) |
| 5 | Chamada global no mesmo andar (`E0 = 7`, `up(7)`) | `2206 – 2716` | [cenario_05_chamada_global_mesmo_andar.png](sim/imagens_de_forma_de_onda/cenario_05_chamada_global_mesmo_andar.png) |
| 6 | Escolha por proximidade (`E0=2, E1=15, E2=28`, `up(12)`) | `2716 – 3276` | [cenario_06_escolha_proximidade.png](sim/imagens_de_forma_de_onda/cenario_06_escolha_proximidade.png) |
| 7 | Escolha por direção (`E0↑4, E1↓14, E2=25`, `up(9)`) | `3276 – 4026` | [cenario_07_escolha_direcao.png](sim/imagens_de_forma_de_onda/cenario_07_escolha_direcao.png) |
| 8 | Chamadas concorrentes (`up: 3, 19 \| down: 11, 27`) | `4026 – 4506` | [cenario_08_chamadas_concorrentes.png](sim/imagens_de_forma_de_onda/cenario_08_chamadas_concorrentes.png) |
| 9 | Empate entre elevadores (`E0=8, E1=12`, `up(10) → E0`) | `4506 – 5026` | [cenario_09_empate_elevadores.png](sim/imagens_de_forma_de_onda/cenario_09_empate_elevadores.png) |
| 10 | Limites de andar (`33..63`, `up(32)`, `down(0)`, extremos) | `5026 – 6286` | [cenario_10_limites_andar.png](sim/imagens_de_forma_de_onda/cenario_10_limites_andar.png) |
| 11 | Sobrecarga e inserção dinâmica de solicitações | `6286 – 6786` | [cenario_11_sobrecarga_solicitacoes.png](sim/imagens_de_forma_de_onda/cenario_11_sobrecarga_solicitacoes.png) |
| 12 | Ausência de starvation (`down(30)` + rajada `2..8`) | `6786 – 8226` | [cenario_12_ausencia_starvation.png](sim/imagens_de_forma_de_onda/cenario_12_ausencia_starvation.png) |

### Exemplos de Formas de Onda

**Cenário 2 — Solicitação Local Simples (interação PO/PC de `E0`):**

![Cenário 2 — Solicitação Local Simples](sim/imagens_de_forma_de_onda/cenario_02_solicitacao_local_simples.png)

**Cenário 7 — Escolha por Direção (priorização de `E0` em movimento ascendente):**

![Cenário 7 — Escolha por Direção](sim/imagens_de_forma_de_onda/cenario_07_escolha_direcao.png)

**Cenário 12 — Ausência de Starvation (atendimento da chamada distante no andar 30):**

![Cenário 12 — Ausência de Starvation](sim/imagens_de_forma_de_onda/cenario_12_ausencia_starvation.png)
