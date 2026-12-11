library ieee;

use ieee.std_logic_1164.all;

use ieee.numeric_std.all;

use work.elevator_pkg.all;

-------------------------------------------------------------------------------
-- Módulo: global_scheduler (Controlador Global Estrutural)
-- Integra a Parte Operativa (scheduler_datapath) e a Parte de Controle
-- (scheduler_control_unit) responsáveis por registrar, arbitrar e despachar
-- as chamadas externas dos 33 andares para E0, E1 ou E2.
-------------------------------------------------------------------------------

entity global_scheduler is
  port (
    clk : in std_logic;
    rst : in std_logic;

    -- Chamadas externas dos andares (0 a 32)
    hall_call_up   : in std_logic_vector(32 downto 0);
    hall_call_down : in std_logic_vector(32 downto 0);

    e0_floor       : in unsigned(5 downto 0);
    e1_floor       : in unsigned(5 downto 0);
    e2_floor       : in unsigned(5 downto 0);
    e0_direction   : in direction_t;
    e1_direction   : in direction_t;
    e2_direction   : in direction_t;
    e0_state       : in elevator_state_t;
    e1_state       : in elevator_state_t;
    e2_state       : in elevator_state_t;
    e0_pending     : in request_vector_t;
    e1_pending     : in request_vector_t;
    e2_pending     : in request_vector_t;
    e0_served_up   : in std_logic;
    e0_served_down : in std_logic;
    e1_served_up   : in std_logic;
    e1_served_down : in std_logic;
    e2_served_up   : in std_logic;
    e2_served_down : in std_logic;

    -- Interface de despacho para os elevadores
    e0_assign_valid : out std_logic;
    e1_assign_valid : out std_logic;
    e2_assign_valid : out std_logic;
    assign_floor    : out unsigned(5 downto 0);
    assign_direction: out direction_t
  );
end entity;

architecture structural of global_scheduler is
  -- Sinais de status (PO -> PC)
  signal has_pending_call       : std_logic;
  signal any_elevator_available : std_logic;
  signal best_elevator          : unsigned(1 downto 0);

  -- Sinais de controle (PC -> PO)
  signal capture_calls   : std_logic;
  signal clear_serviced  : std_logic;
  signal age_increment   : std_logic;
  signal commit_dispatch : std_logic;
  
begin
  -- Instância da PO do escalonador
  po : entity work.scheduler_datapath 
  port map(
      clk                    => clk,
      rst                    => rst,
      hall_call_up           => hall_call_up,
      hall_call_down         => hall_call_down,
      e0_floor               => e0_floor,
      e1_floor               => e1_floor,
      e2_floor               => e2_floor,
      e0_direction           => e0_direction,
      e1_direction           => e1_direction,
      e2_direction           => e2_direction,
      e0_state               => e0_state,
      e1_state               => e1_state,
      e2_state               => e2_state,
      e0_pending_requests    => e0_pending,
      e1_pending_requests    => e1_pending,
      e2_pending_requests    => e2_pending,
      e0_served_up           => e0_served_up,
      e0_served_down         => e0_served_down,
      e1_served_up           => e1_served_up,
      e1_served_down         => e1_served_down,
      e2_served_up           => e2_served_up,
      e2_served_down         => e2_served_down,
      e0_serviced_floor      => e0_floor,
      e1_serviced_floor      => e1_floor,
      e2_serviced_floor      => e2_floor,
      capture_calls          => capture_calls,
      clear_serviced         => clear_serviced,
      age_increment          => age_increment,
      commit_dispatch        => commit_dispatch,
      has_pending_call       => has_pending_call,
      any_elevator_available => any_elevator_available,
      starvation_alert       => open,
      best_elevator          => best_elevator,
      cand_floor             => assign_floor,
      cand_dir               => assign_direction
  );

  -- Instância da Parte de Controle (PC) do escalonador
  pc : entity work.scheduler_control_unit 
  port map (
    clk                    => clk,
    rst                    => rst,
    has_pending_call       => has_pending_call,
    any_elevator_available => any_elevator_available,
    best_elevator          => best_elevator,
    capture_calls          => capture_calls,
    clear_serviced         => clear_serviced,
    age_increment          => age_increment,
    commit_dispatch        => commit_dispatch,
    e0_assigned_valid      => e0_assign_valid,
    e1_assigned_valid      => e1_assign_valid,
    e2_assigned_valid      => e2_assign_valid
  );

  
end architecture;