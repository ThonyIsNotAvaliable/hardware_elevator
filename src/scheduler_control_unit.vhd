library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;
 
-------------------------------------------------------------------------------
-- Módulo: scheduler_control_unit (Parte de Controle - PC do Escalonador) FSM
-- de dois estados (EVALUATE e DISPATCH) que coordena quando uma chamada
-- externa selecionada pela PO deve ser efetivamente despachada a uma cabine.
-------------------------------------------------------------------------------

entity scheduler_control_unit is
  port(
    clk : in std_logic; 
    rst : in std_logic;

    -- Sinais de status vindos da PO (scheduler_datapath):
    has_pending_call       : in std_logic;
    any_elevator_available : in std_logic;
    best_elevator : in unsigned(1 downto 0); --  00=E0 01=E1 10=E2

    -- Sinais de controle enviados para a PO:
    capture_calls          : out std_logic;
    clear_serviced         : out std_logic;
    age_increment          : out std_logic;
    commit_dispatch        : out std_logic;
    
    -- Pulsos de validação enviados aos elevadores:
    e0_assigned_valid      : out std_logic;
    e1_assigned_valid      : out std_logic;
    e2_assigned_valid      : out std_logic
  );
end entity;

architecture behavioral of scheduler_control_unit is
  signal reg_state, next_state : scheduler_state_t;
  
begin
  -- (Sequencial) Atualização síncrona do estado da FSM
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        reg_state <= EVALUATE;
      else
        reg_state <= next_state;
      end if;
    end if;
  end process;

  -- (Combinacional) Lógica de próximo estado
  process(reg_state, has_pending_call, any_elevator_available)
  begin
    next_state <= reg_state;

    case reg_state is

      when EVALUATE =>
        if has_pending_call = '1' and any_elevator_available = '1' then
          next_state <= DISPATCH;
        end if;

      when DISPATCH =>
        next_state <= EVALUATE;

      when others =>
        next_state <= EVALUATE;

    end case;
  end process;

  -- (Combinacional) Geração dos sinais de controle e despacho
  process(reg_state, best_elevator)
  begin
    commit_dispatch   <= '0';
    e0_assigned_valid <= '0';
    e1_assigned_valid <= '0';
    e2_assigned_valid <= '0';

    -- Mantidos sempre ativos para garantir que novas chamadas, confirmações
    -- de atendimento e contadores de idade (anti-starvation) não sejam
    -- perdidos durante o ciclo de DISPATCH.
    capture_calls  <= '1';
    clear_serviced <= '1';
    age_increment  <= '1';

    case reg_state is
      when EVALUATE =>
        null;
        
      when DISPATCH =>
        commit_dispatch <= '1';
        
        case best_elevator is
          when "00" =>
            e0_assigned_valid <= '1';
          when "01" =>
            e1_assigned_valid <= '1';
          when "10" =>
            e2_assigned_valid <= '1';
          when others =>
            null;
        end case;
  
      when others =>
        null;
    end case;
    
  end process;

end architecture;