library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

-----------------------------------------------------------------------------
-- Módulo: building_controller (Top-Level Estrutural)
-- Integra o escalonador global (global_scheduler) e os três controladores de
-- cabine (elevator0, elevator1, elevator2) operando de forma síncrona.
-----------------------------------------------------------------------------

entity building_controller is
  port(
    clk : in std_logic;
    rst : in std_logic;

    -- Chamadas dos andares
    hall_call_up   : in std_logic_vector(32 downto 0);
    hall_call_down : in std_logic_vector(32 downto 0);

    -- Botões internos de cada elevador 
    e0_local_request_valid : in std_logic;
    e0_local_request_floor : in unsigned(5 downto 0);

    e1_local_request_valid : in std_logic;
    e1_local_request_floor : in unsigned(5 downto 0);

    e2_local_request_valid : in std_logic;
    e2_local_request_floor : in unsigned(5 downto 0);

    -- Sinais de observabilidade dos elevadores (usados pelo testbench)
    e0_floor : out unsigned(5 downto 0);
    e1_floor : out unsigned(5 downto 0);
    e2_floor : out unsigned(5 downto 0);

    e0_direction : out direction_t;
    e1_direction : out direction_t;
    e2_direction : out direction_t;

    e0_state : out elevator_state_t;
    e1_state : out elevator_state_t;
    e2_state : out elevator_state_t;  

    e0_pending : out request_vector_t; 
    e1_pending : out request_vector_t;
    e2_pending : out request_vector_t;

    -- Indicadores de conclusão de atendimento para verificação em simulação
    e0_service_done : out std_logic;
    e1_service_done : out std_logic;
    e2_service_done : out std_logic;

    e0_serviced_floor : out unsigned(5 downto 0);
    e1_serviced_floor : out unsigned(5 downto 0);
    e2_serviced_floor : out unsigned(5 downto 0)
  );
end entity;

architecture structural of building_controller is
    -- Barramento compartilhado de despacho (broadcast de andar e direção):
    --     Todos os elevadores recebem sig_assign_floor e sig_assign_dir, mas
    --     apenas o elevador selecionado pelo escalonador recebe o pulso
    --     sig_eX_assign_valid = '1'.
    signal sig_e0_assign_valid : std_logic;
    signal sig_e1_assign_valid : std_logic;
    signal sig_e2_assign_valid : std_logic;
    signal sig_assign_floor    : unsigned(5 downto 0);
    signal sig_assign_dir      : direction_t;

    -- Sinais intermediários necessários em VHDL padrão para permitir a
    -- leitura das saídas dos elevadores tanto pelas portas 'out' quanto pelo
    -- escalonador.
    signal sig_e0_floor, sig_e1_floor, sig_e2_floor       : unsigned(5 downto 0);
    signal sig_e0_dir, sig_e1_dir, sig_e2_dir             : direction_t;
    signal sig_e0_state, sig_e1_state, sig_e2_state       : elevator_state_t;
    signal sig_e0_pending, sig_e1_pending, sig_e2_pending : request_vector_t;
    signal sig_e0_service_done, sig_e1_service_done, sig_e2_service_done : std_logic;
    signal sig_e0_serviced_floor, sig_e1_serviced_floor, sig_e2_serviced_floor : unsigned(5 downto 0);
    signal sig_e0_up, sig_e1_up, sig_e2_up                : std_logic;
    signal sig_e0_down, sig_e1_down, sig_e2_down          : std_logic;

