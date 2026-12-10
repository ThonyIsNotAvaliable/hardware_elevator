library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity tb_building_controller is
end entity;

architecture sim of tb_building_controller is
  type floor_arr_t   is array (0 to 2) of unsigned(5 downto 0);
  type dir_arr_t     is array (0 to 2) of direction_t;
  type state_arr_t   is array (0 to 2) of elevator_state_t;
  type req_arr_t     is array (0 to 2) of request_vector_t;
  type visit_cnt_t   is array (0 to 2, 0 to 32) of natural range 0 to 4095;
  type service_log_t is array (0 to 2, 1 to 32) of integer range -1 to 32;
  type log_len_t     is array (0 to 2) of natural range 0 to 32;

  constant ZEROS : request_vector_t := (others => '0');

  -- Estimulos principais para o building_controller
  signal clk              : std_logic := '0';
  signal rst              : std_logic := '1';
  signal hall_call_up     : request_vector_t := ZEROS;
  signal hall_call_down   : request_vector_t := ZEROS;
  signal local_req_valid  : std_logic_vector(2 downto 0) := "000";
  signal local_req_floor  : floor_arr_t := (others => (others => '0'));

  -- Saidas observadas do building_controller
  signal cur_floor        : floor_arr_t;
  signal srv_floor        : floor_arr_t;
  signal cur_dir          : dir_arr_t;
  signal cur_state        : state_arr_t;
  signal pending_vecs     : req_arr_t;
  signal service_done     : std_logic_vector(2 downto 0);

  -- Controle de simulacao e estatisticas coletadas pelo monitor
  signal sim_done         : boolean := false;
  signal clear_stats      : boolean := false;
  signal visits           : visit_cnt_t := (others => (others => 0));
  signal service_hist     : service_log_t := (others => (others => -1));
  signal service_cnt      : log_len_t := (others => 0);
  signal monitor_errors   : natural := 0;
