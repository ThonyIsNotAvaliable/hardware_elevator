library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

entity scheduler_datapath is
  port (
    clk : in std_logic;
    rst : in std_logic;

    -- Chamadas dos andares (0 a 32)
    hall_call_up : in request_vector_t;
    hall_call_down : in request_vector_t;

    -- Dados recebidos dos 3 elevadores
    e0_floor : in unsigned(5 downto 0);
    e1_floor : in unsigned(5 downto 0);
    e2_floor : in unsigned(5 downto 0);
    e0_direction : in direction_t;
    e1_direction : in direction_t;
    e2_direction : in direction_t;
    e0_state : in elevator_state_t;
    e1_state : in elevator_state_t;
    e2_state : in elevator_state_t;
    e0_pending_requests : in request_vector_t;
    e1_pending_requests : in request_vector_t;
    e2_pending_requests : in request_vector_t;

    -- Done de todos os elevadores
    e0_service_done : in std_logic;
    e1_service_done : in std_logic;
    e2_service_done : in std_logic;
    e0_serviced_floor : in unsigned(5 downto 0);
    e1_serviced_floor : in unsigned(5 downto 0);
    e2_serviced_floor : in unsigned(5 downto 0);

    -- Sinais vindos da PC
    capture_calls : in std_logic;
    clear_serviced : in std_logic;
    age_increment : in std_logic;
    commit_dispatch : in std_logic;

    -- Sinais enviados para a PC
    has_pending_call : out std_logic;
    any_elevator_available : out std_logic;
    starvation_alert : out std_logic;
    best_elevator : out unsigned(1 downto 0); -- 00=E0, 01=E1, 10=E2

    -- Dados da chamada selecionada
    cand_floor : out unsigned(5 downto 0);
    cand_dir : out direction_t
  );
end entity;

architecture behavioral of scheduler_datapath is 
  constant STARVATION_LIMIT : unsigned(4 downto 0) := to_unsigned(24, 5);
  constant MAX_COST : unsigned(8 downto 0) := (others => '1');

  signal reg_pending_up, reg_pending_down, reg_assigned_up, reg_assigned_down : request_vector_t;
  signal owner_up, owner_down : owner_t(32 downto 0);
  
  signal age_up, age_down : age_t;

  signal sig_cand_dir : direction_t;
  signal sig_cand_floor: unsigned(5 downto 0);
  signal sig_best_elevator : unsigned(1 downto 0);
  signal sig_starvation : std_logic;
  