begin
  -- Espelhamento dos sinais internos para as portas externas do top-level
  e0_floor <= sig_e0_floor;
  e1_floor <= sig_e1_floor;
  e2_floor <= sig_e2_floor;

  e0_direction <= sig_e0_dir;
  e1_direction <= sig_e1_dir;
  e2_direction <= sig_e2_dir;

  e0_state <= sig_e0_state;
  e1_state <= sig_e1_state;
  e2_state <= sig_e2_state;

  e0_pending <= sig_e0_pending;
  e1_pending <= sig_e1_pending;
  e2_pending <= sig_e2_pending;

  e0_service_done   <= sig_e0_service_done;
  e1_service_done   <= sig_e1_service_done;  
  e2_service_done   <= sig_e2_service_done;
  e0_serviced_floor <= sig_e0_serviced_floor;
  e1_serviced_floor <= sig_e1_serviced_floor;
  e2_serviced_floor <= sig_e2_serviced_floor;

  -- Monitora o status das 3 cabines e arbitra chamadas externas
  scheduler : entity work.global_scheduler
  port map(
    clk              => clk,
    rst              => rst,
    hall_call_up     => hall_call_up,
    hall_call_down   => hall_call_down,
    e0_floor         => sig_e0_floor,
    e1_floor         => sig_e1_floor,
    e2_floor         => sig_e2_floor,
    e0_direction     => sig_e0_dir,
    e1_direction     => sig_e1_dir,
    e2_direction     => sig_e2_dir,
    e0_state         => sig_e0_state,
    e1_state         => sig_e1_state,
    e2_state         => sig_e2_state,
    e0_pending       => sig_e0_pending,
    e1_pending       => sig_e1_pending,
    e2_pending       => sig_e2_pending,
    e0_served_up     => sig_e0_up,
    e0_served_down   => sig_e0_down,
    e1_served_up     => sig_e1_up,
    e1_served_down   => sig_e1_down,
    e2_served_up     => sig_e2_up,
    e2_served_down   => sig_e2_down,
    e0_assign_valid  => sig_e0_assign_valid,
    e1_assign_valid  => sig_e1_assign_valid,
    e2_assign_valid  => sig_e2_assign_valid,
    assign_floor     => sig_assign_floor,
    assign_direction => sig_assign_dir
  );

  -- Instâncias independentes dos controladores locais (elevador 0, 1 e 2).
  -- Escalonador detecta a conclusão de atendimento via sig_eX_state
  -- (DOOR_OPENING) e sig_eX_floor, sem depender diretamente dos sinais
  -- service_done externos.
  elevator0 : entity work.elevator_controller
  port map(
    clk                    => clk,
    rst                    => rst,
    local_request_valid    => e0_local_request_valid,
    local_request_floor    => e0_local_request_floor,
    assigned_request_valid => sig_e0_assign_valid,
    assigned_request_floor => sig_assign_floor,
    assigned_direction     => sig_assign_dir,
    current_floor          => sig_e0_floor,
    current_direction      => sig_e0_dir,
    current_state          => sig_e0_state,
    pending_requests       => sig_e0_pending,
    service_done           => sig_e0_service_done,
    serviced_floor         => sig_e0_serviced_floor,
    served_up              => sig_e0_up,
    served_down            => sig_e0_down
  );

  elevator1 : entity work.elevator_controller
  port map(
    clk                    => clk,
    rst                    => rst,
    local_request_valid    => e1_local_request_valid,
    local_request_floor    => e1_local_request_floor,
    assigned_request_valid => sig_e1_assign_valid,
    assigned_request_floor => sig_assign_floor,
    assigned_direction     => sig_assign_dir,
    current_floor          => sig_e1_floor,
    current_direction      => sig_e1_dir,
    current_state          => sig_e1_state,
    pending_requests       => sig_e1_pending,
    service_done           => sig_e1_service_done,
    serviced_floor         => sig_e1_serviced_floor,
    served_up              => sig_e1_up,
    served_down            => sig_e1_down
  );

  elevator2 : entity work.elevator_controller
  port map(
    clk                    => clk,
    rst                    => rst,
    local_request_valid    => e2_local_request_valid,
    local_request_floor    => e2_local_request_floor,
    assigned_request_valid => sig_e2_assign_valid,
    assigned_request_floor => sig_assign_floor,
    assigned_direction     => sig_assign_dir,
    current_floor          => sig_e2_floor,
    current_direction      => sig_e2_dir,
    current_state          => sig_e2_state,
    pending_requests       => sig_e2_pending,
    service_done           => sig_e2_service_done,
    serviced_floor         => sig_e2_serviced_floor,
    served_up              => sig_e2_up,
    served_down            => sig_e2_down
  );
  
end architecture;