begin

  -- Instancia da unidade sob teste (DUT)
  dut : entity work.building_controller
    port map (
      clk                    => clk,
      rst                    => rst,
      hall_call_up           => hall_call_up,
      hall_call_down         => hall_call_down,
      e0_local_request_valid => local_req_valid(0),
      e0_local_request_floor => local_req_floor(0),
      e1_local_request_valid => local_req_valid(1),
      e1_local_request_floor => local_req_floor(1),
      e2_local_request_valid => local_req_valid(2),
      e2_local_request_floor => local_req_floor(2),
      e0_floor               => cur_floor(0),
      e1_floor               => cur_floor(1),
      e2_floor               => cur_floor(2),
      e0_direction           => cur_dir(0),
      e1_direction           => cur_dir(1),
      e2_direction           => cur_dir(2),
      e0_state               => cur_state(0),
      e1_state               => cur_state(1),
      e2_state               => cur_state(2),
      e0_pending             => pending_vecs(0),
      e1_pending             => pending_vecs(1),
      e2_pending             => pending_vecs(2),
      e0_service_done        => service_done(0),
      e1_service_done        => service_done(1),
      e2_service_done        => service_done(2),
      e0_serviced_floor      => srv_floor(0),
      e1_serviced_floor      => srv_floor(1),
      e2_serviced_floor      => srv_floor(2)
    );

  -- Gerador de clock periodico (periodo de 10 ns)
  clock_process : process
  begin
    while not sim_done loop
      clk <= '0';
      wait for 5 ns;
      clk <= '1';
      wait for 5 ns;
    end loop;
    wait;
  end process;

  -- Monitor continuo: registra atendimentos e verifica invariantes globais
  monitor_proc : process
    alias m_move_up0 is << signal .tb_building_controller.dut.elevator0.move_up : std_logic >>;
    alias m_move_up1 is << signal .tb_building_controller.dut.elevator1.move_up : std_logic >>;
    alias m_move_up2 is << signal .tb_building_controller.dut.elevator2.move_up : std_logic >>;

    alias m_move_dn0 is << signal .tb_building_controller.dut.elevator0.move_down : std_logic >>;
    alias m_move_dn1 is << signal .tb_building_controller.dut.elevator1.move_down : std_logic >>;
    alias m_move_dn2 is << signal .tb_building_controller.dut.elevator2.move_down : std_logic >>;

    variable v_visits       : visit_cnt_t := (others => (others => 0));
    variable v_hist         : service_log_t := (others => (others => -1));
    variable v_cnt          : log_len_t := (others => 0);
    variable v_prev_floor   : floor_arr_t := (others => (others => '0'));
    variable v_has_prev     : boolean := false;
    variable v_err          : natural := 0;
    variable v_up_vec       : std_logic_vector(2 downto 0);
    variable v_dn_vec       : std_logic_vector(2 downto 0);
    variable v_f_int        : integer;
    variable v_sf_int       : integer;
    variable v_delta        : integer;

    procedure mon_assert(cond : boolean; msg : string) is
    begin
      if not cond then
        v_err := v_err + 1;
        report "ERRO [MONITOR]: " & msg severity error;
      end if;
    end procedure;
  begin
    wait until falling_edge(clk);

    v_up_vec := m_move_up2 & m_move_up1 & m_move_up0;
    v_dn_vec := m_move_dn2 & m_move_dn1 & m_move_dn0;

    if rst = '1' or clear_stats then
      v_visits := (others => (others => 0));
      v_hist   := (others => (others => -1));
      v_cnt    := (others => 0);
    end if;

    if rst = '1' then
      v_has_prev := false;
    else
      for e in 0 to 2 loop
        v_f_int := to_integer(cur_floor(e));

        -- Faixa valida de andares (0..32)
        mon_assert(v_f_int >= 0 and v_f_int <= 32,
                   "E" & integer'image(e) & " fora da faixa 0..32: " & integer'image(v_f_int));

        -- Limites nas extremidades do predio
        mon_assert(not (v_f_int = 0 and v_dn_vec(e) = '1'),
                   "E" & integer'image(e) & " recebeu move_down no andar 0");
        mon_assert(not (v_f_int = 32 and v_up_vec(e) = '1'),
                   "E" & integer'image(e) & " recebeu move_up no andar 32");

        -- Deslocamento maximo de 1 andar por ciclo
        if v_has_prev then
          v_delta := abs(v_f_int - to_integer(v_prev_floor(e)));
          mon_assert(v_delta <= 1,
                     "E" & integer'image(e) & " saltou mais de 1 andar em um ciclo");
        end if;

        -- Registro de atendimento quando service_done = '1'
        if service_done(e) = '1' then
          v_sf_int := to_integer(srv_floor(e));
          if v_sf_int >= 0 and v_sf_int <= 32 then
            v_visits(e, v_sf_int) := v_visits(e, v_sf_int) + 1;
            if v_cnt(e) < 32 then
              v_cnt(e) := v_cnt(e) + 1;
              v_hist(e, v_cnt(e)) := v_sf_int;
            end if;
          end if;
        end if;
      end loop;

      v_has_prev := true;
    end if;

    v_prev_floor   := cur_floor;
    visits         <= v_visits;
    service_hist   <= v_hist;
    service_cnt    <= v_cnt;
    monitor_errors <= v_err;
  end process;

  -- Processo principal de estimulos e verificacao dos 12 cenarios
  stim_proc : process
    alias s_pend_up     is << signal .tb_building_controller.dut.scheduler.po.reg_pending_up : request_vector_t >>;
    alias s_pend_down   is << signal .tb_building_controller.dut.scheduler.po.reg_pending_down : request_vector_t >>;
    alias s_assign_up   is << signal .tb_building_controller.dut.scheduler.po.reg_assigned_up : request_vector_t >>;
    alias s_assign_down is << signal .tb_building_controller.dut.scheduler.po.reg_assigned_down : request_vector_t >>;

    variable err_count      : natural := 0;
    variable warn_count     : natural := 0;
    variable active_movers  : natural;
    variable saw_parallel   : boolean;

    procedure check_cond(cond : boolean; msg : string) is
    begin
      if not cond then
        err_count := err_count + 1;
        report "ERRO [TESTBENCH]: " & msg severity error;
      end if;
    end procedure;

    procedure wait_cycles(n : positive := 1) is
    begin
      for k in 1 to n loop
        wait until rising_edge(clk);
        wait for 1 ns;
      end loop;
    end procedure;

    procedure apply_reset(scenario_name : string) is
    begin
      report "=== Iniciando " & scenario_name & " ===" severity note;
      rst <= '1';
      local_req_valid <= "000";
      hall_call_up    <= ZEROS;
      hall_call_down  <= ZEROS;
      wait_cycles(3);
      rst <= '0';
      wait_cycles(1);
    end procedure;

    procedure send_local(elev : natural; floor_num : natural) is
    begin
      local_req_floor(elev) <= to_unsigned(floor_num, 6);
      local_req_valid(elev) <= '1';
      wait_cycles(1);
      local_req_valid(elev) <= '0';
    end procedure;

    procedure send_hall_up(floor_num : natural) is
    begin
      hall_call_up(floor_num) <= '1';
      wait_cycles(1);
      hall_call_up(floor_num) <= '0';
    end procedure;

    procedure send_hall_down(floor_num : natural) is
    begin
      hall_call_down(floor_num) <= '1';
      wait_cycles(1);
      hall_call_down(floor_num) <= '0';
    end procedure;

    impure function system_idle_and_clean return boolean is
    begin
      return (cur_state(0) = IDLE and cur_state(1) = IDLE and cur_state(2) = IDLE) and
             (pending_vecs(0) = ZEROS and pending_vecs(1) = ZEROS and pending_vecs(2) = ZEROS) and
             (s_pend_up = ZEROS and s_pend_down = ZEROS) and
             (s_assign_up = ZEROS and s_assign_down = ZEROS);
    end function;

    procedure wait_until_idle(max_cycles : natural := 350) is
    begin
      wait_cycles(4);
      for c in 1 to max_cycles loop
        exit when system_idle_and_clean;
        wait_cycles(1);
      end loop;
      check_cond(system_idle_and_clean,
                 "Timeout: sistema nao retornou a IDLE sem chamadas pendentes/atribuidas");
    end procedure;

    procedure move_to_initial_floors(f0, f1, f2 : natural) is
    begin
      local_req_floor(0) <= to_unsigned(f0, 6);
      local_req_floor(1) <= to_unsigned(f1, 6);
      local_req_floor(2) <= to_unsigned(f2, 6);
      local_req_valid <= "111";
      wait_cycles(1);
      local_req_valid <= "000";
      wait_until_idle;
      check_cond(to_integer(cur_floor(0)) = f0 and
                 to_integer(cur_floor(1)) = f1 and
                 to_integer(cur_floor(2)) = f2,
                 "Falha ao posicionar elevadores nos andares iniciais");
      clear_stats <= true;
      wait_cycles(1);
      clear_stats <= false;
    end procedure;

    impure function total_visits_at(floor_num : natural) return natural is
    begin
      return visits(0, floor_num) + visits(1, floor_num) + visits(2, floor_num);
    end function;
  begin

    -- ------------------------------------------------------------------------
    -- Cenario 1: Inicializacao apos reset
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 1 - Inicializacao");
    for e in 0 to 2 loop
      check_cond(to_integer(cur_floor(e)) = 0,
                 "C1: E" & integer'image(e) & " nao iniciou no andar 0");
      check_cond(cur_state(e) = IDLE,
                 "C1: E" & integer'image(e) & " nao iniciou em IDLE");
      check_cond(cur_dir(e) = DIR_IDLE,
                 "C1: E" & integer'image(e) & " nao iniciou em DIR_IDLE");
      check_cond(pending_vecs(e) = ZEROS,
                 "C1: E" & integer'image(e) & " possui pedidos pendentes apos reset");
    end loop;
    check_cond(s_assign_up = ZEROS and s_assign_down = ZEROS,
               "C1: chamadas globais atribuidas apos reset");

    -- ------------------------------------------------------------------------
    -- Cenario 2: Solicitacao local simples (E0 -> andar 10)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 2 - Solicitacao local simples");
    send_local(0, 10);
    check_cond(pending_vecs(0)(10) = '1', "C2: pedido local para andar 10 nao registrado em E0");
    wait_cycles(1);
    check_cond(cur_state(0) = MOVING_UP, "C2: E0 nao entrou em MOVING_UP");
    for step_f in 1 to 10 loop
      wait_cycles(1);
      check_cond(to_integer(cur_floor(0)) = step_f,
                 "C2: esperado andar " & integer'image(step_f) &
                 ", obtido " & integer'image(to_integer(cur_floor(0))));
    end loop;
    wait_cycles(1);
    check_cond(cur_state(0) = DOOR_OPENING, "C2: E0 nao abriu portas no andar 10");
    wait_cycles(1);
    check_cond(pending_vecs(0)(10) = '0', "C2: pedido do andar 10 nao removido apos chegada");
    wait_until_idle;
    check_cond(to_integer(cur_floor(0)) = 10, "C2: E0 nao permaneceu no andar 10");

    -- ------------------------------------------------------------------------
    -- Cenario 3: Multiplas solicitacoes locais (E0 -> 5, 12, 20)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 3 - Multiplas solicitacoes locais");
    send_local(0, 5);
    send_local(0, 12);
    send_local(0, 20);
    for c in 1 to 120 loop
      wait_cycles(1);
      check_cond(service_cnt(0) = 0 or to_integer(cur_floor(0)) /= 0,
                 "C3: E0 retornou ao andar 0 durante o atendimento");
    end loop;
    wait_until_idle;
    check_cond(service_cnt(0) = 3 and
               service_hist(0, 1) = 5 and
               service_hist(0, 2) = 12 and
               service_hist(0, 3) = 20,
               "C3: ordem de atendimento esperada 5, 12, 20");
    check_cond(to_integer(cur_floor(0)) = 20, "C3: E0 nao finalizou no andar 20");

    -- ------------------------------------------------------------------------
    -- Cenario 4: Solicitacoes em direcoes opostas (E1 subindo pelo 15; pedidos 22 e 8)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 4 - Solicitacoes em direcoes opostas");
    send_local(1, 16);
    for c in 1 to 30 loop
      exit when to_integer(cur_floor(1)) = 15;
      wait_cycles(1);
    end loop;
    check_cond(to_integer(cur_floor(1)) = 15 and cur_state(1) = MOVING_UP,
               "C4: E1 nao alcancou o andar 15 em MOVING_UP");
    send_local(1, 22);
    send_local(1, 8);
    wait_until_idle;
    check_cond(service_cnt(1) = 3 and
               service_hist(1, 1) = 16 and
               service_hist(1, 2) = 22 and
               service_hist(1, 3) = 8,
               "C4: ordem esperada 16, 22, 8 (subida antes de inverter para descida)");

    -- ------------------------------------------------------------------------
    -- Cenario 5: Chamada global no mesmo andar (E0 no 7, chamada de subida no 7)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 5 - Chamada global no mesmo andar");
    move_to_initial_floors(7, 0, 20);
    send_hall_up(7);
    for c in 1 to 12 loop
      wait_cycles(1);
      check_cond(to_integer(cur_floor(0)) = 7, "C5: E0 moveu-se indevidamente do andar 7");
      check_cond(pending_vecs(1) = ZEROS and pending_vecs(2) = ZEROS,
                 "C5: chamada atribuida a outro elevador");
    end loop;
    wait_until_idle;
    check_cond(visits(0, 7) >= 1, "C5: E0 nao atendeu/abriu portas no andar 7");
    check_cond(s_assign_up(7) = '0', "C5: chamada de subida no andar 7 nao foi removida");

    -- ------------------------------------------------------------------------
    -- Cenario 6: Escolha por proximidade (E0=2, E1=15, E2=28; chamada subida 12)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 6 - Escolha por proximidade");
    move_to_initial_floors(2, 15, 28);
    send_hall_up(12);
    wait_cycles(3);
    check_cond(s_assign_up(12) = '1' or pending_vecs(1)(12) = '1',
               "C6: chamada do andar 12 deveria ser atribuida ao E1");
    wait_until_idle;
    check_cond(visits(1, 12) >= 1 and to_integer(cur_floor(1)) = 12,
               "C6: E1 nao atendeu o andar 12");
    check_cond(to_integer(cur_floor(0)) = 2 and to_integer(cur_floor(2)) = 28,
               "C6: E0 ou E2 deslocou-se sem necessidade");

    -- ------------------------------------------------------------------------
    -- Cenario 7: Escolha por direcao (E0 subindo no 4, E1 descendo no 14, E2 parado no 25)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 7 - Escolha por direcao");
    move_to_initial_floors(0, 18, 25);
    local_req_floor(0) <= to_unsigned(20, 6);
    local_req_floor(1) <= to_unsigned(2, 6);
    local_req_valid <= "011";
    wait_cycles(1);
    local_req_valid <= "000";
    for c in 1 to 20 loop
      exit when to_integer(cur_floor(0)) = 4;
      wait_cycles(1);
    end loop;
    check_cond(to_integer(cur_floor(0)) = 4 and cur_state(0) = MOVING_UP,
               "C7: E0 nao estava no andar 4 subindo");
    check_cond(to_integer(cur_floor(1)) = 14 and cur_state(1) = MOVING_DOWN,
               "C7: E1 nao estava no andar 14 descendo");
    check_cond(to_integer(cur_floor(2)) = 25 and cur_state(2) = IDLE,
               "C7: E2 nao estava parado no andar 25");
    send_hall_up(9);
    wait_cycles(3);
    check_cond(s_assign_up(9) = '1' or pending_vecs(0)(9) = '1',
               "C7: chamada de subida no andar 9 deveria priorizar E0");
    wait_until_idle;
    check_cond(service_hist(0, 1) = 9,
               "C7: E0 deveria atender o andar 9 antes do destino local 20");

    -- ------------------------------------------------------------------------
    -- Cenario 8: Chamadas concorrentes (subida 3, descida 11, subida 19, descida 27)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 8 - Chamadas concorrentes");
    send_hall_up(3);
    send_hall_down(11);
    send_hall_up(19);
    send_hall_down(27);
    wait_cycles(1);
    check_cond((s_pend_up(3) or s_assign_up(3)) = '1' and
               (s_pend_down(11) or s_assign_down(11)) = '1' and
               (s_pend_up(19) or s_assign_up(19)) = '1' and
               (s_pend_down(27) or s_assign_down(27)) = '1',
               "C8: nem todas as chamadas concorrentes foram registradas");

    saw_parallel := false;
    for c in 1 to 350 loop
      wait_cycles(1);
      active_movers := 0;
      for e in 0 to 2 loop
        if cur_state(e) = MOVING_UP or cur_state(e) = MOVING_DOWN then
          active_movers := active_movers + 1;
        end if;
      end loop;
      if active_movers > 1 then
        saw_parallel := true;
      end if;
      exit when c > 10 and system_idle_and_clean;
    end loop;

    check_cond(total_visits_at(3) >= 1 and total_visits_at(11) >= 1 and
               total_visits_at(19) >= 1 and total_visits_at(27) >= 1,
               "C8: uma ou mais chamadas concorrentes nao foram atendidas");
    check_cond(s_assign_up = ZEROS and s_assign_down = ZEROS,
               "C8: chamadas atribuidas permaneceram pendentes ao final");
    if not saw_parallel then
      warn_count := warn_count + 1;
      report "AVISO [C8]: operacao paralela de mais de 1 elevador nao observada" severity warning;
    end if;

    -- ------------------------------------------------------------------------
    -- Cenario 9: Empate entre elevadores (E0=8, E1=12 -> chamada no 10 => E0)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 9 - Empate entre elevadores");
    move_to_initial_floors(8, 12, 25);
    send_hall_up(10);
    wait_cycles(3);
    check_cond(s_assign_up(10) = '1' or pending_vecs(0)(10) = '1',
               "C9: em caso de empate de distancia, E0 deve ser selecionado");
    wait_until_idle;
    check_cond(visits(0, 10) >= 1, "C9: E0 nao atendeu a chamada do andar 10");

    -- ------------------------------------------------------------------------
    -- Cenario 10: Limites de andar (33..63, subida no 32, descida no 0)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 10 - Limites de andar");
    for inv_f in 33 to 63 loop
      local_req_floor(0) <= to_unsigned(inv_f, 6);
      local_req_floor(1) <= to_unsigned(inv_f, 6);
      local_req_floor(2) <= to_unsigned(inv_f, 6);
      local_req_valid <= "111";
      wait_cycles(1);
    end loop;
    local_req_valid <= "000";
    send_hall_up(32);
    send_hall_down(0);
    wait_cycles(4);
    check_cond(system_idle_and_clean,
               "C10: entradas invalidas (33..63, up(32) ou down(0)) alteraram o sistema");

    send_local(1, 32);
    send_hall_down(32);
    wait_until_idle;
    check_cond(visits(1, 32) >= 1, "C10: andar valido 32 nao foi atendido");

    send_local(1, 0);
    wait_until_idle;
    check_cond(to_integer(cur_floor(1)) = 0, "C10: E1 nao desceu ate o andar 0");

    -- ------------------------------------------------------------------------
    -- Cenario 11: Sobrecarga / insercao dinamica durante movimento
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 11 - Sobrecarga de solicitacoes");
    send_local(0, 8);
    send_local(0, 16);
    wait_cycles(2);
    send_local(0, 12);
    send_hall_up(14);
    send_hall_down(3);
    send_local(1, 6);
    send_local(2, 9);
    check_cond(pending_vecs(0)(8) = '1' and pending_vecs(0)(12) = '1' and pending_vecs(0)(16) = '1',
               "C11: pedidos locais de E0 foram sobrescritos");
    wait_until_idle;
    check_cond(visits(0, 8) >= 1 and visits(0, 12) >= 1 and visits(0, 16) >= 1,
               "C11: algum pedido local de E0 nao foi atendido");
    check_cond(total_visits_at(14) >= 1 and total_visits_at(3) >= 1,
               "C11: chamadas externas (14 ou 3) nao foram atendidas");
    check_cond(visits(1, 6) >= 1 and visits(2, 9) >= 1,
               "C11: pedidos locais de E1 (6) ou E2 (9) nao foram atendidos");

    -- ------------------------------------------------------------------------
    -- Cenario 12: Ausencia de starvation (chamada distante no 30 + chamadas 2..8)
    -- ------------------------------------------------------------------------
    apply_reset("Cenario 12 - Ausencia de starvation");
    send_hall_down(30);
    for c in 0 to 320 loop
      exit when total_visits_at(30) > 0;
      if (c mod 2) = 0 then
        send_hall_up(2 + (c mod 7));
      else
        send_hall_down(2 + (c mod 7));
      end if;
    end loop;
    check_cond(total_visits_at(30) > 0,
               "C12: chamada no andar 30 sofreu starvation");
    wait_until_idle;

    -- Encerramento controlado da simulacao
    wait_cycles(2);
    report "Total de erros: " & integer'image(err_count + monitor_errors) &
           " | Total de avisos: " & integer'image(warn_count) severity note;
    if (err_count + monitor_errors) = 0 then
      report "RESULTADO FINAL: APROVADO" severity note;
    else
      report "RESULTADO FINAL: REPROVADO" severity error;
    end if;

    sim_done <= true;
    wait;
  end process;

end architecture;