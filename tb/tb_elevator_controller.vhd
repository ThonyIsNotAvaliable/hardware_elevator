library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.elevator_pkg.all;

entity tb_elevator_controller is
end entity;

architecture sim of tb_elevator_controller is
  constant CLK_PERIOD : time := 5 ns;
  constant ZEROS      : request_vector_t := (others => '0');

  signal clk      : std_logic := '0';
  signal rst      : std_logic := '1';
  signal sim_done : boolean := false;

  -- Entradas da cabine 
  signal local_request_valid    : std_logic := '0';
  signal local_request_floor    : unsigned(5 downto 0) := (others => '0');
  signal assigned_request_valid : std_logic := '0';
  signal assigned_request_floor : unsigned(5 downto 0) := (others => '0');
  signal assigned_direction     : direction_t := DIR_IDLE;

  -- Saídas de telemetria e confirmação da cabine
  signal current_floor     : unsigned(5 downto 0);
  signal current_direction : direction_t;
  signal current_state     : elevator_state_t;
  signal pending_requests  : request_vector_t;
  signal service_done      : std_logic;
  signal serviced_floor    : unsigned(5 downto 0);
begin

  elevator : entity work.elevator_controller
    port map (
      clk                    => clk,
      rst                    => rst,
      local_request_valid    => local_request_valid,
      local_request_floor    => local_request_floor,
      assigned_request_valid => assigned_request_valid,
      assigned_request_floor => assigned_request_floor,
      assigned_direction     => assigned_direction,
      current_floor          => current_floor,
      current_direction      => current_direction,
      current_state          => current_state,
      pending_requests       => pending_requests,
      service_done           => service_done,
      serviced_floor         => serviced_floor
    );

    clock_process : process
    begin
      while not sim_done loop
        clk <= '0';
        wait for CLK_PERIOD;

        clk <= '1';
        wait for CLK_PERIOD;
      end loop;
      wait;
    end process;

    stim_proc : process
      variable v_cycles : integer;
      variable v_count : integer;
      variable v_floor_1 : integer;
      variable v_floor_2 : integer;
      variable v_floor_3 : integer;
      variable v_served_a : boolean;
      variable v_served_b : boolean;
      variable v_dir_inverted : boolean;
      variable err_count      : natural := 0;
      variable warn_count     : natural := 0;

      procedure check_cond(cond : boolean; msg : string) is
      begin
        if not cond then
          err_count := err_count + 1;
          report "ERRO [TESTBENCH]: " & msg severity error;
        end if;
      end procedure;
    begin
      report "=== Iniciando Cenario 1 - Inicializacao ===" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait for CLK_PERIOD * 2;

      assert current_floor = to_unsigned(0, 6)
        report "Erro Cenario 1: Elevador nao iniciou no andar 0 apos reset"
        severity error;
      assert current_state = IDLE and current_direction = DIR_IDLE
        report "Erro Cenario 1: Elevador nao iniciou em IDLE/DIR_IDLE apos reset"
        severity error;
      assert pending_requests = ZEROS
        report "Erro Cenario 1: Elevador possui pedidos pendentes apos reset"
        severity error;
      assert service_done = '0'
        report "Erro Cenario 1: Sinal service_done ativo indevidamente"
        severity error;

      for i in 1 to 3 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;

      assert current_state = IDLE
        report "Erro Cenario 1: Elevador saiu de IDLE sem haver chamadas"
        severity error;

      report "=== Iniciando Cenario 2 - Atendimento Simples e Portas ===" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait for CLK_PERIOD * 2;

      wait until rising_edge(clk);
      wait for 1 ns;

      local_request_floor <= to_unsigned(10, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      assert pending_requests(10) = '1'
        report "Erro Cenario 2: Elevador nao registrou o pedido para o andar 10"
        severity error;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert current_state = MOVING_UP and current_direction = DIR_UP
        report "Erro Cenario 2: Elevador nao iniciou o movimento ascendente"
        severity error;

      for i in 1 to 10 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        assert current_floor = to_unsigned(i, 6)
          report "Erro Cenario 2: Sequencia incorreta de andares na subida"
          severity error;
      end loop;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert current_state = DOOR_OPENING
        report "Erro Cenario 2: Elevador nao entrou em DOOR_OPENING no andar 10"
        severity error;
      assert service_done = '1' and serviced_floor = to_unsigned(10, 6)
        report "Erro Cenario 2: service_done ou serviced_floor incorreto no andar 10"
        severity error;

      wait until rising_edge(clk);
      wait for 1 ns;

      assert current_state = DOOR_OPEN
        report "Erro Cenario 2: Elevador nao avancou para DOOR_OPEN"
        severity error;
      assert pending_requests(10) = '0'
        report "Erro Cenario 2: Solicitacao do andar 10 nao foi removida"
        severity error;

      wait until current_state = DOOR_CLOSING;
      wait until rising_edge(clk);
      wait for 1 ns;

      assert current_state = IDLE and current_direction = DIR_IDLE
        report "Erro Cenario 2: Elevador nao voltou para IDLE/DIR_IDLE apos fechar porta"
        severity error;
      assert pending_requests = ZEROS
        report "Erro Cenario 2: Ainda existem solicitacoes pendentes"
        severity error;

      report "=== Iniciando Cenario 3 - Politica SCAN Local ===" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Injeta pedidos locais para os andares 5 e 15
      local_request_floor <= to_unsigned(5, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      wait until rising_edge(clk);
      wait for 1 ns;

      local_request_floor <= to_unsigned(15, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      v_count        := 0;
      v_floor_1      := -1;
      v_floor_2      := -1;
      v_floor_3      := -1;
      v_dir_inverted := false;

      -- Aguarda passar subindo pelo andar 8 (registrando o atendimento do andar 5)
      v_cycles := 0;
      while not (current_floor = to_unsigned(8, 6) and current_state = MOVING_UP) and v_cycles < 50 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        if service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(serviced_floor);
          end if;
        end if;
      end loop;
      assert current_floor = to_unsigned(8, 6) and current_state = MOVING_UP
        report "Erro Cenario 3: Elevador nao atingiu andar 8 em MOVING_UP"
        severity error;

      -- Insere pedido em direção oposta (andar 2) durante a subida
      local_request_floor <= to_unsigned(2, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      -- Aguarda concluir o atendimento de 15 e inverter para 2
      v_cycles := 0;
      while (current_state /= IDLE or pending_requests /= ZEROS) and v_cycles < 120 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        if service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(serviced_floor);
          elsif v_count = 2 then
            v_floor_2 := to_integer(serviced_floor);
          elsif v_count = 3 then
            v_floor_3 := to_integer(serviced_floor);
          end if;
        end if;

        if v_count = 2 and current_state = MOVING_DOWN and current_direction = DIR_DOWN then
          v_dir_inverted := true;
        end if;
      end loop;

      assert v_count = 3 and v_floor_1 = 5 and v_floor_2 = 15 and v_floor_3 = 2
        report "Erro Cenario 3: Ordem de atendimento incorreta (esperado 5 -> 15 -> 2)"
        severity error;
      assert v_dir_inverted
        report "Erro Cenario 3: Elevador nao inverteu direcao para DIR_DOWN apos atender 15"
        severity error;
      
      report "=== Iniciando Cenario 4 - Chamadas Externas e Filtro de Direcao ===" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Pedido interno para o andar 20
      local_request_floor <= to_unsigned(20, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      -- Aguarda subir até o andar 4
      v_cycles := 0;
      while not (current_floor = to_unsigned(4, 6) and current_state = MOVING_UP) and v_cycles < 30 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;
      end loop;
      assert current_floor = to_unsigned(4, 6) and current_state = MOVING_UP
        report "Erro Cenario 4: Elevador nao alcancou andar 4 em MOVING_UP"
        severity error;

      -- Atribui chamada externa de DESCIDA no andar 10 e de SUBIDA no andar 15
      assigned_request_floor <= to_unsigned(10, 6);
      assigned_direction     <= DIR_DOWN;
      assigned_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;

      assigned_request_floor <= to_unsigned(15, 6);
      assigned_direction     <= DIR_UP;
      assigned_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      assigned_request_valid <= '0';
      assigned_direction     <= DIR_IDLE;

      v_count   := 0;
      v_floor_1 := -1;
      v_floor_2 := -1;
      v_floor_3 := -1;
      v_cycles  := 0;

      while (current_state /= IDLE or pending_requests /= ZEROS) and v_cycles < 120 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        -- Garante que não para no andar 10 durante a subida
        if current_floor = to_unsigned(10, 6) and current_direction = DIR_UP then
          assert current_state = MOVING_UP
            report "Erro Cenario 4: Elevador parou na subida para chamada externa de descida no andar 10"
            severity error;
        end if;

        if service_done = '1' then
          v_count := v_count + 1;
          if v_count = 1 then
            v_floor_1 := to_integer(serviced_floor);
          elsif v_count = 2 then
            v_floor_2 := to_integer(serviced_floor);
          elsif v_count = 3 then
            v_floor_3 := to_integer(serviced_floor);
          end if;
        end if;
      end loop;

      assert v_count = 3 and v_floor_1 = 15 and v_floor_2 = 20 and v_floor_3 = 10
        report "Erro Cenario 4: Sequencia esperada era 15 (subida) -> 20 -> 10 (descida)"
        severity error;

      report "=== Iniciando Cenario 5 - Limites e Entradas Invalidas ===" severity note;

      rst <= '1';
      wait for 2 * CLK_PERIOD;
      wait until rising_edge(clk);
      rst <= '0';
      wait until rising_edge(clk);
      wait for 1 ns;

      -- Injeta códigos inválidos simultaneamente (local 45 e externo 63)
      local_request_floor    <= to_unsigned(45, 6);
      local_request_valid    <= '1';
      assigned_request_floor <= to_unsigned(63, 6);
      assigned_direction     <= DIR_DOWN;
      assigned_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid    <= '0';
      assigned_request_valid <= '0';
      assigned_direction     <= DIR_IDLE;

      for i in 1 to 3 loop
        wait until rising_edge(clk);
      end loop;
      wait for 1 ns;

      assert current_state = IDLE and pending_requests = ZEROS
        report "Erro Cenario 5: Cabine aceitou codigo de andar invalido (maior que 32)"
        severity error;

      -- Testa extremo superior válido (andar 32)
      local_request_floor <= to_unsigned(32, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      v_served_a := false;
      v_cycles   := 0;
      while not (v_served_a and current_state = IDLE) and v_cycles < 80 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert current_floor <= to_unsigned(32, 6)
          report "Erro Cenario 5: Overflow acima do andar maximo 32"
          severity error;

        if service_done = '1' and serviced_floor = to_unsigned(32, 6) then
          v_served_a := true;
        end if;
      end loop;
      assert v_served_a and current_floor = to_unsigned(32, 6)
        report "Erro Cenario 5: Elevador nao atendeu corretamente o andar 32"
        severity error;

      -- Testa extremo inferior válido (retorno ao andar 0)
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_floor <= to_unsigned(0, 6);
      local_request_valid <= '1';
      wait until rising_edge(clk);
      wait for 1 ns;
      local_request_valid <= '0';

      v_served_b := false;
      v_cycles   := 0;
      while not (v_served_b and current_state = IDLE) and v_cycles < 80 loop
        wait until rising_edge(clk);
        wait for 1 ns;
        v_cycles := v_cycles + 1;

        assert current_floor <= to_unsigned(32, 6)
          report "Erro Cenario 5: Underflow abaixo do andar 0 detectado"
          severity error;

        if service_done = '1' and serviced_floor = to_unsigned(0, 6) then
          v_served_b := true;
        end if;
      end loop;
      assert v_served_b and current_floor = to_unsigned(0, 6) and current_direction = DIR_IDLE
        report "Erro Cenario 5: Elevador nao retornou e atendeu corretamente o andar 0"
        severity error;

      sim_done <= true;
      report "Total de erros: " & integer'image(err_count) &
             " | Total de avisos: " & integer'image(warn_count) severity note;
      if err_count = 0 then
        report "RESULTADO FINAL: APROVADO" severity note;
      else
        report "RESULTADO FINAL: REPROVADO" severity error;
      end if;
      wait;
    end process;

end architecture;