begin
  cand_floor <= sig_cand_floor;
  cand_dir <= sig_cand_dir;
  best_elevator <= sig_best_elevator;
  starvation_alert <= sig_starvation;


  process(clk)
    variable v_floor_idx : integer range 0 to 63;
    variable v_srv_idx : integer range 0 to 63;
    
    variable v_pending_up : request_vector_t;
    variable v_assigned_up : request_vector_t;

    variable v_pending_down : request_vector_t;
    variable v_assigned_down : request_vector_t;
    
  begin
    if rising_edge(clk) then
      if rst = '1' then
        reg_pending_up <= (others => '0');
        reg_pending_down <= (others => '0');

        reg_assigned_up <= (others => '0');
        reg_assigned_down <= (others => '0');

        owner_up <= (others => to_unsigned(0, 2));
        owner_down <= (others => to_unsigned(0, 2));

        age_up <= (others => to_unsigned(0, 5));
        age_down <= (others => to_unsigned(0, 5));
                
      else
        v_pending_up    := reg_pending_up;
        v_pending_down  := reg_pending_down;
        v_assigned_up   := reg_assigned_up;
        v_assigned_down := reg_assigned_down;

        -- Baixa as chamadas confirmadas pelo elevador responsável.
        if clear_serviced = '1' then
          if e0_service_done = '1' then
            v_srv_idx := to_integer(e0_serviced_floor);
            if v_srv_idx <= 32 then
              if v_assigned_up(v_srv_idx) = '1' and owner_up(v_srv_idx) = "00" then
                v_assigned_up(v_srv_idx) := '0';
              end if;
              if v_assigned_down(v_srv_idx) = '1' and owner_down(v_srv_idx) = "00" then
                v_assigned_down(v_srv_idx) := '0';
              end if;
            end if;
          end if;

          if e1_service_done = '1' then
            v_srv_idx := to_integer(e1_serviced_floor);
            if v_srv_idx <= 32 then
              if v_assigned_up(v_srv_idx) = '1' and owner_up(v_srv_idx) = "01" then
                v_assigned_up(v_srv_idx) := '0';
              end if;
              if v_assigned_down(v_srv_idx) = '1' and owner_down(v_srv_idx) = "01" then
                v_assigned_down(v_srv_idx) := '0';
              end if;
            end if;
          end if;

          if e2_service_done = '1' then
            v_srv_idx := to_integer(e2_serviced_floor);
            if v_srv_idx <= 32 then
              if v_assigned_up(v_srv_idx) = '1' and owner_up(v_srv_idx) = "10" then
                v_assigned_up(v_srv_idx) := '0';
              end if;
              if v_assigned_down(v_srv_idx) = '1' and owner_down(v_srv_idx) = "10" then
                v_assigned_down(v_srv_idx) := '0';
              end if;
            end if;
          end if;
        end if;

        --Move os pendentes para a atribuida e então grava o dono.
        if commit_dispatch = '1' then
          v_floor_idx := to_integer(sig_cand_floor);

          if v_floor_idx <= 32 then
            if sig_cand_dir = DIR_UP then
              v_pending_up(v_floor_idx) := '0';
              v_assigned_up(v_floor_idx) := '1';
              owner_up(v_floor_idx) <= sig_best_elevator;
              age_up(v_floor_idx) <= to_unsigned(0, 5);

            elsif sig_cand_dir = DIR_DOWN then
              v_pending_down(v_floor_idx) := '0';
              v_assigned_down(v_floor_idx) := '1';
              owner_down(v_floor_idx) <= sig_best_elevator;
              age_down(v_floor_idx) <= to_unsigned(0, 5);
            end if;
          end if;
        end if;
        
      
        if capture_calls = '1' then
          v_pending_up(32) := '0';
          for i in 31 downto 0 loop
            if hall_call_up(i) = '1' and v_assigned_up(i) = '0' then
              v_pending_up(i) := '1';
            end if;
          end loop;

          v_pending_down(0) := '0';
          for i in 32 downto 1 loop
            if hall_call_down(i) = '1' and v_assigned_down(i) = '0' then
              v_pending_down(i) := '1';
            end if;
          end loop;
        end if;

        
        --Aqui o contador de idade é incrementado
        if age_increment = '1' then
          for i in 32 downto 0 loop
            if v_pending_up(i) = '1' then
              if age_up(i) < 31 then
                age_up(i) <= age_up(i) + 1;
              end if;
            else
              age_up(i) <= to_unsigned(0, 5);
            end if;

            if v_pending_down(i) = '1' then
              if age_down(i) < 31 then
                age_down(i) <= age_down(i) + 1;
              end if;
            else
              age_down(i) <= to_unsigned(0, 5);
            end if;
          end loop;
        end if;

        --Aqui usamos as variáveis para atualizar os registros
        reg_pending_up <= v_pending_up;
        reg_pending_down <= v_pending_down;
        reg_assigned_up <= v_assigned_up;
        reg_assigned_down <= v_assigned_down;
                     
      end if;
    end if;
  end process;

  -- Processo de seleção de chamada.

  process(reg_pending_up, reg_pending_down, age_up, age_down)
    variable v_found : std_logic;
    variable v_starvation : std_logic;
    variable v_sel_floor : unsigned(5 downto 0);
    variable v_sel_dir : direction_t;
  begin
    v_found := '0';
    v_starvation := '0';
    v_sel_floor := (others => '0');
    v_sel_dir := DIR_IDLE;

    -- Aplicação da política anti-starvation, priorizando as chamadas que atingiram oi limite

    for i in 0 to 32 loop
      if v_found = '0' then
        if reg_pending_up(i) = '1' and age_up(i) >= STARVATION_LIMIT then
          v_found := '1';
          v_starvation := '1';
          v_sel_floor := to_unsigned(i, 6);
          v_sel_dir := DIR_UP;

        elsif reg_pending_down(i) = '1' and age_down(i) >= STARVATION_LIMIT then
          v_found := '1';
          v_starvation := '1';
          v_sel_floor := to_unsigned(i, 6);
          v_sel_dir := DIR_DOWN;
        end if;
      end if;
    end loop;


    -- Buscando resto das chamadas
    if v_found = '0' then
      for i in 0 to 32 loop
        if v_found = '0' then
          if reg_pending_up(i) = '1' then
            v_found := '1';
            v_sel_floor := to_unsigned(i, 6);
            v_sel_dir := DIR_UP;
          elsif reg_pending_down(i) = '1' then
            v_found := '1';
            v_sel_floor := to_unsigned(i, 6);
            v_sel_dir := DIR_DOWN;
          end if;
        end if;
      end loop;
    end if;

    has_pending_call <= v_found;
    sig_starvation <= v_starvation;
    sig_cand_floor <= v_sel_floor;
    sig_cand_dir <= v_sel_dir;
    
  end process;

  process(
    sig_cand_floor, sig_cand_dir, sig_starvation,
    e0_floor, e1_floor, e2_floor,
    e0_direction, e1_direction, e2_direction,
    e0_state, e1_state, e2_state,
    e0_pending_requests, e1_pending_requests, e2_pending_requests
  )
    variable v_dist0, v_dist1, v_dist2 : unsigned(5 downto 0);
    variable v_load0, v_load1, v_load2 : integer range 0 to 33;
    variable v_pen0, v_pen1, v_pen2 : unsigned(8 downto 0);
    variable v_cost0, v_cost1, v_cost2 : unsigned(8 downto 0);
    variable v_min_cost : unsigned(8 downto 0);
    variable v_winner : unsigned(1 downto 0);
    variable v_avail0, v_avail1, v_avail2 : std_logic;
  begin
    if e0_state /= OUT_OF_SERVICE then
      v_avail0 := '1';
    else
      v_avail0 := '0';
    end if;

    if e1_state /= OUT_OF_SERVICE then
      v_avail1 := '1';
    else
      v_avail1 := '0';
    end if;
    
    if e2_state /= OUT_OF_SERVICE then
      v_avail2 := '1';
    else
      v_avail2 := '0';
    end if;

    any_elevator_available <= v_avail0 or v_avail1 or v_avail2;

    -- Calcula as distâncias até o andar
    if e0_floor >= sig_cand_floor then
      v_dist0 := e0_floor - sig_cand_floor;
    else
      v_dist0 := sig_cand_floor - e0_floor;
    end if;
    

    if e1_floor >= sig_cand_floor then
      v_dist1 := e1_floor - sig_cand_floor;
    else
      v_dist1 := sig_cand_floor - e1_floor;
    end if;
    

    if e2_floor >= sig_cand_floor then
      v_dist2 := e2_floor - sig_cand_floor;
    else
      v_dist2 := sig_cand_floor - e2_floor;
    end if;

    -- Contagem dos destinos pendentes de cada elevador
    v_load0 := 0;
    v_load1 := 0;
    v_load2 := 0;
    for i in 0 to 32 loop
      if e0_pending_requests(i) = '1' then v_load0 := v_load0 + 1; end if;
      if e1_pending_requests(i) = '1' then v_load1 := v_load1 + 1; end if;
      if e2_pending_requests(i) = '1' then v_load2 := v_load2 + 1; end if;
    end loop;

    -- Aplicando penalidade de direção oposta
    if sig_starvation = '1' or e0_state = IDLE or e0_direction = DIR_IDLE or
       (sig_cand_dir = DIR_UP and e0_direction = DIR_UP and e0_floor <= sig_cand_floor) or
       (sig_cand_dir = DIR_DOWN and e0_direction = DIR_DOWN and e0_floor >= sig_cand_floor) then
      v_pen0 := to_unsigned(0, 9);
    else
      v_pen0 := to_unsigned(32, 9);
    end if;

    if sig_starvation = '1' or e1_state = IDLE or e1_direction = DIR_IDLE or
       (sig_cand_dir = DIR_UP and e1_direction = DIR_UP and e1_floor <= sig_cand_floor) or
       (sig_cand_dir = DIR_DOWN and e1_direction = DIR_DOWN and e1_floor >= sig_cand_floor) then
      v_pen1 := to_unsigned(0, 9);
    else
      v_pen1 := to_unsigned(32, 9);
    end if;

    if sig_starvation = '1' or e2_state = IDLE or e2_direction = DIR_IDLE or
       (sig_cand_dir = DIR_UP and e2_direction = DIR_UP and e2_floor <= sig_cand_floor) or
       (sig_cand_dir = DIR_DOWN and e2_direction = DIR_DOWN and e2_floor >= sig_cand_floor) then
      v_pen2 := to_unsigned(0, 9);
    else
      v_pen2 := to_unsigned(32, 9);
    end if;


    -- Calculo de custo
    if v_avail0 = '1' then
      v_cost0 := shift_left(resize(v_dist0, 9), 1) + v_pen0 + shift_left(to_unsigned(v_load0, 9), 2);
    else
      v_cost0 := MAX_COST;
    end if;

    if v_avail1 = '1' then
      v_cost1 := shift_left(resize(v_dist1, 9), 1) + v_pen1 + shift_left(to_unsigned(v_load1, 9), 2);
    else
      v_cost1 := MAX_COST;
    end if;

    if v_avail2 = '1' then
      v_cost2 := shift_left(resize(v_dist2, 9), 1) + v_pen2 + shift_left(to_unsigned(v_load2, 9), 2);
    else
      v_cost2 := MAX_COST;
    end if;

    -- Desempate onde o e0 tem prioridade sobre e1 e este sobre o e2
    v_min_cost := v_cost0;
    v_winner   := "00";

    if v_cost1 < v_min_cost then
      v_min_cost := v_cost1;
      v_winner   := "01";
    end if;

    if v_cost2 < v_min_cost then
      v_min_cost := v_cost2;
      v_winner   := "10";
    end if;

    sig_best_elevator <= v_winner;
  
  end process;
  

  

end architecture;
