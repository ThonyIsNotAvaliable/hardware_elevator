library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

entity elevator_control_unit is
  port (
    clk : in std_logic;
    rst : in std_logic;
    
    -- Sinais de status da PO
    request_at_current : in std_logic;
    request_above : in std_logic;
    request_below : in std_logic;
    door_timer_done : in std_logic;
    local_request_valid : in std_logic;
    global_request_valid: in std_logic;
    local_request_valid_floor : in std_logic;
    global_request_valid_floor: in std_logic;
    current_direction : in direction_t; --Diferente do que foi fornecido pelo professor
    
    -- Sinais de controle para a PO
    load_local_request : out std_logic;
    load_global_request : out std_logic;
    clear_current_request : out std_logic;
    move_up : out std_logic;
    move_down : out std_logic;
    door_timer_load : out std_logic;
    door_timer_enable : out std_logic;
    direction_load : out std_logic;
    next_direction : out direction_t;
    
    -- Saídas de estado
    current_state : out elevator_state_t;
    service_done : out std_logic
  );
end entity;

architecture behavioral of elevator_control_unit is
  signal reg_current_state, next_state : elevator_state_t;
begin

  --Decisão de criar o reg_current_state se dá por que não é possível ler um out.
  current_state <= reg_current_state;

  --Sync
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

  process(reg_current_state, request_at_current, request_above, request_below, door_timer_done, current_direction)
  begin
    next_state <= reg_current_state;

    case reg_current_state is
      when IDLE =>
        if request_at_current = '1' then
          next_state <= DOOR_OPENING;
        elsif request_above = '1' then
          next_state <= MOVING_UP;
        elsif request_below = '1' then
          next_state <= MOVING_DOWN;
        end if;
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
      when DOOR_OPENING =>
        next_state <= DOOR_OPEN;
      when DOOR_OPEN =>
        if door_timer_done = '1' then
          next_state <= DOOR_CLOSING;
        end if;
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
    load_local_request <= '0';
    load_global_request <= '0';
    
    if local_request_valid = '1' and local_request_valid_floor = '1' then
      load_local_request <= '1';
    end if;

    if global_request_valid = '1' and global_request_valid_floor = '1' then
      load_global_request <= '1';
    end if;

    case reg_current_state is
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
      when DOOR_OPENING =>
        clear_current_request <= '1';
        door_timer_load <= '1';
        service_done <= '1';
        
      when DOOR_OPEN =>
        door_timer_enable <= '1';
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
