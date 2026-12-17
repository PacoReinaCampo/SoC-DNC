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

entity accelerator_read_weighting is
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

    PI_IN_I_ENABLE : in std_logic;      -- for i in 0 to R-1
    PI_IN_P_ENABLE : in std_logic;      -- for p in 0 to 2

    PI_OUT_I_ENABLE : out std_logic;    -- for i in 0 to R-1
    PI_OUT_P_ENABLE : out std_logic;    -- for p in 0 to 2

    B_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    B_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

    B_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    B_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

    C_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    C_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

    C_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    C_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

    F_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    F_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

    F_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    F_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

    W_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

    -- DATA
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    PI_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    B_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    C_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    F_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    W_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_read_weighting_architecture of accelerator_read_weighting is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- Read modes select backward, content and forward weights, respectively.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    OUTPUT_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_r : natural range 0 to MAX_DIM;
  signal len_n : natural range 0 to MAX_DIM;
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_j : natural range 0 to MAX_DIM;
  signal count_pi : natural range 0 to MAX_DIM*3;
  signal pos_pi_1 : natural range 0 to 3;
  signal count_b : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_b_1 : natural range 0 to MAX_DIM;
  signal count_c : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_c_1 : natural range 0 to MAX_DIM;
  signal count_f : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_f_1 : natural range 0 to MAX_DIM;

  signal pi_buf : dnc_buffer(0 to MAX_DIM*3-1);
  signal b_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal c_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal f_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      PI_OUT_I_ENABLE <= '0';
      PI_OUT_P_ENABLE <= '0';
      B_OUT_I_ENABLE <= '0';
      B_OUT_J_ENABLE <= '0';
      C_OUT_I_ENABLE <= '0';
      C_OUT_J_ENABLE <= '0';
      F_OUT_I_ENABLE <= '0';
      F_OUT_J_ENABLE <= '0';
      W_OUT_I_ENABLE <= '0';
      W_OUT_J_ENABLE <= '0';
      W_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_j <= 0;
      len_r <= 0;
      len_n <= 0;
      count_pi <= 0;
      pos_pi_1 <= 0;
      count_b <= 0;
      pos_b_1 <= 0;
      count_c <= 0;
      pos_c_1 <= 0;
      count_f <= 0;
      pos_f_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      PI_OUT_I_ENABLE <= '0';
      PI_OUT_P_ENABLE <= '0';
      B_OUT_I_ENABLE <= '0';
      B_OUT_J_ENABLE <= '0';
      C_OUT_I_ENABLE <= '0';
      C_OUT_J_ENABLE <= '0';
      F_OUT_I_ENABLE <= '0';
      F_OUT_J_ENABLE <= '0';
      W_OUT_I_ENABLE <= '0';
      W_OUT_J_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_r <= to_integer(unsigned(SIZE_R_IN));
            len_n <= to_integer(unsigned(SIZE_N_IN));
            idx_i <= 0;
            idx_j <= 0;
            if (to_integer(unsigned(SIZE_R_IN)) = 0 or to_integer(unsigned(SIZE_N_IN)) = 0) then
              READY <= '1';
            else
              count_pi <= 0;
              pos_pi_1 <= 0;
              PI_OUT_I_ENABLE <= '1';
              PI_OUT_P_ENABLE <= '1';
              count_b <= 0;
              pos_b_1 <= 0;
              B_OUT_I_ENABLE <= '1';
              B_OUT_J_ENABLE <= '1';
              count_c <= 0;
              pos_c_1 <= 0;
              C_OUT_I_ENABLE <= '1';
              C_OUT_J_ENABLE <= '1';
              count_f <= 0;
              pos_f_1 <= 0;
              F_OUT_I_ENABLE <= '1';
              F_OUT_J_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_pi < len_r*3 and PI_IN_P_ENABLE = '1' and (PI_IN_I_ENABLE = '1' or pos_pi_1 /= 0)) then
            pi_buf(count_pi) <= PI_IN;
            count_pi <= count_pi + 1;
            if (count_pi + 1 < len_r*3) then
              if (pos_pi_1 + 1 = 3) then
                PI_OUT_I_ENABLE <= '1';
              end if;
              PI_OUT_P_ENABLE <= '1';
            end if;
            if (pos_pi_1 + 1 = 3) then
              pos_pi_1 <= 0;
            else
              pos_pi_1 <= pos_pi_1 + 1;
            end if;
          end if;
          if (count_b < len_r*len_n and B_IN_J_ENABLE = '1' and (B_IN_I_ENABLE = '1' or pos_b_1 /= 0)) then
            b_buf(count_b) <= B_IN;
            count_b <= count_b + 1;
            if (count_b + 1 < len_r*len_n) then
              if (pos_b_1 + 1 = len_n) then
                B_OUT_I_ENABLE <= '1';
              end if;
              B_OUT_J_ENABLE <= '1';
            end if;
            if (pos_b_1 + 1 = len_n) then
              pos_b_1 <= 0;
            else
              pos_b_1 <= pos_b_1 + 1;
            end if;
          end if;
          if (count_c < len_r*len_n and C_IN_J_ENABLE = '1' and (C_IN_I_ENABLE = '1' or pos_c_1 /= 0)) then
            c_buf(count_c) <= C_IN;
            count_c <= count_c + 1;
            if (count_c + 1 < len_r*len_n) then
              if (pos_c_1 + 1 = len_n) then
                C_OUT_I_ENABLE <= '1';
              end if;
              C_OUT_J_ENABLE <= '1';
            end if;
            if (pos_c_1 + 1 = len_n) then
              pos_c_1 <= 0;
            else
              pos_c_1 <= pos_c_1 + 1;
            end if;
          end if;
          if (count_f < len_r*len_n and F_IN_J_ENABLE = '1' and (F_IN_I_ENABLE = '1' or pos_f_1 /= 0)) then
            f_buf(count_f) <= F_IN;
            count_f <= count_f + 1;
            if (count_f + 1 < len_r*len_n) then
              if (pos_f_1 + 1 = len_n) then
                F_OUT_I_ENABLE <= '1';
              end if;
              F_OUT_J_ENABLE <= '1';
            end if;
            if (pos_f_1 + 1 = len_n) then
              pos_f_1 <= 0;
            else
              pos_f_1 <= pos_f_1 + 1;
            end if;
          end if;
          if (count_pi = len_r*3 and count_b = len_r*len_n and count_c = len_r*len_n and count_f = len_r*len_n) then
            state <= OUTPUT_STATE;
          end if;

        when OUTPUT_STATE =>
          W_OUT <= fp_add(fp_add(fp_mul(pi_buf((idx_i*3 + 0)), b_buf((idx_i*len_n + idx_j))), fp_mul(pi_buf((idx_i*3 + 1)), c_buf((idx_i*len_n + idx_j)))), fp_mul(pi_buf((idx_i*3 + 2)), f_buf((idx_i*len_n + idx_j))));
          if (idx_j = 0) then
            W_OUT_I_ENABLE <= '1';
          end if;
          W_OUT_J_ENABLE <= '1';
          if (idx_j + 1 = len_n) then
            idx_j <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= '1';
            else
              idx_i <= idx_i + 1;
            end if;
          else
            idx_j <= idx_j + 1;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
