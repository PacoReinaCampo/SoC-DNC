--------------------------------------------------------------------------------
--                                            __ _      _     _               --
--                                           / _(_)    | |   | |              --
--                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |              --
--               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |              --
--              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |              --
--               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|              --
--                  | |                                                       --
--                  |_|                                                       --
--                                                                            --
--                                                                            --
--              Peripheral-DNC for MPSoC                                      --
--              Differentiable Neural Computer for MPSoC                      --
--                                                                            --
--------------------------------------------------------------------------------

-- Copyright (c) 2020-2021 by the author(s)
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy
-- of this software and associated documentation files (the "Software"), to deal
-- in the Software without restriction, including without limitation the rights
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
-- copies of the Software, and to permit persons to whom the Software is
-- furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in
-- all copies or substantial portions of the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
-- THE SOFTWARE.
--
--------------------------------------------------------------------------------
-- Author(s):
--   Paco Reina Campo <pacoreinacampo@queenfield.tech>

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.accelerator_arithmetic_vhdl_pkg.all;
use work.accelerator_core_vhdl_pkg.all;

entity accelerator_top is
  generic (
    DATA_SIZE    : integer := 64;
    CONTROL_SIZE : integer := 4
    );
  port (
    -- GLOBAL
    CLK : in std_logic;
    RST : in std_logic;

    -- CONTROL
    START : in  std_logic;
    READY : out std_logic;

    W_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
    W_IN_X_ENABLE : in std_logic;       -- for x in 0 to X-1

    W_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
    W_OUT_X_ENABLE : out std_logic;     -- for x in 0 to X-1

    K_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
    K_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
    K_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

    K_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
    K_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
    K_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    U_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
    U_IN_P_ENABLE : in std_logic;       -- for p in 0 to L-1

    U_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
    U_OUT_P_ENABLE : out std_logic;     -- for p in 0 to L-1

    V_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
    V_IN_S_ENABLE : in std_logic;       -- for s in 0 to S-1

    V_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
    V_OUT_S_ENABLE : out std_logic;     -- for s in 0 to S-1

    D_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
    D_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
    D_IN_M_ENABLE : in std_logic;       -- for m in 0 to M-1

    D_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
    D_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
    D_OUT_M_ENABLE : out std_logic;     -- for m in 0 to M-1

    B_IN_ENABLE : in std_logic;         -- for l in 0 to L-1

    B_OUT_ENABLE : out std_logic;       -- for l in 0 to L-1

    X_IN_ENABLE : in std_logic;         -- for x in 0 to X-1

    X_OUT_ENABLE : out std_logic;       -- for x in 0 to X-1

    P_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    P_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
    P_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

    P_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    P_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
    P_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    Q_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
    Q_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

    Q_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
    Q_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

    Y_OUT_ENABLE : out std_logic;       -- for y in 0 to Y-1

    -- DATA
    SIZE_X_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_Y_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_L_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    K_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    V_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    D_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    B_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    X_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    P_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    Q_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    Y_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_top_architecture of accelerator_top is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- Recurrent DNC with the standard FNN controller. M = W+5, S = 3*W+3.
  -- W arrives in X,L order. The other streams use the port order, last index fastest.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    PREVIOUS_STATE,
    XI_START_STATE,
    XI_SUM_STATE,
    XI_STORE_STATE,
    RHO_START_STATE,
    RHO_SUM_STATE,
    RHO_STORE_STATE,
    MODES_START_STATE,
    MODES_MAXIMUM_STATE,
    MODES_EXPONENT_STATE,
    MODES_SUM_STATE,
    MODES_NORMALIZE_STATE,
    MODES_NEXT_STATE,
    READ_KEY_STATE,
    WRITE_GATE_STATE,
    WRITE_KEY_STATE,
    ADDRESS_START_STATE,
    ADDRESS_WAIT_STATE,
    HIDDEN_BIAS_STATE,
    HIDDEN_INPUT_STATE,
    HIDDEN_READ_STATE,
    HIDDEN_RHO_STATE,
    HIDDEN_XI_STATE,
    HIDDEN_RECURRENT_STATE,
    HIDDEN_STORE_STATE,
    OUTPUT_START_STATE,
    OUTPUT_READ_STATE,
    OUTPUT_HIDDEN_STATE,
    OUTPUT_VALID_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_x : natural range 0 to MAX_DIM;
  signal len_y : natural range 0 to MAX_DIM;
  signal len_n : natural range 0 to MAX_DIM;
  signal len_w : natural range 0 to MAX_DIM;
  signal len_l : natural range 0 to MAX_DIM;
  signal len_r : natural range 0 to MAX_DIM;
  signal len_m : natural range 0 to (MAX_DIM+5);
  signal len_s : natural range 0 to (3*MAX_DIM+3);
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal idx_l : natural range 0 to MAX_DIM;
  signal idx_m : natural range 0 to 3*MAX_DIM+3;
  signal idx_p : natural range 0 to MAX_DIM;
  signal idx_s : natural range 0 to 3*MAX_DIM+3;
  signal idx_x : natural range 0 to MAX_DIM;
  signal idx_y : natural range 0 to MAX_DIM;
  signal count_w : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_w_1 : natural range 0 to MAX_DIM;
  signal count_k : natural range 0 to MAX_DIM*MAX_DIM*MAX_DIM;
  signal pos_k_1 : natural range 0 to MAX_DIM;
  signal pos_k_2 : natural range 0 to MAX_DIM;
  signal count_u : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_u_1 : natural range 0 to MAX_DIM;
  signal count_v : natural range 0 to MAX_DIM*(3*MAX_DIM+3);
  signal pos_v_1 : natural range 0 to (3*MAX_DIM+3);
  signal count_d : natural range 0 to MAX_DIM*MAX_DIM*(MAX_DIM+5);
  signal pos_d_1 : natural range 0 to MAX_DIM;
  signal pos_d_2 : natural range 0 to (MAX_DIM+5);
  signal count_b : natural range 0 to MAX_DIM;
  signal count_x : natural range 0 to MAX_DIM;
  signal count_p : natural range 0 to MAX_DIM*MAX_DIM*MAX_DIM;
  signal pos_p_1 : natural range 0 to MAX_DIM;
  signal pos_p_2 : natural range 0 to MAX_DIM;
  signal count_q : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_q_1 : natural range 0 to MAX_DIM;

  signal activation : dnc_word;
  signal acc_xi : dnc_word;
  signal acc_rho : dnc_word;
  signal mode_max : dnc_word;
  signal mode_total : dnc_word;
  signal gw_buf : dnc_word;
  signal ga_buf : dnc_word;
  signal beta_write_buf : dnc_word;
  signal projection : dnc_word;
  signal initialized : std_logic;
  signal w_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal k_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM*MAX_DIM-1);
  signal u_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal v_buf : dnc_buffer(0 to MAX_DIM*(3*MAX_DIM+3)-1);
  signal d_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM*(MAX_DIM+5)-1);
  signal b_buf : dnc_buffer(0 to MAX_DIM-1);
  signal x_buf : dnc_buffer(0 to MAX_DIM-1);
  signal p_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM*MAX_DIM-1);
  signal q_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal h_buf : dnc_buffer(0 to MAX_DIM-1);
  signal prev_buf : dnc_buffer(0 to MAX_DIM-1);
  signal xi_buf : dnc_buffer(0 to (3*MAX_DIM+3)-1);
  signal rho_buf : dnc_buffer(0 to MAX_DIM*(MAX_DIM+5)-1);
  signal r_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal pi_buf : dnc_buffer(0 to MAX_DIM*3-1);
  signal f_buf : dnc_buffer(0 to MAX_DIM-1);
  signal beta_read_buf : dnc_buffer(0 to MAX_DIM-1);
  signal k_read_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal v_write_buf : dnc_buffer(0 to MAX_DIM-1);
  signal e_write_buf : dnc_buffer(0 to MAX_DIM-1);
  signal k_write_buf : dnc_buffer(0 to MAX_DIM-1);
  signal size_r, size_n, size_w : std_logic_vector(CONTROL_SIZE-1 downto 0);
  signal address_start : std_logic;
  signal address_ready : std_logic;
  signal read_valid : std_logic;
  signal address_rst : std_logic;
  signal read_data : dnc_word;
  signal read_count : natural range 0 to MAX_DIM*MAX_DIM;
  signal k_read_pos : natural range 0 to MAX_DIM*MAX_DIM;
  signal beta_read_pos : natural range 0 to MAX_DIM;
  signal f_pos : natural range 0 to MAX_DIM;
  signal pi_pos : natural range 0 to MAX_DIM*3;
  signal k_write_pos : natural range 0 to MAX_DIM;
  signal e_write_pos : natural range 0 to MAX_DIM;
  signal v_write_pos : natural range 0 to MAX_DIM;
  signal k_read_sample : dnc_word;
  signal beta_read_sample : dnc_word;
  signal f_sample : dnc_word;
  signal pi_sample : dnc_word;
  signal k_write_sample : dnc_word;
  signal e_write_sample : dnc_word;
  signal v_write_sample : dnc_word;

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  size_r <= std_logic_vector(to_unsigned(len_r, CONTROL_SIZE));
  size_n <= std_logic_vector(to_unsigned(len_n, CONTROL_SIZE));
  size_w <= std_logic_vector(to_unsigned(len_w, CONTROL_SIZE));
  -- Feed independent memory streams. Hold each final sample until the memory step completes.
  k_read_sample <= k_read_buf(k_read_pos);
  beta_read_sample <= beta_read_buf(beta_read_pos);
  f_sample <= f_buf(f_pos);
  pi_sample <= pi_buf(pi_pos);
  k_write_sample <= k_write_buf(k_write_pos);
  e_write_sample <= e_write_buf(e_write_pos);
  v_write_sample <= v_write_buf(v_write_pos);
  address_rst <= RST when initialized = '1' or state = ADDRESS_WAIT_STATE else '0';
  memory : accelerator_addressing
    generic map (DATA_SIZE => DATA_SIZE, CONTROL_SIZE => CONTROL_SIZE)
    port map (
      CLK => CLK,
      RST => address_rst,
      START => address_start,
      READY => address_ready,
      R_OUT_I_ENABLE => open,
      R_OUT_K_ENABLE => read_valid,
      R_OUT => read_data,
      SIZE_R_IN => size_r,
      SIZE_N_IN => size_n,
      SIZE_W_IN => size_w,
      BETA_WRITE_IN => beta_write_buf,
      GA_WRITE_IN => ga_buf,
      GW_WRITE_IN => gw_buf,
      K_READ_IN_I_ENABLE => '1',
      K_READ_OUT_I_ENABLE => open,
      K_READ_IN_K_ENABLE => '1',
      K_READ_OUT_K_ENABLE => open,
      K_READ_IN => k_read_sample,
      BETA_READ_IN_ENABLE => '1',
      BETA_READ_OUT_ENABLE => open,
      BETA_READ_IN => beta_read_sample,
      F_READ_IN_ENABLE => '1',
      F_READ_OUT_ENABLE => open,
      F_READ_IN => f_sample,
      PI_READ_IN_I_ENABLE => '1',
      PI_READ_OUT_I_ENABLE => open,
      PI_READ_IN_P_ENABLE => '1',
      PI_READ_OUT_P_ENABLE => open,
      PI_READ_IN => pi_sample,
      K_WRITE_IN_K_ENABLE => '1',
      K_WRITE_OUT_K_ENABLE => open,
      K_WRITE_IN => k_write_sample,
      E_WRITE_IN_K_ENABLE => '1',
      E_WRITE_OUT_K_ENABLE => open,
      E_WRITE_IN => e_write_sample,
      V_WRITE_IN_K_ENABLE => '1',
      V_WRITE_OUT_K_ENABLE => open,
      V_WRITE_IN => v_write_sample
      );

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      W_OUT_L_ENABLE <= '0';
      W_OUT_X_ENABLE <= '0';
      K_OUT_I_ENABLE <= '0';
      K_OUT_L_ENABLE <= '0';
      K_OUT_K_ENABLE <= '0';
      U_OUT_L_ENABLE <= '0';
      U_OUT_P_ENABLE <= '0';
      V_OUT_L_ENABLE <= '0';
      V_OUT_S_ENABLE <= '0';
      D_OUT_I_ENABLE <= '0';
      D_OUT_L_ENABLE <= '0';
      D_OUT_M_ENABLE <= '0';
      B_OUT_ENABLE <= '0';
      X_OUT_ENABLE <= '0';
      P_OUT_I_ENABLE <= '0';
      P_OUT_Y_ENABLE <= '0';
      P_OUT_K_ENABLE <= '0';
      Q_OUT_Y_ENABLE <= '0';
      Q_OUT_L_ENABLE <= '0';
      Y_OUT_ENABLE <= '0';
      Y_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_k <= 0;
      idx_l <= 0;
      idx_m <= 0;
      idx_p <= 0;
      idx_s <= 0;
      idx_x <= 0;
      idx_y <= 0;
      initialized <= '0';
      address_start <= '0';
      read_count <= 0;
      k_read_pos <= 0;
      beta_read_pos <= 0;
      f_pos <= 0;
      pi_pos <= 0;
      k_write_pos <= 0;
      e_write_pos <= 0;
      v_write_pos <= 0;
      len_x <= 0;
      len_y <= 0;
      len_n <= 0;
      len_w <= 0;
      len_l <= 0;
      len_r <= 0;
      len_m <= 0;
      len_s <= 0;
      count_w <= 0;
      pos_w_1 <= 0;
      count_k <= 0;
      pos_k_1 <= 0;
      pos_k_2 <= 0;
      count_u <= 0;
      pos_u_1 <= 0;
      count_v <= 0;
      pos_v_1 <= 0;
      count_d <= 0;
      pos_d_1 <= 0;
      pos_d_2 <= 0;
      count_b <= 0;
      count_x <= 0;
      count_p <= 0;
      pos_p_1 <= 0;
      pos_p_2 <= 0;
      count_q <= 0;
      pos_q_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      W_OUT_L_ENABLE <= '0';
      W_OUT_X_ENABLE <= '0';
      K_OUT_I_ENABLE <= '0';
      K_OUT_L_ENABLE <= '0';
      K_OUT_K_ENABLE <= '0';
      U_OUT_L_ENABLE <= '0';
      U_OUT_P_ENABLE <= '0';
      V_OUT_L_ENABLE <= '0';
      V_OUT_S_ENABLE <= '0';
      D_OUT_I_ENABLE <= '0';
      D_OUT_L_ENABLE <= '0';
      D_OUT_M_ENABLE <= '0';
      B_OUT_ENABLE <= '0';
      X_OUT_ENABLE <= '0';
      P_OUT_I_ENABLE <= '0';
      P_OUT_Y_ENABLE <= '0';
      P_OUT_K_ENABLE <= '0';
      Q_OUT_Y_ENABLE <= '0';
      Q_OUT_L_ENABLE <= '0';
      Y_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_x <= to_integer(unsigned(SIZE_X_IN));
            len_y <= to_integer(unsigned(SIZE_Y_IN));
            len_n <= to_integer(unsigned(SIZE_N_IN));
            len_w <= to_integer(unsigned(SIZE_W_IN));
            len_l <= to_integer(unsigned(SIZE_L_IN));
            len_r <= to_integer(unsigned(SIZE_R_IN));
            len_s <= 3*to_integer(unsigned(SIZE_W_IN)) + 3;
            len_m <= to_integer(unsigned(SIZE_W_IN)) + 5;
            idx_i <= 0;
            idx_k <= 0;
            idx_l <= 0;
            idx_m <= 0;
            idx_p <= 0;
            idx_s <= 0;
            idx_x <= 0;
            idx_y <= 0;
            if (len_x /= to_integer(unsigned(SIZE_X_IN)) or len_y /= to_integer(unsigned(SIZE_Y_IN)) or len_n /= to_integer(unsigned(SIZE_N_IN)) or len_w /= to_integer(unsigned(SIZE_W_IN)) or len_l /= to_integer(unsigned(SIZE_L_IN)) or len_r /= to_integer(unsigned(SIZE_R_IN))) then
              initialized <= '0';
            end if;
            if (to_integer(unsigned(SIZE_X_IN)) = 0 or to_integer(unsigned(SIZE_Y_IN)) = 0 or to_integer(unsigned(SIZE_N_IN)) = 0 or to_integer(unsigned(SIZE_W_IN)) = 0 or to_integer(unsigned(SIZE_L_IN)) = 0 or to_integer(unsigned(SIZE_R_IN)) = 0) then
              READY <= '1';
            else
              count_w <= 0;
              pos_w_1 <= 0;
              W_OUT_X_ENABLE <= '1';
              W_OUT_L_ENABLE <= '1';
              count_k <= 0;
              pos_k_1 <= 0;
              pos_k_2 <= 0;
              K_OUT_I_ENABLE <= '1';
              K_OUT_L_ENABLE <= '1';
              K_OUT_K_ENABLE <= '1';
              count_u <= 0;
              pos_u_1 <= 0;
              U_OUT_L_ENABLE <= '1';
              U_OUT_P_ENABLE <= '1';
              count_v <= 0;
              pos_v_1 <= 0;
              V_OUT_L_ENABLE <= '1';
              V_OUT_S_ENABLE <= '1';
              count_d <= 0;
              pos_d_1 <= 0;
              pos_d_2 <= 0;
              D_OUT_I_ENABLE <= '1';
              D_OUT_L_ENABLE <= '1';
              D_OUT_M_ENABLE <= '1';
              count_b <= 0;
              B_OUT_ENABLE <= '1';
              count_x <= 0;
              X_OUT_ENABLE <= '1';
              count_p <= 0;
              pos_p_1 <= 0;
              pos_p_2 <= 0;
              P_OUT_I_ENABLE <= '1';
              P_OUT_Y_ENABLE <= '1';
              P_OUT_K_ENABLE <= '1';
              count_q <= 0;
              pos_q_1 <= 0;
              Q_OUT_Y_ENABLE <= '1';
              Q_OUT_L_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_w < len_x*len_l and W_IN_L_ENABLE = '1' and (W_IN_X_ENABLE = '1' or pos_w_1 /= 0)) then
            w_buf(count_w) <= W_IN;
            count_w <= count_w + 1;
            if (count_w + 1 < len_x*len_l) then
              if (pos_w_1 + 1 = len_l) then
                W_OUT_X_ENABLE <= '1';
              end if;
              W_OUT_L_ENABLE <= '1';
            end if;
            if (pos_w_1 + 1 = len_l) then
              pos_w_1 <= 0;
            else
              pos_w_1 <= pos_w_1 + 1;
            end if;
          end if;
          if (count_k < len_r*len_l*len_w and K_IN_K_ENABLE = '1' and (K_IN_I_ENABLE = '1' or pos_k_1 /= 0 or pos_k_2 /= 0) and (K_IN_L_ENABLE = '1' or pos_k_2 /= 0)) then
            k_buf(count_k) <= K_IN;
            count_k <= count_k + 1;
            if (count_k + 1 < len_r*len_l*len_w) then
              if (pos_k_1 + 1 = len_l and pos_k_2 + 1 = len_w) then
                K_OUT_I_ENABLE <= '1';
              end if;
              if (pos_k_2 + 1 = len_w) then
                K_OUT_L_ENABLE <= '1';
              end if;
              K_OUT_K_ENABLE <= '1';
            end if;
            if (pos_k_2 + 1 = len_w) then
              pos_k_2 <= 0;
              if (pos_k_1 + 1 = len_l) then
                pos_k_1 <= 0;
              else
                pos_k_1 <= pos_k_1 + 1;
              end if;
            else
              pos_k_2 <= pos_k_2 + 1;
            end if;
          end if;
          if (count_u < len_l*len_l and U_IN_P_ENABLE = '1' and (U_IN_L_ENABLE = '1' or pos_u_1 /= 0)) then
            u_buf(count_u) <= U_IN;
            count_u <= count_u + 1;
            if (count_u + 1 < len_l*len_l) then
              if (pos_u_1 + 1 = len_l) then
                U_OUT_L_ENABLE <= '1';
              end if;
              U_OUT_P_ENABLE <= '1';
            end if;
            if (pos_u_1 + 1 = len_l) then
              pos_u_1 <= 0;
            else
              pos_u_1 <= pos_u_1 + 1;
            end if;
          end if;
          if (count_v < len_l*len_s and V_IN_S_ENABLE = '1' and (V_IN_L_ENABLE = '1' or pos_v_1 /= 0)) then
            v_buf(count_v) <= V_IN;
            count_v <= count_v + 1;
            if (count_v + 1 < len_l*len_s) then
              if (pos_v_1 + 1 = len_s) then
                V_OUT_L_ENABLE <= '1';
              end if;
              V_OUT_S_ENABLE <= '1';
            end if;
            if (pos_v_1 + 1 = len_s) then
              pos_v_1 <= 0;
            else
              pos_v_1 <= pos_v_1 + 1;
            end if;
          end if;
          if (count_d < len_r*len_l*len_m and D_IN_M_ENABLE = '1' and (D_IN_I_ENABLE = '1' or pos_d_1 /= 0 or pos_d_2 /= 0) and (D_IN_L_ENABLE = '1' or pos_d_2 /= 0)) then
            d_buf(count_d) <= D_IN;
            count_d <= count_d + 1;
            if (count_d + 1 < len_r*len_l*len_m) then
              if (pos_d_1 + 1 = len_l and pos_d_2 + 1 = len_m) then
                D_OUT_I_ENABLE <= '1';
              end if;
              if (pos_d_2 + 1 = len_m) then
                D_OUT_L_ENABLE <= '1';
              end if;
              D_OUT_M_ENABLE <= '1';
            end if;
            if (pos_d_2 + 1 = len_m) then
              pos_d_2 <= 0;
              if (pos_d_1 + 1 = len_l) then
                pos_d_1 <= 0;
              else
                pos_d_1 <= pos_d_1 + 1;
              end if;
            else
              pos_d_2 <= pos_d_2 + 1;
            end if;
          end if;
          if (count_b < len_l and B_IN_ENABLE = '1') then
            b_buf(count_b) <= B_IN;
            count_b <= count_b + 1;
            if (count_b + 1 < len_l) then
              B_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_x < len_x and X_IN_ENABLE = '1') then
            x_buf(count_x) <= X_IN;
            count_x <= count_x + 1;
            if (count_x + 1 < len_x) then
              X_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_p < len_r*len_y*len_w and P_IN_K_ENABLE = '1' and (P_IN_I_ENABLE = '1' or pos_p_1 /= 0 or pos_p_2 /= 0) and (P_IN_Y_ENABLE = '1' or pos_p_2 /= 0)) then
            p_buf(count_p) <= P_IN;
            count_p <= count_p + 1;
            if (count_p + 1 < len_r*len_y*len_w) then
              if (pos_p_1 + 1 = len_y and pos_p_2 + 1 = len_w) then
                P_OUT_I_ENABLE <= '1';
              end if;
              if (pos_p_2 + 1 = len_w) then
                P_OUT_Y_ENABLE <= '1';
              end if;
              P_OUT_K_ENABLE <= '1';
            end if;
            if (pos_p_2 + 1 = len_w) then
              pos_p_2 <= 0;
              if (pos_p_1 + 1 = len_y) then
                pos_p_1 <= 0;
              else
                pos_p_1 <= pos_p_1 + 1;
              end if;
            else
              pos_p_2 <= pos_p_2 + 1;
            end if;
          end if;
          if (count_q < len_y*len_l and Q_IN_L_ENABLE = '1' and (Q_IN_Y_ENABLE = '1' or pos_q_1 /= 0)) then
            q_buf(count_q) <= Q_IN;
            count_q <= count_q + 1;
            if (count_q + 1 < len_y*len_l) then
              if (pos_q_1 + 1 = len_l) then
                Q_OUT_Y_ENABLE <= '1';
              end if;
              Q_OUT_L_ENABLE <= '1';
            end if;
            if (pos_q_1 + 1 = len_l) then
              pos_q_1 <= 0;
            else
              pos_q_1 <= pos_q_1 + 1;
            end if;
          end if;
          if (count_w = len_x*len_l and count_k = len_r*len_l*len_w and count_u = len_l*len_l and count_v = len_l*len_s and count_d = len_r*len_l*len_m and count_b = len_l and count_x = len_x and count_p = len_r*len_y*len_w and count_q = len_y*len_l) then
            state <= PREVIOUS_STATE;
          end if;

        when PREVIOUS_STATE =>
          -- Retain the previous hidden state until all neurons have been updated.
          if (initialized = '0') then
            prev_buf(idx_l) <= ZERO_DATA;
          else
            prev_buf(idx_l) <= h_buf(idx_l);
          end if;
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= XI_START_STATE;
          else
            idx_l <= idx_l + 1;
          end if;

        when XI_START_STATE =>
          acc_xi <= ZERO_DATA;
          state <= XI_SUM_STATE;

        when XI_SUM_STATE =>
          acc_xi <= fp_add(acc_xi, fp_mul(v_buf((idx_l*len_s + idx_s)), prev_buf(idx_l)));
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= XI_STORE_STATE;
          else
            idx_l <= idx_l + 1;
          end if;

        when XI_STORE_STATE =>
          xi_buf(idx_s) <= acc_xi;
          if (idx_s + 1 = len_s) then
            idx_s <= 0;
            state <= RHO_START_STATE;
          else
            idx_s <= idx_s + 1;
            state <= XI_START_STATE;
          end if;

        when RHO_START_STATE =>
          acc_rho <= ZERO_DATA;
          state <= RHO_SUM_STATE;

        when RHO_SUM_STATE =>
          acc_rho <= fp_add(acc_rho, fp_mul(d_buf(((idx_i*len_l + idx_l)*len_m + idx_m)), prev_buf(idx_l)));
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= RHO_STORE_STATE;
          else
            idx_l <= idx_l + 1;
          end if;

        when RHO_STORE_STATE =>
          rho_buf((idx_i*len_m + idx_m)) <= acc_rho;
          if (idx_m + 1 = len_m) then
            idx_m <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= MODES_START_STATE;
            else
              idx_i <= idx_i + 1;
              state <= RHO_START_STATE;
            end if;
          else
            idx_m <= idx_m + 1;
            state <= RHO_START_STATE;
          end if;

        when MODES_START_STATE =>
          -- Rho layout per head: three modes, free gate, strength, then key.
          mode_max <= rho_buf((idx_i*len_m + 0));
          mode_total <= ZERO_DATA;
          f_buf(idx_i) <= logistic(rho_buf((idx_i*len_m + 3)));
          beta_read_buf(idx_i) <= oneplus(rho_buf((idx_i*len_m + 4)));
          state <= MODES_MAXIMUM_STATE;

        when MODES_MAXIMUM_STATE =>
          if (fp_less(mode_max, rho_buf((idx_i*len_m + idx_p)))) then
            mode_max <= rho_buf((idx_i*len_m + idx_p));
          end if;
          if (idx_p + 1 = 3) then
            idx_p <= 0;
            state <= MODES_EXPONENT_STATE;
          else
            idx_p <= idx_p + 1;
          end if;

        when MODES_EXPONENT_STATE =>
          pi_buf((idx_i*3 + idx_p)) <= exp_negative(fp_sub(mode_max, rho_buf((idx_i*len_m + idx_p))));
          if (idx_p + 1 = 3) then
            idx_p <= 0;
            state <= MODES_SUM_STATE;
          else
            idx_p <= idx_p + 1;
          end if;

        when MODES_SUM_STATE =>
          mode_total <= fp_add(mode_total, pi_buf((idx_i*3 + idx_p)));
          if (idx_p + 1 = 3) then
            idx_p <= 0;
            state <= MODES_NORMALIZE_STATE;
          else
            idx_p <= idx_p + 1;
          end if;

        when MODES_NORMALIZE_STATE =>
          pi_buf((idx_i*3 + idx_p)) <= fp_div(pi_buf((idx_i*3 + idx_p)), mode_total);
          if (idx_p + 1 = 3) then
            idx_p <= 0;
            state <= MODES_NEXT_STATE;
          else
            idx_p <= idx_p + 1;
          end if;

        when MODES_NEXT_STATE =>
          if (idx_i + 1 = len_r) then
            idx_i <= 0;
            state <= READ_KEY_STATE;
          else
            idx_i <= idx_i + 1;
            state <= MODES_START_STATE;
          end if;

        when READ_KEY_STATE =>
          k_read_buf((idx_i*len_w + idx_k)) <= rho_buf((idx_i*len_m + idx_k + 5));
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= WRITE_GATE_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_k <= idx_k + 1;
          end if;

        when WRITE_GATE_STATE =>
          -- Xi layout: write gate, allocation gate, value, erase, strength, key.
          gw_buf <= logistic(xi_buf(0));
          ga_buf <= logistic(xi_buf(1));
          beta_write_buf <= oneplus(xi_buf(2 * len_w + 2));
          state <= WRITE_KEY_STATE;

        when WRITE_KEY_STATE =>
          v_write_buf(idx_k) <= xi_buf(idx_k + 2);
          e_write_buf(idx_k) <= logistic(xi_buf(len_w + idx_k + 2));
          k_write_buf(idx_k) <= xi_buf(2 * len_w + idx_k + 3);
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            state <= ADDRESS_START_STATE;
          else
            idx_k <= idx_k + 1;
          end if;

        when ADDRESS_START_STATE =>
          address_start <= '1';
          read_count <= 0;
          k_read_pos <= 0;
          beta_read_pos <= 0;
          f_pos <= 0;
          pi_pos <= 0;
          k_write_pos <= 0;
          e_write_pos <= 0;
          v_write_pos <= 0;
          state <= ADDRESS_WAIT_STATE;

        when ADDRESS_WAIT_STATE =>
          address_start <= '0';
          if (address_start = '0') then
            if (k_read_pos + 1 < len_r*len_w) then
              k_read_pos <= k_read_pos + 1;
            end if;
            if (beta_read_pos + 1 < len_r) then
              beta_read_pos <= beta_read_pos + 1;
            end if;
            if (f_pos + 1 < len_r) then
              f_pos <= f_pos + 1;
            end if;
            if (pi_pos + 1 < len_r*3) then
              pi_pos <= pi_pos + 1;
            end if;
            if (k_write_pos + 1 < len_w) then
              k_write_pos <= k_write_pos + 1;
            end if;
            if (e_write_pos + 1 < len_w) then
              e_write_pos <= e_write_pos + 1;
            end if;
            if (v_write_pos + 1 < len_w) then
              v_write_pos <= v_write_pos + 1;
            end if;
          end if;
          if (read_valid = '1') then
            r_buf(read_count) <= read_data;
            read_count <= read_count + 1;
          end if;
          if (address_ready = '1') then
            initialized <= '1';
            state <= HIDDEN_BIAS_STATE;
          end if;

        when HIDDEN_BIAS_STATE =>
          -- Accumulate one term per cycle before applying the activation.
          activation <= b_buf(idx_l);
          state <= HIDDEN_INPUT_STATE;

        when HIDDEN_INPUT_STATE =>
          activation <= fp_add(activation, fp_mul(w_buf((idx_x*len_l + idx_l)), x_buf(idx_x)));
          if (idx_x + 1 = len_x) then
            idx_x <= 0;
            state <= HIDDEN_READ_STATE;
          else
            idx_x <= idx_x + 1;
          end if;

        when HIDDEN_READ_STATE =>
          activation <= fp_add(activation, fp_mul(k_buf(((idx_i*len_l + idx_l)*len_w + idx_k)), r_buf((idx_i*len_w + idx_k))));
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= HIDDEN_RHO_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_k <= idx_k + 1;
          end if;

        when HIDDEN_RHO_STATE =>
          activation <= fp_add(activation, fp_mul(d_buf(((idx_i*len_l + idx_l)*len_m + idx_m)), rho_buf((idx_i*len_m + idx_m))));
          if (idx_m + 1 = len_m) then
            idx_m <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= HIDDEN_XI_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_m <= idx_m + 1;
          end if;

        when HIDDEN_XI_STATE =>
          activation <= fp_add(activation, fp_mul(v_buf((idx_l*len_s + idx_s)), xi_buf(idx_s)));
          if (idx_s + 1 = len_s) then
            idx_s <= 0;
            state <= HIDDEN_RECURRENT_STATE;
          else
            idx_s <= idx_s + 1;
          end if;

        when HIDDEN_RECURRENT_STATE =>
          activation <= fp_add(activation, fp_mul(u_buf((idx_l*len_l + idx_p)), prev_buf(idx_p)));
          if (idx_p + 1 = len_l) then
            idx_p <= 0;
            state <= HIDDEN_STORE_STATE;
          else
            idx_p <= idx_p + 1;
          end if;

        when HIDDEN_STORE_STATE =>
          h_buf(idx_l) <= logistic(activation);
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= OUTPUT_START_STATE;
          else
            idx_l <= idx_l + 1;
            state <= HIDDEN_BIAS_STATE;
          end if;

        when OUTPUT_START_STATE =>
          -- Project the read vectors and hidden state.
          projection <= ZERO_DATA;
          state <= OUTPUT_READ_STATE;

        when OUTPUT_READ_STATE =>
          projection <= fp_add(projection, fp_mul(p_buf(((idx_i*len_y + idx_y)*len_w + idx_k)), r_buf((idx_i*len_w + idx_k))));
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= OUTPUT_HIDDEN_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_k <= idx_k + 1;
          end if;

        when OUTPUT_HIDDEN_STATE =>
          projection <= fp_add(projection, fp_mul(q_buf((idx_y*len_l + idx_l)), h_buf(idx_l)));
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= OUTPUT_VALID_STATE;
          else
            idx_l <= idx_l + 1;
          end if;

        when OUTPUT_VALID_STATE =>
          Y_OUT <= projection;
          Y_OUT_ENABLE <= '1';
          if (idx_y + 1 = len_y) then
            idx_y <= 0;
            state <= STARTER_STATE;
            READY <= '1';
          else
            idx_y <= idx_y + 1;
            state <= OUTPUT_START_STATE;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
