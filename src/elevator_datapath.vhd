library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

entity elevator_datapath is
port (
  clk : in std_logic;
  rst : in std_logic;
  
  -- Entradas de dados
  local_request_valid : in std_logic;
  local_request_floor : in unsigned(5 downto 0);
  global_request_valid : in std_logic;
  global_request_floor : in unsigned(5 downto 0);
  global_request_dir : in direction_t;
  
  -- Sinais de controle recebidos da PC
  load_local_request : in std_logic;
  load_global_request : in std_logic;
  clear_current_request: in std_logic;
  move_up : in std_logic;
  move_down : in std_logic;
  door_timer_load : in std_logic;
  door_timer_enable : in std_logic;
  direction_load : in std_logic;
  next_direction : in direction_t;
  
  -- Sinais de status enviados à PC
  current_floor : out unsigned(5 downto 0);
  current_direction : out direction_t;
  request_at_current : out std_logic;
  request_above : out std_logic;
  request_below : out std_logic;
  door_timer_done : out std_logic;
  invalid_local_request: out std_logic;
  invalid_global_request : out std_logic;
  pending_requests : out request_vector_t
);
end entity;


architecture behavioral of elevator_datapath is
signal reg_floor: floor_t := 0;
signal reg_direction: direction_t;
signal reg_requests: request_vector_t := (others => '0');
signal reg_door_timer: integer range 0 to DOOR_OPEN_TIME;

begin
  process(clk) is
  begin
    
    if rising_edge(clk) then
      if rst = '1' then
        reg_floor <= 0;
        reg_direction <= DIR_IDLE;
        reg_requests <= (others => '0');
        reg_door_timer <= 0;
      else  
        if move_up = '1' and reg_floor < 32  then
          reg_floor <= reg_floor + 1;
        elsif move_down = '1' and reg_floor > 0 then
          reg_floor <= reg_floor - 1;
        end if;

        if direction_load = '1' then
          reg_direction <= next_direction;
        end if;

        if load_local_request = '1' and local_request_floor <= 32 then
          reg_requests(to_integer(local_request_floor)) <= '1';
        end if;

        if load_global_request = '1' and global_request_floor <= 32 then
          reg_requests(to_integer(global_request_floor)) <= '1';
        end if;
            
        if clear_current_request = '1' then
          reg_requests(reg_floor) <= '0';
        end if;

        if door_timer_load = '1' then
          reg_door_timer <= DOOR_OPEN_TIME;
        elsif door_timer_enable = '1' and reg_door_timer > 0 then
          reg_door_timer <= reg_door_timer - 1;
        end if;
      end if;
    end if;
  
  end process;


  --Combinacional

  current_floor <= to_unsigned(reg_floor, 6);
  current_direction <= reg_direction;
  pending_requests <= reg_requests;

  invalid_local_request <= '1' when (local_request_valid = '1' and local_request_floor > 32) else '0';
  invalid_global_request <= '1' when (global_request_valid = '1' and global_request_floor > 32) else '0';

  door_timer_done <= '1' when reg_door_timer = 0 else '0';

  request_at_current <= reg_requests(reg_floor);

  process(reg_requests, reg_floor) is
    variable tmp_above, tmp_below : std_logic;
  begin
    tmp_above := '0';
    tmp_below := '0';

    for i in 0 to NUM_FLOORS - 1 loop
      if reg_requests(i) = '1' then
        if i > reg_floor then
          tmp_above := '1';
        elsif i < reg_floor then
          tmp_below := '1';
        end if;
      end if;
    end loop;
      request_above <= tmp_above;
      request_below <= tmp_below;
  end process;
  
  

end architecture;
