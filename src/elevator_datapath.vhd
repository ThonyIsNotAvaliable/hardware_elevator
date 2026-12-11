library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

-------------------------------------------------------------------------------
-- Módulo: elevator_datapath (PO do Elevador)
-- Armazena e manipula todos os dados da cabine (andar atual, direção, vetores
-- de requisições e temporizador de porta), fornecendo sinais de status à PC.
-------------------------------------------------------------------------------

entity elevator_datapath is
port (
  clk : in std_logic;
  rst : in std_logic;
  
  -- Entradas de dados da cabine e do escalonador global
  local_request_valid  : in std_logic;
  local_request_floor  : in unsigned(5 downto 0);
  global_request_valid : in std_logic;
  global_request_floor : in unsigned(5 downto 0);
  global_request_dir   : in direction_t;
  
  -- Sinais de controle recebidos da PC (elevator_control_unit)
  load_local_request    : in std_logic;
  load_global_request   : in std_logic;
  clear_current_request : in std_logic;
  move_up               : in std_logic;
  move_down             : in std_logic;
  door_timer_load       : in std_logic;
  door_timer_enable     : in std_logic;
  direction_load        : in std_logic;
  next_direction        : in direction_t;
  
  -- Sinais de status enviados à PC e ao módulo superior
  current_floor          : out unsigned(5 downto 0);
  current_direction      : out direction_t;
  request_at_current     : out std_logic;
  request_above          : out std_logic;
  request_below          : out std_logic;
  door_timer_done        : out std_logic;
  invalid_local_request  : out std_logic;
  invalid_global_request : out std_logic;
  pending_requests       : out request_vector_t;
  served_up              : out std_logic;
  served_down            : out std_logic
);
end entity;


architecture behavioral of elevator_datapath is
  signal reg_floor: floor_t := 0;
  signal reg_direction: direction_t;

  -- Os pedidos são mantidos em três vetores distintos (internos, externos de
  -- subida e externos de descida) para permitir parada seletiva por direção.
  signal reg_local_req: request_vector_t := (others => '0');
  signal reg_ext_up: request_vector_t    := (others => '0');
  signal reg_ext_down: request_vector_t  := (others => '0');
  signal reg_door_timer: integer range 0 to DOOR_OPEN_TIME;

  signal sig_all_requests: request_vector_t; 
  signal sig_req_above, sig_req_below: std_logic;
  
