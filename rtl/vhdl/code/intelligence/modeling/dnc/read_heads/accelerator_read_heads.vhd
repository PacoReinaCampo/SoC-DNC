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

entity accelerator_read_heads is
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

    RHO_IN_I_ENABLE : in std_logic;     -- for i in 0 to R-1
    RHO_IN_M_ENABLE : in std_logic;     -- for m in 0 to M-1

    RHO_OUT_I_ENABLE : out std_logic;   -- for i in 0 to R-1
    RHO_OUT_M_ENABLE : out std_logic;   -- for m in 0 to M-1

    K_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    K_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    BETA_OUT_ENABLE : out std_logic;    -- for i in 0 to R-1

    F_OUT_ENABLE : out std_logic;       -- for i in 0 to R-1

    PI_OUT_I_ENABLE : out std_logic;    -- for i in 0 to R-1
    PI_OUT_P_ENABLE : out std_logic;    -- for p in 0 to 2

    -- DATA
    SIZE_M_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    RHO_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    K_OUT    : out std_logic_vector(DATA_SIZE-1 downto 0);
    BETA_OUT : out std_logic_vector(DATA_SIZE-1 downto 0);
    F_OUT    : out std_logic_vector(DATA_SIZE-1 downto 0);
    PI_OUT   : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_read_heads_architecture of accelerator_read_heads is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- Decode R rows of W+5 interface values. Softmax is normalized per row.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    MODES_START_STATE,
    MODES_MAXIMUM_STATE,
    MODES_EXPONENT_STATE,
    MODES_SUM_STATE,
    MODES_NORMALIZE_STATE,
    MODES_NEXT_STATE,
    READ_KEY_STATE,
    GATES_STATE,
    MODES_STATE,
    KEYS_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_m : natural range 0 to MAX_DIM;
  signal len_r : natural range 0 to MAX_DIM;
  signal len_w : natural range 0 to MAX_DIM;
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal idx_p : natural range 0 to MAX_DIM;
  signal count_rho : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_rho_1 : natural range 0 to MAX_DIM;

  signal mode_max : dnc_word;
  signal mode_total : dnc_word;
  signal rho_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal pi_buf : dnc_buffer(0 to MAX_DIM*3-1);
  signal f_buf : dnc_buffer(0 to MAX_DIM-1);
  signal beta_read_buf : dnc_buffer(0 to MAX_DIM-1);
  signal k_read_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      RHO_OUT_I_ENABLE <= '0';
      RHO_OUT_M_ENABLE <= '0';
      K_OUT_I_ENABLE <= '0';
      K_OUT_K_ENABLE <= '0';
      BETA_OUT_ENABLE <= '0';
      F_OUT_ENABLE <= '0';
      PI_OUT_I_ENABLE <= '0';
      PI_OUT_P_ENABLE <= '0';
      K_OUT <= ZERO_DATA;
      BETA_OUT <= ZERO_DATA;
      F_OUT <= ZERO_DATA;
      PI_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_k <= 0;
      idx_p <= 0;
      len_m <= 0;
      len_r <= 0;
      len_w <= 0;
      count_rho <= 0;
      pos_rho_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      RHO_OUT_I_ENABLE <= '0';
      RHO_OUT_M_ENABLE <= '0';
      K_OUT_I_ENABLE <= '0';
      K_OUT_K_ENABLE <= '0';
      BETA_OUT_ENABLE <= '0';
      F_OUT_ENABLE <= '0';
      PI_OUT_I_ENABLE <= '0';
      PI_OUT_P_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_m <= to_integer(unsigned(SIZE_M_IN));
            len_r <= to_integer(unsigned(SIZE_R_IN));
            len_w <= to_integer(unsigned(SIZE_W_IN));
            idx_i <= 0;
            idx_k <= 0;
            idx_p <= 0;
            if (to_integer(unsigned(SIZE_M_IN)) = 0 or to_integer(unsigned(SIZE_R_IN)) = 0 or to_integer(unsigned(SIZE_W_IN)) = 0 or to_integer(unsigned(SIZE_M_IN)) < to_integer(unsigned(SIZE_W_IN)) + 5) then
              READY <= '1';
            else
              count_rho <= 0;
              pos_rho_1 <= 0;
              RHO_OUT_I_ENABLE <= '1';
              RHO_OUT_M_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_rho < len_r*len_m and RHO_IN_M_ENABLE = '1' and (RHO_IN_I_ENABLE = '1' or pos_rho_1 /= 0)) then
            rho_buf(count_rho) <= RHO_IN;
            count_rho <= count_rho + 1;
            if (count_rho + 1 < len_r*len_m) then
              if (pos_rho_1 + 1 = len_m) then
                RHO_OUT_I_ENABLE <= '1';
              end if;
              RHO_OUT_M_ENABLE <= '1';
            end if;
            if (pos_rho_1 + 1 = len_m) then
              pos_rho_1 <= 0;
            else
              pos_rho_1 <= pos_rho_1 + 1;
            end if;
          end if;
          if (count_rho = len_r*len_m) then
            state <= MODES_START_STATE;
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
              state <= GATES_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_k <= idx_k + 1;
          end if;

        when GATES_STATE =>
          BETA_OUT <= beta_read_buf(idx_i);
          F_OUT <= f_buf(idx_i);
          BETA_OUT_ENABLE <= '1';
          F_OUT_ENABLE <= '1';
          if (idx_i + 1 = len_r) then
            idx_i <= 0;
            state <= MODES_STATE;
          else
            idx_i <= idx_i + 1;
          end if;

        when MODES_STATE =>
          PI_OUT <= pi_buf((idx_i*3 + idx_p));
          if (idx_p = 0) then
            PI_OUT_I_ENABLE <= '1';
          end if;
          PI_OUT_P_ENABLE <= '1';
          if (idx_p + 1 = 3) then
            idx_p <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= KEYS_STATE;
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_p <= idx_p + 1;
          end if;

        when KEYS_STATE =>
          K_OUT <= k_read_buf((idx_i*len_w + idx_k));
          if (idx_k = 0) then
            K_OUT_I_ENABLE <= '1';
          end if;
          K_OUT_K_ENABLE <= '1';
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= '1';
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_k <= idx_k + 1;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
