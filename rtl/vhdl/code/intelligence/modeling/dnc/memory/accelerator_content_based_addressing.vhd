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

entity accelerator_content_based_addressing is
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

    K_IN_ENABLE : in std_logic;         -- for j in 0 to J-1

    K_OUT_ENABLE : out std_logic;       -- for j in 0 to J-1

    M_IN_I_ENABLE : in std_logic;       -- for i in 0 to I-1
    M_IN_J_ENABLE : in std_logic;       -- for j in 0 to J-1

    M_OUT_I_ENABLE : out std_logic;     -- for i in 0 to I-1
    M_OUT_J_ENABLE : out std_logic;     -- for j in 0 to J-1

    C_OUT_ENABLE : out std_logic;       -- for i in 0 to I-1

    -- DATA
    SIZE_I_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_J_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    K_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
    BETA_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    M_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);

    C_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_content_based_addressing_architecture of accelerator_content_based_addressing is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- C = softmax(beta*cosine(k, M)).
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    CONTENT_START_STATE,
    CONTENT_COSINE_STATE,
    CONTENT_STORE_STATE,
    CONTENT_FIRST_STATE,
    CONTENT_MAXIMUM_STATE,
    CONTENT_EXPONENT_STATE,
    CONTENT_SUM_STATE,
    CONTENT_DIVIDE_STATE,
    OUTPUT_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_i : natural range 0 to MAX_DIM;
  signal len_j : natural range 0 to MAX_DIM;
  signal idx_j : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal count_k : natural range 0 to MAX_DIM;
  signal count_m : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_m_1 : natural range 0 to MAX_DIM;

  signal beta_buf : dnc_word;
  signal content_dot : dnc_word;
  signal content_square : dnc_word;
  signal content_norm : dnc_word;
  signal content_max : dnc_word;
  signal content_total : dnc_word;
  signal k_buf : dnc_buffer(0 to MAX_DIM-1);
  signal m_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal result_buf : dnc_buffer(0 to MAX_DIM-1);
  signal content_score : dnc_buffer(0 to MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      K_OUT_ENABLE <= '0';
      M_OUT_I_ENABLE <= '0';
      M_OUT_J_ENABLE <= '0';
      C_OUT_ENABLE <= '0';
      C_OUT <= ZERO_DATA;
      idx_j <= 0;
      idx_k <= 0;
      len_i <= 0;
      len_j <= 0;
      count_k <= 0;
      count_m <= 0;
      pos_m_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      K_OUT_ENABLE <= '0';
      M_OUT_I_ENABLE <= '0';
      M_OUT_J_ENABLE <= '0';
      C_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_i <= to_integer(unsigned(SIZE_I_IN));
            len_j <= to_integer(unsigned(SIZE_J_IN));
            idx_j <= 0;
            idx_k <= 0;
            if (to_integer(unsigned(SIZE_I_IN)) = 0 or to_integer(unsigned(SIZE_J_IN)) = 0) then
              READY <= '1';
            else
              count_k <= 0;
              K_OUT_ENABLE <= '1';
              count_m <= 0;
              pos_m_1 <= 0;
              M_OUT_I_ENABLE <= '1';
              M_OUT_J_ENABLE <= '1';
              beta_buf <= BETA_IN;
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_k < len_j and K_IN_ENABLE = '1') then
            k_buf(count_k) <= K_IN;
            count_k <= count_k + 1;
            if (count_k + 1 < len_j) then
              K_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_m < len_i*len_j and M_IN_J_ENABLE = '1' and (M_IN_I_ENABLE = '1' or pos_m_1 /= 0)) then
            m_buf(count_m) <= M_IN;
            count_m <= count_m + 1;
            if (count_m + 1 < len_i*len_j) then
              if (pos_m_1 + 1 = len_j) then
                M_OUT_I_ENABLE <= '1';
              end if;
              M_OUT_J_ENABLE <= '1';
            end if;
            if (pos_m_1 + 1 = len_j) then
              pos_m_1 <= 0;
            else
              pos_m_1 <= pos_m_1 + 1;
            end if;
          end if;
          if (count_k = len_j and count_m = len_i*len_j) then
            state <= CONTENT_START_STATE;
          end if;

        when CONTENT_START_STATE =>
          -- Content score = strength times cosine similarity.
          content_dot <= ZERO_DATA;
          content_square <= ZERO_DATA;
          content_norm <= ZERO_DATA;
          state <= CONTENT_COSINE_STATE;

        when CONTENT_COSINE_STATE =>
          content_dot <= fp_add(content_dot, fp_mul(k_buf(idx_k), m_buf((idx_j*len_j + idx_k))));
          content_square <= fp_add(content_square, fp_mul(k_buf(idx_k), k_buf(idx_k)));
          content_norm <= fp_add(content_norm, fp_mul(m_buf((idx_j*len_j + idx_k)), m_buf((idx_j*len_j + idx_k))));
          if (idx_k + 1 = len_j) then
            idx_k <= 0;
            state <= CONTENT_STORE_STATE;
          else
            idx_k <= idx_k + 1;
          end if;

        when CONTENT_STORE_STATE =>
          content_score(idx_j) <= fp_mul(beta_buf, fp_div(content_dot, fp_sqrt(fp_mul(content_square, content_norm))));
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= CONTENT_FIRST_STATE;
          else
            idx_j <= idx_j + 1;
            state <= CONTENT_START_STATE;
          end if;

        when CONTENT_FIRST_STATE =>
          content_max <= content_score(0);
          content_total <= ZERO_DATA;
          state <= CONTENT_MAXIMUM_STATE;

        when CONTENT_MAXIMUM_STATE =>
          if (fp_less(content_max, content_score(idx_j))) then
            content_max <= content_score(idx_j);
          end if;
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= CONTENT_EXPONENT_STATE;
          else
            idx_j <= idx_j + 1;
          end if;

        when CONTENT_EXPONENT_STATE =>
          content_score(idx_j) <= exp_negative(fp_sub(content_max, content_score(idx_j)));
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= CONTENT_SUM_STATE;
          else
            idx_j <= idx_j + 1;
          end if;

        when CONTENT_SUM_STATE =>
          content_total <= fp_add(content_total, content_score(idx_j));
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= CONTENT_DIVIDE_STATE;
          else
            idx_j <= idx_j + 1;
          end if;

        when CONTENT_DIVIDE_STATE =>
          result_buf(idx_j) <= fp_div(content_score(idx_j), content_total);
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= OUTPUT_STATE;
          else
            idx_j <= idx_j + 1;
          end if;

        when OUTPUT_STATE =>
          C_OUT <= result_buf(idx_j);
          C_OUT_ENABLE <= '1';
          if (idx_j + 1 = len_i) then
            idx_j <= 0;
            state <= STARTER_STATE;
            READY <= '1';
          else
            idx_j <= idx_j + 1;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