begin

  request_above <= sig_req_above;
  request_below <= sig_req_below;

  -- Processo síncrono: atualização dos registradores sob comando da PC
  process(clk) is
  begin
    
    if rising_edge(clk) then
      if rst = '1' then
        reg_floor      <= 0;
        reg_direction  <= DIR_IDLE;
        reg_local_req  <= (others => '0');
        reg_ext_up     <= (others => '0');
        reg_ext_down   <= (others => '0');
        reg_door_timer <= 0;
      else
        -- Saturação nos limites do edifício (0 - 32): impede ultrapassagem
        if move_up = '1' and reg_floor < 32  then
          reg_floor <= reg_floor + 1;
        elsif move_down = '1' and reg_floor > 0 then
          reg_floor <= reg_floor - 1;
        end if;

        -- Guarda de faixa (<= 32) evita erro de índice fora do vetor (33 - 63)
        if direction_load = '1' then
          reg_direction <= next_direction;
        end if;

        if load_local_request = '1' and local_request_floor <= 32 then
          reg_local_req(to_integer(local_request_floor))   <= '1';
        end if;

        if load_global_request = '1' and global_request_floor <= 32 then
          if global_request_dir = DIR_UP then
            reg_ext_up(to_integer(global_request_floor))   <= '1';
          elsif global_request_dir = DIR_DOWN then
            reg_ext_down(to_integer(global_request_floor)) <= '1';
          end if;
        end if;
        
        -- Limpeza seletiva de requisições ao abrir a porta no andar atual:
        -- Sempre limpa o pedido interno; 
        -- Chamadas externas do sentido oposto só são limpas se não houver 
        -- mais pedidos adiante. (ponto de inversão)
        if clear_current_request = '1' then
          reg_local_req(reg_floor) <= '0';

          if reg_direction = DIR_UP then
            reg_ext_up(reg_floor)     <= '0';
            if sig_req_above = '0' then
              reg_ext_down(reg_floor) <= '0';
            end if;
          elsif reg_direction = DIR_DOWN then
            reg_ext_down(reg_floor) <= '0';
            if sig_req_below = '0' then
              reg_ext_up(reg_floor) <= '0';
            end if;
          else
            reg_ext_up(reg_floor)   <= '0';
            reg_ext_down(reg_floor) <= '0';
          end if;
        end if;

        -- Temporizador de porta aberta (carregado em DOOR_OPENING, decrementado em DOOR_OPEN)
        if door_timer_load = '1' then
          reg_door_timer <= DOOR_OPEN_TIME;
        elsif door_timer_enable = '1' and reg_door_timer > 0 then
          reg_door_timer <= reg_door_timer - 1;
        end if;
      end if;
    end if;
  
  end process;

  -- Lógica Combinacional de Status e Comparadores
  
  served_up <= '1' when clear_current_request = '1' and
      (reg_direction /= DIR_DOWN or sig_req_below = '0') else '0';
  served_down <= '1' when clear_current_request = '1' and
      (reg_direction /= DIR_UP or sig_req_above = '0') else '0';

  -- Consolida todos os pedidos pendentes para cálculo de direção e status global
  sig_all_requests <= reg_local_req or reg_ext_up or reg_ext_down;

  current_floor     <= to_unsigned(reg_floor, 6);
  current_direction <= reg_direction;
  pending_requests  <= sig_all_requests;

  -- Sinalização explícita para códigos de andar inválidos (33 a 63)
  invalid_local_request  <= '1' when (local_request_valid = '1' and local_request_floor > 32) else '0';
  invalid_global_request <= '1' when (global_request_valid = '1' and global_request_floor > 32) else '0';

  door_timer_done <= '1' when reg_door_timer = 0 else '0';

  -- Comparadores varrem os 33 andares para indicar se há pendências acima ou abaixo
  process(sig_all_requests, reg_floor) is
    variable tmp_above, tmp_below : std_logic;
  begin
    tmp_above := '0';
    tmp_below := '0';

    for i in 0 to NUM_FLOORS - 1 loop
      if sig_all_requests(i) = '1' then
        if i > reg_floor then
          tmp_above := '1';
        elsif i < reg_floor then
          tmp_below := '1';
        end if;
      end if;
    end loop;
      sig_req_above <= tmp_above;
      sig_req_below <= tmp_below;
  end process;


  -- Decisão da parada no andar respeitando o sentido do elevado:
  -- Pedido interno de parada sempre para;
  -- Pedido externo só para ou caso esteja no sentido do elevador, ou caso o
  -- elevador esteja parado ou num ponto de inversão.
  process(reg_floor, reg_direction, reg_local_req, reg_ext_up, reg_ext_down, sig_req_above, sig_req_below)
  begin
    if reg_local_req(reg_floor) = '1' then
      request_at_current <= '1';
    elsif reg_direction = DIR_UP and (reg_ext_up(reg_floor) = '1' or 
          (reg_ext_down(reg_floor) = '1' and sig_req_above = '0')) then
      request_at_current <= '1';
    elsif reg_direction = DIR_DOWN and (reg_ext_down(reg_floor) = '1' or
          (reg_ext_up(reg_floor) = '1' and sig_req_below = '0')) then
      request_at_current <= '1';
    elsif reg_direction = DIR_IDLE and (reg_ext_up(reg_floor) = '1' or
          reg_ext_down(reg_floor) = '1') then
      request_at_current <= '1';
    else
      request_at_current <= '0';
    end if;

  end process;
  
  

end architecture;