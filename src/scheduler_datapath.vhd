library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;

-----------------------------------------------------------------------------
-- Módulo: scheduler_datapath (PO do Escalonador Global)
-- Gerencia os registradores de chamadas externas (pendentes e atribuídas),
-- controle de posse, contadores anti-starvation, seleção da próxima chamada
-- chamada e cálculo de custo/desempate entre E0, E1 e E2.
-----------------------------------------------------------------------------

entity scheduler_datapath is
  port (
    clk : in std_logic;
    rst : in std_logic;

    -- Chamadas externas dos andares (0 a 32)
    hall_call_up   : in request_vector_t;
    hall_call_down : in request_vector_t;

    -- Dados recebidos dos 3 elevadores
    e0_floor            : in unsigned(5 downto 0);
    e1_floor            : in unsigned(5 downto 0);
    e2_floor            : in unsigned(5 downto 0);
    e0_direction        : in direction_t;
    e1_direction        : in direction_t;
    e2_direction        : in direction_t;
    e0_state            : in elevator_state_t;
    e1_state            : in elevator_state_t;
    e2_state            : in elevator_state_t;
    e0_pending_requests : in request_vector_t;
    e1_pending_requests : in request_vector_t;
    e2_pending_requests : in request_vector_t;

    -- Confirmação de atendimento de cada elevador
    e0_served_up      : in std_logic;
    e1_served_up      : in std_logic;
    e2_served_up      : in std_logic;
    e0_served_down    : in std_logic;
    e1_served_down    : in std_logic;
    e2_served_down    : in std_logic;
    e0_serviced_floor : in unsigned(5 downto 0);
    e1_serviced_floor : in unsigned(5 downto 0);
    e2_serviced_floor : in unsigned(5 downto 0);

    -- Sinais vindos da PC
    capture_calls   : in std_logic;
    clear_serviced  : in std_logic;
    age_increment   : in std_logic;
    commit_dispatch : in std_logic;

    -- Sinais enviados para a PC
    has_pending_call       : out std_logic;
    any_elevator_available : out std_logic;
    starvation_alert       : out std_logic;
    best_elevator : out unsigned(1 downto 0); -- 00=E0, 01=E1, 10=E2

    -- Dados da chamada candidata selecionada para despacho
    cand_floor : out unsigned(5 downto 0);
    cand_dir   : out direction_t
  );
end entity;

architecture behavioral of scheduler_datapath is
  -- Limite de ciclos em espera antes de a chamada ganhar prioridade máxima
  constant STARVATION_LIMIT : unsigned(4 downto 0) := to_unsigned(24, 5);

  constant MAX_COST         : unsigned(7 downto 0) := (others => '1');

  -- Separação explícita entre chamadas pendentes e chamadas já atribuídas.
  signal reg_pending_up, reg_pending_down   : request_vector_t := (others => '0');
  signal reg_assigned_up, reg_assigned_down : request_vector_t := (others => '0');

  -- Registra qual elevador ("00", "01" ou "10") é o dono de cada chamada atribuída
  signal owner_up, owner_down : owner_t(32 downto 0);
  
  -- Contadores de idade (5 bits) para detectar e evitar starvation por andar
  signal age_up, age_down : age_t(32 downto 0);

  signal sig_cand_dir      : direction_t;
  signal sig_cand_floor    : unsigned(5 downto 0);
  signal sig_best_elevator : unsigned(1 downto 0);
  signal sig_starvation    : std_logic;
  
