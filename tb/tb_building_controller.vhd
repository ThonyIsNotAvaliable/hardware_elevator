library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.elevator_pkg.all;
 
entity tb_building_controller is
end entity;

architecture sim of tb_building_controller is
  constant CLK_PERIOD : time := 5 ns;
  constant ZEROS : request_vector_t := (others => '0');

  signal clk : std_logic := '0'; 
  signal rst : std_logic := '1';

  signal hall_call_up   : std_logic_vector(32 downto 0) := (others => '0');
  signal hall_call_down : std_logic_vector(32 downto 0) := (others => '0');

  signal e0_local_request_valid : std_logic := '0';
  signal e0_local_request_floor : unsigned(5 downto 0) := (others => '0');

  signal e1_local_request_valid : std_logic := '0';
  signal e1_local_request_floor : unsigned(5 downto 0) := (others => '0');
  
  signal e2_local_request_valid : std_logic := '0';
  signal e2_local_request_floor : unsigned(5 downto 0) := (others => '0');

  signal e0_current_floor     : unsigned(5 downto 0);
  signal e1_current_floor     : unsigned(5 downto 0);
  signal e2_current_floor     : unsigned(5 downto 0);

  signal e0_current_direction : direction_t;
  signal e1_current_direction : direction_t;
  signal e2_current_direction : direction_t;

  signal e0_current_state     : elevator_state_t;
  signal e1_current_state     : elevator_state_t;
  signal e2_current_state     : elevator_state_t;

  signal e0_pending_requests  : request_vector_t;
  signal e1_pending_requests  : request_vector_t;
  signal e2_pending_requests  : request_vector_t;

  signal e0_service_done      : std_logic;
  signal e1_service_done      : std_logic;
  signal e2_service_done      : std_logic;

  signal e0_serviced_floor    : unsigned(5 downto 0);
  signal e1_serviced_floor    : unsigned(5 downto 0);
  signal e2_serviced_floor    : unsigned(5 downto 0);
