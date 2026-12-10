library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


package elevator_pkg is
  constant NUM_FLOORS : natural := 33;
  constant NUM_ELEVATORS : natural := 3;
  constant FLOOR_BITS : natural := 6;
  constant DOOR_OPEN_TIME : natural := 3;
  subtype floor_t is integer range 0 to NUM_FLOORS - 1;
  
  type direction_t is (
    DIR_DOWN,
    DIR_IDLE,
    DIR_UP
  );
  
  type elevator_state_t is (
    IDLE,
    MOVING_UP,
    MOVING_DOWN,
    DOOR_OPENING,
    DOOR_OPEN,
    DOOR_CLOSING,
    OUT_OF_SERVICE
);

  type scheduler_state_t is (
    EVALUATE,
    DISPATCH
  );

  type age_t is array (natural range <>) of unsigned(4 downto 0);
  
  type owner_t is array (natural range <>) of unsigned(1 downto 0);

subtype request_vector_t is std_logic_vector(NUM_FLOORS - 1 downto 0);
end package;
