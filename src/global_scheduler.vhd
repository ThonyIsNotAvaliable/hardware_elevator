library ieee;

use ieee.std_logic_1164.all;

use ieee.numeric_std.all;

use work.elevator_pkg.all;

entity global_scheduler is
  port (
    clk : in std_logic;
    rst : in std_logic;
    hall_call_up : in std_logic_vector(32 downto 0);
    hall_call_down : in std_logic_vector(32 downto 0);
    e0_floor : in unsigned(5 downto 0);
    e1_floor : in unsigned(5 downto 0);
    e2_floor : in unsigned(5 downto 0);
    e0_direction : in direction_t;
    e1_direction : in direction_t;
    e2_direction : in direction_t;
    e0_state : in elevator_state_t;
    e1_state : in elevator_state_t;
    e2_state : in elevator_state_t;
    e0_pending : in request_vector_t;
    e1_pending : in request_vector_t;
    e2_pending : in request_vector_t;
    e0_assign_valid : out std_logic;
    e1_assign_valid : out std_logic;
    e2_assign_valid : out std_logic;
    assign_floor : out unsigned(5 downto 0);
    assign_direction: out direction_t
  );
end entity;