begin

  controller : entity work.building_controller
    port map (
      clk => clk,
      rst => rst,
      hall_call_up => hall_call_up,
      hall_call_down => hall_call_down,
      e0_local_request_valid => e0_local_request_valid,
      e0_local_request_floor => e0_local_request_floor,
      e1_local_request_valid => e1_local_request_valid,
      e1_local_request_floor => e1_local_request_floor,
      e2_local_request_valid => e2_local_request_valid,
      e2_local_request_floor => e2_local_request_floor,
      e0_floor => e0_current_floor,
      e1_floor => e1_current_floor,
      e2_floor => e2_current_floor,
      e0_direction => e0_current_direction,
      e1_direction => e1_current_direction,
      e2_direction => e2_current_direction,
      e0_state => e0_current_state,
      e1_state => e1_current_state,
      e2_state => e2_current_state,
      e0_pending => e0_pending_requests,
      e1_pending => e1_pending_requests,
      e2_pending => e2_pending_requests,
      e0_service_done => e0_service_done,
      e1_service_done => e1_service_done,
      e2_service_done => e2_service_done,
      e0_serviced_floor => e0_serviced_floor,
      e1_serviced_floor => e1_serviced_floor,
      e2_serviced_floor => e2_serviced_floor
    );

    clock_process : process
    begin
      while true loop
        clk <= '0';
        wait for CLK_PERIOD;

        clk <= '1';
        wait for CLK_PERIOD;
      end loop;
    end process;

    stim_proc : process
      variable v_cycles     : integer;
      variable v_count      : integer;
      variable v_floor_1    : integer;
      variable v_floor_2    : integer;
      variable v_floor_3    : integer;
      variable v_served_a   : boolean;
      variable v_served_b   : boolean;
      variable v_served_c   : boolean;
    begin
      report "Testando cenário 1" severity note;
      
      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';

      wait for CLK_PERIOD * 2;

      assert e0_current_floor = to_unsigned(0, 6)
        report "Erro no Cenario 1: Elevador 0 não iniciou no andar 0 após reset" severity error;
      assert e1_current_floor = to_unsigned(0, 6)
        report "Erro no Cenario 1: Elevador 1 não iniciou no andar 0 após reset" severity error;
      assert e2_current_floor = to_unsigned(0, 6)
        report "Erro no Cenario 1: Elevador 2 não iniciou no andar 0 após reset" severity error;

      assert e0_current_state = IDLE and  e0_current_direction = DIR_IDLE
        report "Erro no Cenario 1: Elevador 0 não iniciou na direção DIR_IDLE ou no estado DIR_IDLE após reset"
        severity error;
      assert e1_current_state = IDLE and  e1_current_direction = DIR_IDLE
        report "Erro no Cenario 1: Elevador 1 não iniciou na direção DIR_IDLE ou no estado DIR_IDLE após reset"
        severity error;
      assert e2_current_state = IDLE and  e2_current_direction = DIR_IDLE
        report "Erro no Cenario 1: Elevador 2 não iniciou na direção DIR_IDLE ou no estado DIR_IDLE após reset"
        severity error;
      
      assert e0_pending_requests = ZEROS
        report "Erro no Cenario 1: Elevador 0 tem pedidos pendentes após reset" severity error;
      assert e1_pending_requests = ZEROS
        report "Erro no Cenario 1: Elevador 1 tem pedidos pendentes após reset" severity error;
      assert e2_pending_requests = ZEROS
        report "Erro no Cenario 1: Elevador 2 tem pedidos pendentes após reset" severity error;

      -- Aqui esperamos 3 ciclos para ter certeza que os elevadores não se moveram do nada
      for i in 1 to 3 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;

      assert e0_current_state = IDLE
        report "Erro no Cenario 1: Elevador 0 saiu do idle sem haver nenhuma chamada"
        severity error;

      assert e1_current_state = IDLE
        report "Erro no Cenario 1: Elevador 1 saiu do idle sem haver nenhuma chamada"
        severity error;

      assert e2_current_state = IDLE
        report "Erro no Cenario 1: Elevador 2 saiu do idle sem haver nenhuma chamada"
        severity error;
      
      assert e0_service_done = '0'
        report "Erro no Cenario 1: Elevador 0 está com o sinal done ativo indevidamente"
        severity error;
      assert e1_service_done = '0'
        report "Erro no Cenario 1: Elevador 1 está com o sinal done ativo indevidamente"
        severity error;
      assert e2_service_done = '0'
        report "Erro no Cenario 1: Elevador 2 está com o sinal done ativo indevidamente"
        severity error;
            
      report "Simulação do Cenario 1 concluída sem erros." severity note;
      
      report "Testando Cenario 2" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait for CLK_PERIOD * 2;
      
      wait until rising_edge(clk);
      wait for 1 ns;
      
      e0_local_request_floor <= to_unsigned(10, 6);
      e0_local_request_valid <= '1';
      
      wait until rising_edge(clk);
      wait for 1 ns;
      
      e0_local_request_valid <= '0';

      assert e0_pending_requests(10) = '1'
        report "Erro no Cenario 2: Elevador 0 não registrou o pedido para o andar 10"
        severity error;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_current_state = MOVING_UP and e0_current_direction = DIR_UP
        report "Erro no Cenario 2: Elevador 0 não iniciou o movimento ascendente"
        severity error;

      for i in 1 to 10 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        assert e0_current_floor = to_unsigned(i, 6)
          report "Erro no Cenario 2: Elevador 0 não está seguindo a sequência correta de andares"
          severity error;
      end loop;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_current_state = DOOR_OPENING
        report "Erro no Cenario 2: Elevador 0 não abre as portas corretamente"
        severity error;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_current_state = DOOR_OPEN
        report "Erro no Cenario 2? Elevador 0 não avançou para o estado DOOR_OPEN"
        severity error;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_pending_requests(10) = '0'
        report "Erro no Cenario 2: Elevador 0 não retirou a solicitação após a abertura da porta"
        severity error;

      wait until e0_current_state = DOOR_CLOSING;
      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_current_state = IDLE and e0_current_direction = DIR_IDLE
        report "Erro no Cenario 2: Elevador 0 não voltou ao estado IDLE/DIR_IDLE fechar a porta"
        severity error;

      assert e0_pending_requests = ZEROS 
        report "Erro no Cenario 2: Elevador 0 ainda tem solicitações pendentes"
        severity error;

      report "Simulação do Cenario 2 concluída sem erros." severity note;
      
      report "Testando Cenario 3" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;
      
      -- Injeta pedidos locais para os andares 5, 12 e 20 em E0
      e0_local_request_floor <= to_unsigned(5, 6);
      e0_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      wait until rising_edge(clk);
      wait for 1 ns;

      e0_local_request_valid <= '1';
      e0_local_request_floor <= to_unsigned(12, 6);
      wait until rising_edge(clk);
      wait for 1 ns;

      e0_local_request_valid <= '0';
      
      wait until rising_edge(clk);
      wait for 1 ns;

      e0_local_request_valid <= '1';
      e0_local_request_floor <= to_unsigned(20, 6);
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      v_count := 0;
      v_floor_1 := -1;
      v_floor_2 := -1;
      v_floor_3 := -1;
      v_cycles := 0;

      while (e0_current_state /= IDLE or e0_pending_requests /= ZEROS) and v_cycles < 100 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        -- Garante que E0 não retorna ao andar 0 entre os atendimentos
        if v_count > 0 then
          assert e0_current_floor > to_unsigned(0, 6)
            report "Erro Cenario 3: Elevador 0 retornou ao andar 0 entre atendimentos" severity error;
        end if;

        if e0_service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(e0_serviced_floor);
          elsif v_count = 2 then
            v_floor_2 := to_integer(e0_serviced_floor);
          elsif v_count = 3 then
            v_floor_3 := to_integer(e0_serviced_floor);
          end if;
        end if;
      end loop;

      assert v_count = 3 and v_floor_1 = 5 and v_floor_2 = 12 and v_floor_3 = 20
        report "Erro Cenario 3: Ordem de atendimento incorreta (esperado 5 -> 12 -> 20)." severity error;
      assert e0_pending_requests = ZEROS and e0_current_state = IDLE
        report "Erro Cenario 3: Elevador 0 nao finalizou em IDLE sem pendencias" severity error;

      report "Simulação do Cenario 3 concluida sem erros" severity note;

      report "Testando Cenario 4" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Leva E1 até o andar 14 e aguarda estabilizar em IDLE
      e1_local_request_floor <= to_unsigned(14, 6);
      e1_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e1_local_request_valid <= '0';

      v_cycles := 0;
      while not (e1_current_floor = to_unsigned(14, 6) and e1_current_state = IDLE and e1_pending_requests = ZEROS)
            and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;
      assert e1_current_floor = to_unsigned(14, 6) and e1_current_state = IDLE
        report "Erro Cenario 4: Falha ao posicionar o Elevador 1 no andar 14" severity error;

      -- Inicia deslocamento ascendente para o andar 22
      e1_local_request_floor <= to_unsigned(22, 6);
      e1_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e1_local_request_valid <= '0';

      -- Aguarda o elevador 1 passar pelo andar 15 em MOVING_UP
      v_cycles := 0;
      while not (e1_current_floor = to_unsigned(15, 6) and e1_current_state = MOVING_UP) and v_cycles < 20 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;
      assert e1_current_floor = to_unsigned(15, 6) and e1_current_state = MOVING_UP
        report "Erro Cenario 4: E1 nao atingiu andar 15 em MOVING_UP" severity error;

      -- Insere pedido oposto para o andar 8 na subida
      e1_local_request_floor <= to_unsigned(8, 6);
      e1_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e1_local_request_valid <= '0';

      v_count := 0;
      v_floor_1 := -1;
      v_floor_2 := -1;
      v_served_a := false;
      v_cycles := 0;

      while (e1_current_state /= IDLE or e1_pending_requests /= ZEROS) and v_cycles < 100 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e1_current_floor <= to_unsigned(32, 6)
          report "Erro Cenario 4: Andar fora do limite valido (0..32)" severity error;

        if e1_service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(e1_serviced_floor);
          elsif v_count = 2 then
            v_floor_2 := to_integer(e1_serviced_floor);
          end if;
        end if;

        if v_count = 1 and e1_current_state = MOVING_DOWN and e1_current_direction = DIR_DOWN then
          v_served_a := true;
        end if;
      end loop;

      assert v_count = 2 and v_floor_1 = 22 and v_floor_2 = 8
        report "Erro Cenario 4: Esperado atender 22 antes de 8" severity error;
      assert v_served_a
        report "Erro Cenario 4: Elevador 1 nao inverteu direcao para DIR_DOWN apos atender 22" severity error;

      report "Cenario 4 concluido com sucesso" severity note;

      report "Testando Cenario 5" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Posiciona E0 no andar 7 em IDLE
      e0_local_request_floor <= to_unsigned(7, 6);
      e0_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      v_cycles := 0;
      while not (e0_current_floor = to_unsigned(7, 6) and e0_current_state = IDLE and e0_pending_requests = ZEROS)
            and v_cycles < 40 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;
      assert e0_current_floor = to_unsigned(7, 6) and e0_current_state = IDLE
        report "Erro Cenario 5: Elevador 0 nao ficou parado no andar 7" severity error;

      -- Gera chamada externa de subida no andar 7
      hall_call_up(7) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(7) <= '0';

      v_served_a := false;
      v_cycles := 0;
      while v_cycles < 20 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e0_current_floor = to_unsigned(7, 6)
          report "Erro Cenario 5: Elevador 0 se moveu verticalmente em chamada no mesmo andar" severity error;
        assert e0_current_state /= MOVING_UP and e0_current_state /= MOVING_DOWN
          report "Erro Cenario 5: Elevador 0 entrou em estado de movimento." severity error;
        assert e1_current_state = IDLE and e2_current_state = IDLE
          report "Erro Cenario 5: Elevador 1 ou Elevador 2 receberam chamada destinada a Elevador 0" severity error;

        if e0_service_done = '1' and e0_serviced_floor = to_unsigned(7, 6) then
          v_served_a := true;
        end if;
      end loop;

      assert v_served_a and e0_current_state = IDLE and e0_pending_requests = ZEROS
        report "Erro Cenario 5: Chamada externa no andar 7 nao foi atendida/removida corretamente" severity error;

      report "Cenario 5 concluido com sucesso" severity note;

      report "Testando Cenario 6" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Posiciona E0=2, E1=15, E2=28 simultaneamente
      e0_local_request_floor <= to_unsigned(2, 6);
      e0_local_request_valid <= '1';
      e1_local_request_floor <= to_unsigned(15, 6);
      e1_local_request_valid <= '1';
      e2_local_request_floor <= to_unsigned(28, 6);
      e2_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';
      e1_local_request_valid <= '0';
      e2_local_request_valid <= '0';

      v_cycles := 0;
      while not (e0_current_state = IDLE and e1_current_state = IDLE and e2_current_state = IDLE and
                 e0_pending_requests = ZEROS and e1_pending_requests = ZEROS and e2_pending_requests = ZEROS)
            and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;

      assert e0_current_floor = to_unsigned(2, 6) and
             e1_current_floor = to_unsigned(15, 6) and
             e2_current_floor = to_unsigned(28, 6)
        report "Erro Cenario 6: Posicoes iniciais Elevador0=2, Elevador1=15, Elevador2=28 incorretas" severity error;

      -- Chamada externa de subida no andar 12 (mais próximo de E1=15)
      hall_call_up(12) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(12) <= '0';

      v_served_a := false;
      v_cycles   := 0;
      while v_cycles < 30 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e0_current_state = IDLE and e0_current_floor = to_unsigned(2, 6) and e0_pending_requests = ZEROS
          report "Erro Cenario 6: Elevador 0 recebeu chamada ou se moveu indevidamente" severity error;
        assert e2_current_state = IDLE and e2_current_floor = to_unsigned(28, 6) and e2_pending_requests = ZEROS
          report "Erro Cenario 6: Elevador 2 recebeu chamada ou se moveu indevidamente" severity error;

        if e1_service_done = '1' and e1_serviced_floor = to_unsigned(12, 6) then
          v_served_a := true;
        end if;
      end loop;

      assert v_served_a and e1_current_floor = to_unsigned(12, 6) and e1_current_state = IDLE
        report "Erro Cenario 6: Elevador 1 nao atendeu a chamada no andar 12" severity error;

      report "Cenario 6 concluido com sucesso." severity note;

      report "Testando Cenario 7" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Posiciona E0=2, E1=16, E2=25 em IDLE
      e0_local_request_floor <= to_unsigned(2, 6);
      e0_local_request_valid <= '1';
      e1_local_request_floor <= to_unsigned(16, 6);
      e1_local_request_valid <= '1';
      e2_local_request_floor <= to_unsigned(25, 6);
      e2_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';
      e1_local_request_valid <= '0';
      e2_local_request_valid <= '0';

      v_cycles := 0;
      while not (e0_current_state = IDLE and e1_current_state = IDLE and e2_current_state = IDLE and
                 e0_pending_requests = ZEROS and e1_pending_requests = ZEROS and e2_pending_requests = ZEROS)
            and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;

      -- Coloca E0 subindo para 20 e E1 descendo para 1 simultaneamente
      e0_local_request_floor <= to_unsigned(20, 6);
      e0_local_request_valid <= '1';
      e1_local_request_floor <= to_unsigned(1, 6);
      e1_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';
      e1_local_request_valid <= '0';

      -- Aguarda 3 bordas
      for i in 1 to 3 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;

      assert e0_current_floor = to_unsigned(4, 6) and e0_current_state = MOVING_UP
        report "Erro Cenario 7: Elevador 0 nao esta no andar 4 subindo" severity error;
      assert e1_current_floor = to_unsigned(14, 6) and e1_current_state = MOVING_DOWN
        report "Erro Cenario 7: Elevador 1 nao esta no andar 14 descendo" severity error;
      assert e2_current_floor = to_unsigned(25, 6) and e2_current_state = IDLE
        report "Erro Cenario 7: Elevador 2 nao esta no andar 25 parado" severity error;

      -- Chamada externa de subida no andar 9 (deve ir para E0)
      hall_call_up(9) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(9) <= '0';

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_pending_requests(9) = '1'
        report "Erro Cenario 7: Escalonador nao atribuiu andar 9 para Elevador 0" severity error;
      assert e1_pending_requests(9) = '0' and e2_pending_requests(9) = '0'
        report "Erro Cenario 7: Chamada do andar 9 atribuida duplicadamente a Elevador 1 ou Elevador 2" severity error;

      v_served_a := false;
      v_cycles   := 0;
      while v_cycles < 40 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e2_current_state = IDLE
          report "Erro Cenario 7: Elevador 2 saiu de IDLE indevidamente" severity error;

        if e0_service_done = '1' and e0_serviced_floor = to_unsigned(9, 6) then
          v_served_a := true;
        end if;
      end loop;

      assert v_served_a
        report "Erro Cenario 7: Elevador 0 nao atendeu o andar 9 no trajeto de subida" severity error;

      report "Cenario 7 concluido com sucesso" severity note;

      report "Testando Cenario 8" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Dispara três chamadas externas no mesmo ciclo: 6 (subida), 15 (descida), 24 (subida)
      hall_call_up(6) <= '1';
      hall_call_down(15) <= '1';
      hall_call_up(24) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(6) <= '0';
      hall_call_down(15) <= '0';
      hall_call_up(24) <= '0';

      v_served_a := false; -- andar 6
      v_served_b := false; -- andar 15
      v_served_c := false; -- andar 24
      v_count := 0;
      v_cycles := 0;

      while not (v_served_a and v_served_b and v_served_c and
                 e0_current_state = IDLE and e1_current_state = IDLE and e2_current_state = IDLE)
            and v_cycles < 100 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        if e0_service_done = '1' then
          v_count := v_count + 1;
          if e0_serviced_floor = to_unsigned(6, 6) then
            assert not v_served_a report "Erro Cenario 8: Andar 6 atendido duas vezes" severity error;
            v_served_a := true;
          elsif e0_serviced_floor = to_unsigned(15, 6) then
            assert not v_served_b report "Erro Cenario 8: Andar 15 atendido duas vezes" severity error;
            v_served_b := true;
          elsif e0_serviced_floor = to_unsigned(24, 6) then
            assert not v_served_c report "Erro Cenario 8: Andar 24 atendido duas vezes" severity error;
            v_served_c := true;
          end if;
        end if;

        if e1_service_done = '1' then
          v_count := v_count + 1;
          if e1_serviced_floor = to_unsigned(6, 6) then
            assert not v_served_a report "Erro Cenario 8: Andar 6 atendido duas vezes" severity error;
            v_served_a := true;
          elsif e1_serviced_floor = to_unsigned(15, 6) then
            assert not v_served_b report "Erro Cenario 8: Andar 15 atendido duas vezes" severity error;
            v_served_b := true;
          elsif e1_serviced_floor = to_unsigned(24, 6) then
            assert not v_served_c report "Erro Cenario 8: Andar 24 atendido duas vezes" severity error;
            v_served_c := true;
          end if;
        end if;

        if e2_service_done = '1' then
          v_count := v_count + 1;
          if e2_serviced_floor = to_unsigned(6, 6) then
            assert not v_served_a report "Erro Cenario 8: Andar 6 atendido duas vezes" severity error;
            v_served_a := true;
          elsif e2_serviced_floor = to_unsigned(15, 6) then
            assert not v_served_b report "Erro Cenario 8: Andar 15 atendido duas vezes" severity error;
            v_served_b := true;
          elsif e2_serviced_floor = to_unsigned(24, 6) then
            assert not v_served_c report "Erro Cenario 8: Andar 24 atendido duas vezes" severity error;
            v_served_c := true;
          end if;
        end if;
      end loop;

      assert v_served_a and v_served_b and v_served_c and v_count = 3
        report "Erro Cenario 8: Nem todas as chamadas concorrentes foram atendidas exatamente uma vez" severity error;

      report "Cenario 8 concluido com sucesso." severity note;
 
      report "Testando Cenario 9" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Posiciona E0=8, E1=12, E2=25 em IDLE
      e0_local_request_floor <= to_unsigned(8, 6);
      e0_local_request_valid <= '1';
      e1_local_request_floor <= to_unsigned(12, 6);
      e1_local_request_valid <= '1';
      e2_local_request_floor <= to_unsigned(25, 6);
      e2_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';
      e1_local_request_valid <= '0';
      e2_local_request_valid <= '0';

      v_cycles := 0;
      while not (e0_current_state = IDLE and e1_current_state = IDLE and e2_current_state = IDLE and
                 e0_pending_requests = ZEROS and e1_pending_requests = ZEROS and e2_pending_requests = ZEROS)
            and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;

      -- Empate de distância (2 andares) entre E0 (andar 8) e E1 (andar 12) para chamada no 10
      hall_call_up(10) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(10) <= '0';

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e0_pending_requests(10) = '1'
        report "Erro Cenario 9: Desempate falhou; Elevador 0 deveria vencer Elevador 1" severity error;
      assert e1_pending_requests = ZEROS and e2_pending_requests = ZEROS
        report "Erro Cenario 9: Elevador 1 ou Elevador 2 receberam chamada vencida por Elevador 0" severity error;

      -- Aguarda E0 concluir atendimento no andar 10
      v_cycles := 0;
      while not (e0_current_state = IDLE and e0_pending_requests = ZEROS) and v_cycles < 30 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;

      -- Agora E0=10, E1=12, E2=20: testa desempate entre E1 (12) e E2 (20) para chamada no 16 (distância 4)
      e2_local_request_floor <= to_unsigned(20, 6);
      e2_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e2_local_request_valid <= '0';

      v_cycles := 0;
      while not (e2_current_state = IDLE and e2_pending_requests = ZEROS) and v_cycles < 30 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;

      hall_call_up(16) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_up(16) <= '0';

      wait until rising_edge(clk);
      wait for 1 ns;

      assert e1_pending_requests(16) = '1'
        report "Erro Cenario 9: Desempate falhou; Elevador 1 deveria vencer Elevador 2" severity error;
      assert e0_pending_requests = ZEROS and e2_pending_requests = ZEROS
        report "Erro Cenario 9: Elevador 0 ou Elevador 2 receberam chamada vencida por Elevador 1" severity error;

      report "Cenario 9 concluido com sucesso" severity note;

      report "Testando Cenario 10" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Testa códigos locais inválidos (45 e 63) e chamadas externas inexistentes (up(32), down(0))
      e0_local_request_floor <= to_unsigned(45, 6);
      e0_local_request_valid <= '1';
      hall_call_up(32) <= '1';
      hall_call_down(0) <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_floor <= to_unsigned(63, 6);
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';
      hall_call_up(32) <= '0';
      hall_call_down(0) <= '0';

      for i in 1 to 4 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;

      assert e0_current_state = IDLE and e1_current_state = IDLE and e2_current_state = IDLE
        report "Erro Cenario 10: Sistema aceitou andar invalido ou hall_call_up(32)/down(0)" severity error;

      -- Testa extremo superior válido: chamada de descida no andar 32
      hall_call_down(32) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_down(32) <= '0';

      v_served_a := false;
      v_cycles   := 0;
      while not (v_served_a and e0_current_state = IDLE) and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e0_current_floor <= to_unsigned(32, 6)
          report "Erro Cenario 10: Elevador 0 ultrapassou o andar maximo 32" severity error;

        if e0_service_done = '1' and e0_serviced_floor = to_unsigned(32, 6) then
          v_served_a := true;
        end if;
      end loop;
      assert v_served_a and e0_current_floor = to_unsigned(32, 6)
        report "Erro Cenario 10: Elevador 0 nao atendeu corretamente o andar 32" severity error;

      -- Testa extremo inferior válido: retorno ao andar 0 via chamada de subida no andar 0
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_floor <= to_unsigned(0, 6);
      e0_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      v_served_b := false;
      v_cycles   := 0;
      while not (v_served_b and e0_current_state = IDLE) and v_cycles < 60 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert e0_current_floor <= to_unsigned(32, 6)
          report "Erro Cenario 10: Underflow abaixo do andar 0 detectado" severity error;

        if e0_service_done = '1' and e0_serviced_floor = to_unsigned(0, 6) then
          v_served_b := true;
        end if;
      end loop;
      assert v_served_b and e0_current_floor = to_unsigned(0, 6) and e0_current_direction = DIR_IDLE
        report "Erro Cenario 10: Elevador 0 nao retornou e atendeu corretamente o andar 0" severity error;
      
      report "Cenario 10 concluido com sucesso" severity note;

      report "Testando Cenario 11" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Inicia subida de E0 até o andar 18
      e0_local_request_floor <= to_unsigned(18, 6);
      e0_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      -- Aguarda E0 estar em movimento ascendente no andar 5
      v_cycles := 0;
      while not (e0_current_floor = to_unsigned(5, 6) and e0_current_state = MOVING_UP) and v_cycles < 20 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;
      assert e0_current_floor = to_unsigned(5, 6) and e0_current_state = MOVING_UP
        report "Erro Cenario 11: Elevador 0 nao alcancou andar 5 em MOVING_UP" severity error;

      -- Insere dinamicamente andar 12 (no caminho à frente) e andar 3 (atrás)
      e0_local_request_floor <= to_unsigned(12, 6);
      e0_local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_floor <= to_unsigned(3, 6);
      wait until rising_edge(clk);
      wait for 1 ns;
      e0_local_request_valid <= '0';

      v_count := 0;
      v_floor_1 := -1;
      v_floor_2 := -1;
      v_floor_3 := -1;
      v_cycles := 0;

      while (e0_current_state /= IDLE or e0_pending_requests /= ZEROS) and v_cycles < 100 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        if e0_service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(e0_serviced_floor);
          elsif v_count = 2 then
            v_floor_2 := to_integer(e0_serviced_floor);
          elsif v_count = 3 then
            v_floor_3 := to_integer(e0_serviced_floor);
          end if;
        end if;
      end loop;

      assert v_count = 3 and v_floor_1 = 12 and v_floor_2 = 18 and v_floor_3 = 3
        report "Erro Cenario 11: Sequencia dinamica esperada era 12 -> 18 -> 3" severity error;

      report "Cenario 11 concluido com sucesso" severity note;


      report "Testando Cenario 12" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Dispara chamada distante no andar 30 enquanto rajadas de chamadas próximas (2 a 8) ocorrem
      hall_call_down(30) <= '1';
      hall_call_up(2) <= '1';
      hall_call_down(5) <= '1';
      hall_call_up(8) <= '1';
      wait until rising_edge(clk);
      wait until rising_edge(clk);
      wait for 1 ns;
      hall_call_down(30) <= '0';
      hall_call_up(2) <= '0';
      hall_call_down(5) <= '0';
      hall_call_up(8) <= '0';

      v_served_a := false; -- Flag indicando atendimento do andar 30
      v_cycles   := 0;

      while not v_served_a and v_cycles < 250 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        -- Injeta chamadas recorrentes entre os andares 2 e 8 para simular tráfego intenso local
        if v_cycles = 10 or v_cycles = 25 or v_cycles = 40 then
          hall_call_up(3)   <= '1';
          hall_call_down(7) <= '1';
        elsif v_cycles = 12 or v_cycles = 27 or v_cycles = 42 then
          hall_call_up(3)   <= '0';
          hall_call_down(7) <= '0';
        end if;

        if (e0_service_done = '1' and e0_serviced_floor = to_unsigned(30, 6)) or
           (e1_service_done = '1' and e1_serviced_floor = to_unsigned(30, 6)) or
           (e2_service_done = '1' and e2_serviced_floor = to_unsigned(30, 6)) then
          v_served_a := true;
        end if;
      end loop;

      assert v_served_a
        report "Erro Cenario 12 (Starvation): Chamada distante no andar 30 nao foi atendida" severity error;

      report "Cenario 12 concluido com sucesso" severity note;
      
      assert false
        report "Simulacao concluida com sucesso."
        severity note;
      wait;
    end process;

    
end architecture;
