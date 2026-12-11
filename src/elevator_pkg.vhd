library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-------------------------------------------------------------------------------
-- Pacote: elevator_pkg
-- Centraliza constantes, subtipos com faixa restrita e tipos enumerados
-- compartilhados entre os elevadores e o escalonador global.
-------------------------------------------------------------------------------

package elevator_pkg is
  constant NUM_FLOORS     : natural := 33; -- Andares (0 - 32)
  constant NUM_ELEVATORS  : natural := 3;  -- Cabines (E0, E1 e E2)
  constant FLOOR_BITS     : natural := 6;  -- Largura de bits para representação dos andares
  constant DOOR_OPEN_TIME : natural := 3;  -- Num. de ciclos de permanência no estado DOOR_OPEN

  -- Subtipo inteiro com faixa explícita (restrição de implementação do projeto)
  subtype floor_t is integer range 0 to NUM_FLOORS - 1;
  
  -- Direção lógica de deslocamento de cada cabine e das chamadas externas
  type direction_t is (
    DIR_DOWN,
    DIR_IDLE,
    DIR_UP
  );
  
  -- Estados operacionais da FSM do elevador
  type elevator_state_t is (
    IDLE,
    MOVING_UP,
    MOVING_DOWN,
    DOOR_OPENING,
    DOOR_OPEN,
    DOOR_CLOSING,
    OUT_OF_SERVICE
  );

  -- Estados da FSM do escalonador global
  type scheduler_state_t is (
    EVALUATE,
    DISPATCH
  );

  -- Vetor contador de 5 bits (0 - 31) por andar para política anti-starvation
  type age_t is array (natural range <>) of unsigned(4 downto 0);
  -- Vetor código de 2 bits ("00"=E0, "01"=E1, "10"=E2) do elevador dono da chamada
  type owner_t is array (natural range <>) of unsigned(1 downto 0);

  subtype request_vector_t is std_logic_vector(NUM_FLOORS - 1 downto 0);
end package;