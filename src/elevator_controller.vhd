library ieee;

use ieee.std_logic_1164.all;

use ieee.numeric_std.all;

use work.elevator_pkg.all;


entity elevator_controller is
  port (
    clk : in std_logic;
    rst : in std_logic;
    local_request_valid : in std_logic;
    local_request_floor : in unsigned(5 downto 0);
    assigned_request_valid : in std_logic;
    assigned_request_floor : in unsigned(5 downto 0);
    assigned_direction : in direction_t;
    current_floor : out unsigned(5 downto 0);
    current_direction : out direction_t;
    current_state : out elevator_state_t;
    pending_requests : out request_vector_t;
    service_done : out std_logic;
    serviced_floor : out unsigned(5 downto 0);
    served_up : out std_logic;
    served_down : out std_logic
  );
end entity;

architecture structural of elevator_controller is
    signal request_at_current : std_logic;
    signal request_above : std_logic;
    signal request_below : std_logic;
    signal door_timer_done : std_logic;
        
    signal local_request_valid_floor : std_logic;
    signal global_request_valid_floor: std_logic;

    --adasd
    signal load_local_request : std_logic;
    signal load_global_request : std_logic;
    signal clear_current_request : std_logic;
    signal move_up : std_logic;
    signal move_down : std_logic;
    signal door_timer_load : std_logic;
    signal door_timer_enable : std_logic;
    signal direction_load : std_logic;
    signal next_direction : direction_t;
    
    signal inv_local_sig, inv_global_sig : std_logic;

    signal floor_sig : unsigned(5 downto 0);
    signal direction_sig : direction_t;
  
begin

  local_request_valid_floor <= not inv_local_sig;
  global_request_valid_floor <= not inv_global_sig;

  current_floor <= floor_sig;
  serviced_floor <= floor_sig;
  current_direction <= direction_sig;

  pc: entity work.elevator_control_unit
  port map(
    clk => clk,
    rst => rst,
    
    request_at_current => request_at_current,
    request_above => request_above,
    request_below => request_below,
    door_timer_done => door_timer_done,
    current_direction => direction_sig,
    local_request_valid => local_request_valid,
    global_request_valid => assigned_request_valid,
    local_request_valid_floor => local_request_valid_floor,
    global_request_valid_floor => global_request_valid_floor,
    --a
    load_local_request => load_local_request,
    load_global_request => load_global_request,
    clear_current_request => clear_current_request,
    move_up => move_up,
    move_down => move_down,
    door_timer_load => door_timer_load,
    door_timer_enable => door_timer_enable,
    direction_load => direction_load,
    next_direction => next_direction,
    --saídas
    current_state => current_state,
    service_done => service_done
  );

  po: entity work.elevator_datapath
  port map(
    clk => clk,
    rst => rst,
    local_request_valid => local_request_valid,
    local_request_floor => local_request_floor,
    global_request_valid => assigned_request_valid,
    global_request_floor => assigned_request_floor,
    global_request_dir => assigned_direction,

    load_local_request => load_local_request,
    load_global_request => load_global_request,
    clear_current_request => clear_current_request,
    move_up => move_up,
    move_down => move_down,
    door_timer_load => door_timer_load,
    door_timer_enable => door_timer_enable,
    direction_load => direction_load,
    next_direction => next_direction,
    current_floor => floor_sig,
    current_direction => direction_sig,
    request_at_current => request_at_current,
    request_above => request_above,
    request_below => request_below,
    door_timer_done => door_timer_done,
    invalid_local_request => inv_local_sig,
    invalid_global_request => inv_global_sig,
    pending_requests => pending_requests,
    served_up => served_up, 
    served_down => served_down
  );

  
end architecture;

