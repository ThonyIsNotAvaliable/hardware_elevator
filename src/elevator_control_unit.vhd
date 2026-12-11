library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

-------------------------------------------------------------------------------
-- Módulo: elevator_control_unit (Parte de Controle do Elevador)
-- Implementa a FSM de controle da cabine seguindo a arquitetura de 3 processos
-- (registrador de estado, lógica de próximo estado e lógica de saída).
-------------------------------------------------------------------------------
entity elevator_control_unit is
  port (
    clk : in std_logic;
    rst : in std_logic;
    
    -- Sinais de status da PO (elevator_datapath)
    request_at_current         : in std_logic;
    request_above              : in std_logic;
    request_below              : in std_logic;
    door_timer_done            : in std_logic;
    local_request_valid        : in std_logic;
    global_request_valid       : in std_logic;
    local_request_valid_floor  : in std_logic;
    global_request_valid_floor : in std_logic;
    -- Usado em DOOR_CLOSING para manter o sentido (SCAN):
    current_direction          : in direction_t;
    
    -- Sinais de controle para a PO
    load_local_request    : out std_logic;
    load_global_request   : out std_logic;
    clear_current_request : out std_logic;
    move_up               : out std_logic;
    move_down             : out std_logic;
    door_timer_load       : out std_logic;
    door_timer_enable     : out std_logic;
    direction_load        : out std_logic;
    next_direction        : out direction_t;
    
    -- Saídas de estado e conclusão de atendimento
    current_state : out elevator_state_t;
    service_done  : out std_logic
  );
end entity;

architecture behavioral of elevator_control_unit is
  -- Registrador interno espelhado para current_state, pois portas 'out' não
  -- podem ser lidas diretamente dentro da arquitetura em VHDL padrão.
  signal reg_current_state, next_state : elevator_state_t;
begin

  --Decisão de criar o reg_current_state se dá por que não é possível ler um out.
  current_state <= reg_current_state;

  -- Atualização síncrona do estado da FSM
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        reg_current_state <= IDLE;
      else 
        reg_current_state <= next_state;
      end if;
    end if;
  end process;

  -- Lógica de próximo estado (Política SCAN)
  process(reg_current_state, request_at_current, request_above, request_below, door_timer_done, current_direction)
  begin
    next_state <= reg_current_state;

    case reg_current_state is
      -- Prioriza atender pedido no próprio andar antes de iniciar deslocamento
      when IDLE =>
        if request_at_current = '1' then
          next_state <= DOOR_OPENING;
        elsif request_above = '1' then
          next_state <= MOVING_UP;
        elsif request_below = '1' then
          next_state <= MOVING_DOWN;
        end if;

      -- Enquanto sobe, para se houver solicitação no andar atual. Caso contrário
      -- continua subindo até esgotar os pedidos acima antes de inverter.
      when MOVING_UP =>
        if request_at_current = '1' then
          next_state <= DOOR_OPENING;
        elsif request_above = '1' then
          next_state <= MOVING_UP;
        elsif request_below = '1' then
          next_state <= MOVING_DOWN;
        else
          next_state <= IDLE;
        end if;    

      -- Mesma lógica de MOVING_UP, mas para quando está descendo.
      when MOVING_DOWN =>
        if request_at_current = '1' then
          next_state <= DOOR_OPENING;
        elsif request_below = '1' then
          next_state <= MOVING_DOWN;
        elsif request_above = '1' then
          next_state <= MOVING_UP;
        else
          next_state <= IDLE;
        end if; 

      -- Estado transitório de 1 ciclo para limpar o pedido e carregar o timer
      when DOOR_OPENING =>
        next_state <= DOOR_OPEN;

      when DOOR_OPEN =>
        if door_timer_done = '1' then
          next_state <= DOOR_CLOSING;
        end if;

      -- Mantém a direção anterior se ainda houver pedidos no mesmo sentido,
      -- evitando inversões desnecessárias após abrir a porta.
      when DOOR_CLOSING =>
        if current_direction = DIR_UP and request_above = '1' then
          next_state <= MOVING_UP;
        elsif current_direction = DIR_DOWN and request_below = '1' then
          next_state <= MOVING_DOWN;
        elsif request_above = '1' then
          next_state <= MOVING_UP;
        elsif request_below = '1' then
          next_state <= MOVING_DOWN;
        else
          next_state <= IDLE;
        end if;

      when others =>
        next_state <= IDLE;
    end case;
  
  end process;

  -- Geração dos sinais de controle para a PO
  process(reg_current_state, request_at_current, request_above, 
          request_below, local_request_valid, local_request_valid_floor,
          global_request_valid, global_request_valid_floor, current_direction)
  begin
    move_up               <= '0';
    move_down             <= '0';
    clear_current_request <= '0';
    door_timer_load       <= '0';
    door_timer_enable     <= '0';
    direction_load        <= '0';
    next_direction        <= DIR_IDLE;
    service_done          <= '0';
    load_local_request    <= '0';
    load_global_request   <= '0';
    
    -- Captura assíncrona ao estado da FSM: permite registrar novas chamadas
    -- locais ou globais em qualquer estado (inclusive em movimento), desde que
    -- o código do andar esteja dentro da faixa válida.
    if local_request_valid = '1' and local_request_valid_floor = '1' then
      load_local_request <= '1';
    end if;

    if global_request_valid = '1' and global_request_valid_floor = '1' then
      load_global_request <= '1';
    end if;

    case reg_current_state is
      -- Carrega a direção inicial antes de entrar no estado de movimento
      when IDLE =>
        if request_at_current = '0' then
          if request_above = '1' then
            next_direction <= DIR_UP;
            direction_load <= '1';
          elsif request_below = '1' then
            next_direction <= DIR_DOWN;
            direction_load <= '1';
          end if;
        end if;

      -- Só avança 1 andar se não houver parada imediata no andar atual.
      when MOVING_UP =>
        if request_at_current = '0' then
          if request_above = '1' then
            move_up <= '1';
          elsif request_below = '1' then
            next_direction <= DIR_DOWN;
            direction_load <= '1';
          else
            next_direction <= DIR_IDLE;
            direction_load <= '1';
          end if;
        end if;
      
      -- Mesmo do MOVING_UP.
      when MOVING_DOWN =>
        if request_at_current = '0' then
          if request_below = '1' then
            move_down <= '1';
          elsif request_above = '1' then
            next_direction <= DIR_UP;
            direction_load <= '1';
          else
            next_direction <= DIR_IDLE;
            direction_load <= '1';
          end if;
        end if;

      -- Remove a requisição do andar atual, inicia o temporizador de porta e
      -- gera pulso de 1 ciclo em service_done.
      when DOOR_OPENING =>
        clear_current_request <= '1';
        door_timer_load <= '1';
        service_done    <= '1';
        
      when DOOR_OPEN =>
        door_timer_enable <= '1';

      -- Atualiza reg_direction na PO de forma coerente com a próxima transição
      when DOOR_CLOSING =>
        if request_above = '1' and current_direction = DIR_UP then
          direction_load <= '1';
          next_direction <= DIR_UP;
        elsif request_below = '1' and current_direction = DIR_DOWN then
          direction_load <= '1';
          next_direction <= DIR_DOWN;
        elsif request_above = '1' then
          direction_load <= '1';
          next_direction <= DIR_UP;
        elsif request_below = '1' then
          direction_load <= '1';
          next_direction <= DIR_DOWN;
        else
          direction_load <= '1';
          next_direction <= DIR_IDLE;          
        end if;

      when others =>
        null;
    end case;
       
  end process;
  
end architecture;
