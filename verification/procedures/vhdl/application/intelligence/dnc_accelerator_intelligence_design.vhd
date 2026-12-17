library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.dnc_accelerator_vectors.all;

package dnc_accelerator_intelligence_data is
  -- Three memory slots, two read heads and one output. A = X, B = bias.
  -- OP clears recurrent state before START. Replaying a prefix checks reset.
  -- Expected Y = H + R[0] - R[1]/2, computed independently in binary64.
  -- The hidden preactivation is X + B + Hprev/2 + K*R + V*XI + D*RHO.
  constant tolerance : natural := 16;
  constant vectors : vector_array_t := (
    (('1', x"3FE0000000000000", x"BFE0000000000000"), (x"3FE0000000000000", '0')),
    (('0', x"3FE0000000000000", x"BFE0000000000000"), (x"3FEFBEEEC7FAC2D7", '0')),
    (('0', x"BFE0000000000000", x"3FF0000000000000"), (x"3FEFF7A7FA557C66", '0')),
    (('0', x"BFF0000000000000", x"BFD0000000000000"), (x"3FEFD5BD62237956", '0')),
    (('0', x"3FF8000000000000", x"3FD0000000000000"), (x"3FEFDC7BE74A44B5", '0')),
    (('1', x"3FE0000000000000", x"BFE0000000000000"), (x"3FE0000000000000", '0')),
    (('0', x"3FE0000000000000", x"BFE0000000000000"), (x"3FEFBEEEC7FAC2D7", '0')),
    (('1', x"BFF0000000000000", x"3FF0000000000000"), (x"3FE0000000000000", '0')),
    (('0', x"0000000000000000", x"0000000000000000"), (x"3FEFBEEEC7FAC2D7", '0')),
    (('0', x"3FE0000000000000", x"3FE0000000000000"), (x"3FEFF8322064CDE7", '0'))
  );
end package;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dnc_accelerator_intelligence_design is
  port (
    clk, rst_n, start, op : in std_logic;
    a, b : in std_logic_vector(63 downto 0);
    ready : out std_logic;
    result : out std_logic_vector(63 downto 0);
    flag : out std_logic
  );
end entity;

architecture sim of dnc_accelerator_intelligence_design is

  subtype word_t is std_logic_vector(63 downto 0);
  type samples_t is array (natural range <>) of word_t;
  signal launch, core_reset_n, valid, complete : std_logic;
  signal y, k, p, v_sample, d_sample : word_t;
  signal request, pending, send_word : std_logic_vector(8 downto 0);
  signal beat, vi, di, ki, pi : natural := 0;
  constant v : samples_t := (
    x"3FE0000000000000", x"BFE0000000000000", x"3FF0000000000000",
    x"3FF0000000000000", x"BFF0000000000000", x"3FD0000000000000",
    x"0000000000000000"
  );
  constant d : samples_t := (
    x"3FD0000000000000", x"BFD0000000000000", x"3FE0000000000000",
    x"BFD0000000000000", x"3FF0000000000000", x"BFF0000000000000",
    x"BFE0000000000000", x"3FE0000000000000", x"3FD0000000000000",
    x"3FE0000000000000", x"BFD0000000000000", x"3FF0000000000000",
    x"0000000000000000"
  );
begin
  core_reset_n <= rst_n and not (start and op);
  v_sample <= v(vi);
  d_sample <= d(di);
  k <= x"3FD0000000000000" when ki = 0 else x"BFE0000000000000";
  p <= x"3FF0000000000000" when pi = 0 else x"BFE0000000000000";
  -- Stall V and D on alternating cycles. Retain requests until accepted.
  send_word <= (request or pending) and "111101111" when beat mod 2 = 1 else
               (request or pending) and "111110111";

  flag <= '0';
  result <= y;
  ready <= complete;
  streams : process(clk)
  begin
    if rising_edge(clk) then
      launch <= rst_n and start;
      if rst_n = '0' or start = '1' then
        beat <= 0;
        vi <= 0;
        di <= 0;
        ki <= 0;
        pi <= 0;
        pending <= (others => '0');
      else
        beat <= beat + 1;
        pending <= (pending or request) and not send_word;
        if send_word(1) = '1' then ki <= ki + 1; end if;
        if send_word(3) = '1' then vi <= vi + 1; end if;
        if send_word(4) = '1' then di <= di + 1; end if;
        if send_word(7) = '1' then pi <= pi + 1; end if;
        assert not is_x(request) and (request and pending) = "000000000"
          report "Invalid or repeated DNC input request" severity failure;
        assert valid = complete and (complete = '0' or
          (vi = 6 and di = 12 and ki = 2 and pi = 2 and pending = "000000000"))
          report "Invalid DNC output or stream length" severity failure;
      end if;
    end if;
  end process;

  dut : entity work.accelerator_top
    port map (
      CLK => clk,
      RST => core_reset_n,
      START => launch,
      READY => complete,
      W_IN_X_ENABLE => send_word(0),
      W_IN_L_ENABLE => send_word(0),
      W_OUT_X_ENABLE => open,
      W_OUT_L_ENABLE => request(0),
      K_IN_I_ENABLE => send_word(1),
      K_IN_L_ENABLE => send_word(1),
      K_IN_K_ENABLE => send_word(1),
      K_OUT_I_ENABLE => open,
      K_OUT_L_ENABLE => open,
      K_OUT_K_ENABLE => request(1),
      U_IN_L_ENABLE => send_word(2),
      U_IN_P_ENABLE => send_word(2),
      U_OUT_L_ENABLE => open,
      U_OUT_P_ENABLE => request(2),
      V_IN_L_ENABLE => send_word(3),
      V_IN_S_ENABLE => send_word(3),
      V_OUT_L_ENABLE => open,
      V_OUT_S_ENABLE => request(3),
      D_IN_I_ENABLE => send_word(4),
      D_IN_L_ENABLE => send_word(4),
      D_IN_M_ENABLE => send_word(4),
      D_OUT_I_ENABLE => open,
      D_OUT_L_ENABLE => open,
      D_OUT_M_ENABLE => request(4),
      B_IN_ENABLE => send_word(5),
      B_OUT_ENABLE => request(5),
      X_IN_ENABLE => send_word(6),
      X_OUT_ENABLE => request(6),
      P_IN_I_ENABLE => send_word(7),
      P_IN_Y_ENABLE => send_word(7),
      P_IN_K_ENABLE => send_word(7),
      P_OUT_I_ENABLE => open,
      P_OUT_Y_ENABLE => open,
      P_OUT_K_ENABLE => request(7),
      Q_IN_Y_ENABLE => send_word(8),
      Q_IN_L_ENABLE => send_word(8),
      Q_OUT_Y_ENABLE => open,
      Q_OUT_L_ENABLE => request(8),
      Y_OUT_ENABLE => valid,
      SIZE_X_IN => x"1",
      SIZE_Y_IN => x"1",
      SIZE_N_IN => x"3",
      SIZE_W_IN => x"1",
      SIZE_L_IN => x"1",
      SIZE_R_IN => x"2",
      W_IN => x"3FF0000000000000",
      K_IN => k,
      U_IN => x"3FE0000000000000",
      V_IN => v_sample,
      D_IN => d_sample,
      B_IN => b,
      X_IN => a,
      P_IN => p,
      Q_IN => x"3FF0000000000000",
      Y_OUT => y
    );
end architecture;