begin
  cand_floor       <= sig_cand_floor;
  cand_dir         <= sig_cand_dir;
  best_elevator    <= sig_best_elevator;
  starvation_alert <= sig_starvation;

  -- (Síncrono) Ciclo de vida das chamadas
  process(clk)
    variable v_floor_idx : integer range 0 to 63;
    variable v_srv_idx   : integer range 0 to 63;
    
    variable v_pending_up    : request_vector_t;
    variable v_assigned_up   : request_vector_t;
    variable v_pending_down  : request_vector_t;
    variable v_assigned_down : request_vector_t;

    variable v_owner_up, v_owner_down : owner_t(32 downto 0);

    procedure baixa(up, down : std_logic; floor : unsigned(5 downto 0);
                    id : unsigned(1 downto 0)) is
      variable f : integer range 0 to 63;
    begin
      f := to_integer(floor);
      if f <= 32 then
        if up = '1' and v_owner_up(f) = id then
          v_assigned_up(f) := '0';
        end if;
        if down = '1' and v_owner_down(f) = id then
          v_assigned_down(f) := '0';
        end if;
      end if;
    end procedure;
    
  begin
    if rising_edge(clk) then
      if rst = '1' then
        reg_pending_up    <= (others => '0');
        reg_pending_down  <= (others => '0');
        reg_assigned_up   <= (others => '0');
        reg_assigned_down <= (others => '0');

        owner_up   <= (others => to_unsigned(0, 2));
        owner_down <= (others => to_unsigned(0, 2));
        age_up     <= (others => to_unsigned(0, 5));
        age_down   <= (others => to_unsigned(0, 5));
                
      else
        v_pending_up    := reg_pending_up;
        v_pending_down  := reg_pending_down;
        v_assigned_up   := reg_assigned_up;
        v_assigned_down := reg_assigned_down;
        v_owner_up      := owner_up; 
        v_owner_down    := owner_down;

        -- Move os pendentes para a atribuida e então grava o dono.
        if commit_dispatch = '1' then
          v_floor_idx := to_integer(sig_cand_floor);

          if v_floor_idx <= 32 then
            if sig_cand_dir = DIR_UP then
              v_pending_up(v_floor_idx) := '0';
              v_assigned_up(v_floor_idx) := '1';
              v_owner_up(v_floor_idx) := sig_best_elevator;
              age_up(v_floor_idx) <= to_unsigned(0, 5);

            elsif sig_cand_dir = DIR_DOWN then
              v_pending_down(v_floor_idx) := '0';
              v_assigned_down(v_floor_idx) := '1';
              v_owner_down(v_floor_idx) := sig_best_elevator;
              age_down(v_floor_idx) <= to_unsigned(0, 5);
            end if;
          end if;
        end if;
        
        -- Baixa das chamadas atendidas.
        if clear_serviced = '1' then
          baixa(e0_served_up, e0_served_down, e0_serviced_floor, "00");
          baixa(e1_served_up, e1_served_down, e1_serviced_floor, "01");
          baixa(e2_served_up, e2_served_down, e2_serviced_floor, "10");
        end if;
      
        -- Captura de novas chamadas externas.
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

        
        -- Atualização dos contadoes de idade (satura em 31 enquanto pendente)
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

        -- Gravação final nos registradores físicos
        reg_pending_up    <= v_pending_up;
        reg_pending_down  <= v_pending_down;
        reg_assigned_up   <= v_assigned_up;
        reg_assigned_down <= v_assigned_down;
        owner_up          <= v_owner_up;
        owner_down        <= v_owner_down;
                     
      end if;
    end if;
  end process;

  -- (Combinacional) Processo de seleção de chamada.
  process(reg_pending_up, reg_pending_down, age_up, age_down)
    variable v_found      : std_logic;
    variable v_starvation : std_logic;
    variable v_sel_floor  : unsigned(5 downto 0);
    variable v_sel_dir    : direction_t;
  begin
    v_found      := '0';
    v_starvation := '0';
    v_sel_floor  := (others => '0');
    v_sel_dir    := DIR_IDLE;

    -- Aplicação da política anti-starvation, priorizando as chamadas que atingiram o limite
    for i in 0 to 32 loop
      if v_found = '0' then
        if reg_pending_up(i) = '1' and age_up(i) >= STARVATION_LIMIT then
          v_found      := '1';
          v_starvation := '1';
          v_sel_floor  := to_unsigned(i, 6);
          v_sel_dir    := DIR_UP;
        elsif reg_pending_down(i) = '1' and age_down(i) >= STARVATION_LIMIT then
          v_found      := '1';
          v_starvation := '1';
          v_sel_floor  := to_unsigned(i, 6);
          v_sel_dir    := DIR_DOWN;
        end if;
      end if;
    end loop;


    -- Busca padrão caso nenhuma chamada esteja em starvation
    if v_found = '0' then
      for i in 0 to 32 loop
        if v_found = '0' then
          if reg_pending_up(i) = '1' then
            v_found     := '1';
            v_sel_floor := to_unsigned(i, 6);
            v_sel_dir   := DIR_UP;
          elsif reg_pending_down(i) = '1' then
            v_found     := '1';
            v_sel_floor := to_unsigned(i, 6);
            v_sel_dir   := DIR_DOWN;
          end if;
        end if;
      end loop;
    end if;

    has_pending_call <= v_found;
    sig_starvation   <= v_starvation;
    sig_cand_floor   <= v_sel_floor;
    sig_cand_dir     <= v_sel_dir;
  end process;

  -- (Combinacional) Avaliação de custoo e arbitragem entre cabines.
  process(
    sig_cand_floor, sig_cand_dir,
    e0_floor, e1_floor, e2_floor,
    e0_direction, e1_direction, e2_direction,
    e0_state, e1_state, e2_state,
    e0_pending_requests, e1_pending_requests, e2_pending_requests
  )
    variable v_dist0, v_dist1, v_dist2    : unsigned(5 downto 0);
    variable v_class0, v_class1, v_class2 : unsigned(1 downto 0);
    variable v_cost0, v_cost1, v_cost2    : unsigned(7 downto 0);
    variable v_min_cost                   : unsigned(7 downto 0);
    variable v_winner                     : unsigned(1 downto 0);
    variable v_avail0, v_avail1, v_avail2 : std_logic;
  begin
    -- Verifica disponibilidade (elevadores em OUT_OF_SERVICE são bloqueados)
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

    
    -- Classificação de prioridade:
    -- 00 = parado no mesmo andar
    -- 01 = mesmo movimento da chamada
    -- 10 = livre
    -- 11 = outros casos
    if e0_floor = sig_cand_floor and
       (e0_state = IDLE or e0_state = DOOR_OPENING or e0_state = DOOR_OPEN or e0_state = DOOR_CLOSING) then
      v_class0 := "00";
    elsif (sig_cand_dir = DIR_UP and e0_direction = DIR_UP and e0_floor <= sig_cand_floor) or
          (sig_cand_dir = DIR_DOWN and e0_direction = DIR_DOWN and e0_floor >= sig_cand_floor) then
      v_class0 := "01";
    elsif unsigned(e0_pending_requests) = 0 then
      v_class0 := "10";
    else
      v_class0 := "11";
    end if;

    if e1_floor = sig_cand_floor and
       (e1_state = IDLE or e1_state = DOOR_OPENING or e1_state = DOOR_OPEN or e1_state = DOOR_CLOSING) then
      v_class1 := "00";
    elsif (sig_cand_dir = DIR_UP and e1_direction = DIR_UP and e1_floor <= sig_cand_floor) or
          (sig_cand_dir = DIR_DOWN and e1_direction = DIR_DOWN and e1_floor >= sig_cand_floor) then
      v_class1 := "01";
    elsif unsigned(e1_pending_requests) = 0 then
      v_class1 := "10";
    else
      v_class1 := "11";
    end if;

    if e2_floor = sig_cand_floor and
       (e2_state = IDLE or e2_state = DOOR_OPENING or e2_state = DOOR_OPEN or e2_state = DOOR_CLOSING) then
      v_class2 := "00";
    elsif (sig_cand_dir = DIR_UP and e2_direction = DIR_UP and e2_floor <= sig_cand_floor) or
          (sig_cand_dir = DIR_DOWN and e2_direction = DIR_DOWN and e2_floor >= sig_cand_floor) then
      v_class2 := "01";
    elsif unsigned(e2_pending_requests) = 0 then
      v_class2 := "10";
    else
      v_class2 := "11";
    end if;

    -- Cálculo de custo final
    if v_avail0 = '1' then
      v_cost0 := v_class0 & v_dist0;
    else
      v_cost0 := MAX_COST;
    end if;

    if v_avail1 = '1' then
      v_cost1 := v_class1 & v_dist1;
    else
      v_cost1 := MAX_COST;
    end if;

    if v_avail2 = '1' then
      v_cost2 := v_class2 & v_dist2;
    else
      v_cost2 := MAX_COST;
    end if;
    
    -- Desempate deterministico por menor índice (E0 > E1 > E2)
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