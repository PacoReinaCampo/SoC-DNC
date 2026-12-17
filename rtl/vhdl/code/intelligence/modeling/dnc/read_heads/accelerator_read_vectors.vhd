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

entity accelerator_read_vectors is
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

    M_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1
    M_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

    M_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1
    M_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    W_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
    W_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

    W_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
    W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

    R_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
    R_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    -- DATA
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    M_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    R_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_read_vectors_architecture of accelerator_read_vectors is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- r[i,k] = sum over j of w[i,j]*M[j,k].
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    READ_START_STATE,
    READ_SUM_STATE,
    READ_STORE_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_r : natural range 0 to MAX_DIM;
  signal len_n : natural range 0 to MAX_DIM;
  signal len_w : natural range 0 to MAX_DIM;
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_j : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal count_m : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_m_1 : natural range 0 to MAX_DIM;
  signal count_w : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_w_1 : natural range 0 to MAX_DIM;

  signal acc_read : dnc_word;
  signal m_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal w_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      M_OUT_J_ENABLE <= '0';
      M_OUT_K_ENABLE <= '0';
      W_OUT_I_ENABLE <= '0';
      W_OUT_J_ENABLE <= '0';
      R_OUT_I_ENABLE <= '0';
      R_OUT_K_ENABLE <= '0';
      R_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_j <= 0;
      idx_k <= 0;
      len_r <= 0;
      len_n <= 0;
      len_w <= 0;
      count_m <= 0;
      pos_m_1 <= 0;
      count_w <= 0;
      pos_w_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      M_OUT_J_ENABLE <= '0';
      M_OUT_K_ENABLE <= '0';
      W_OUT_I_ENABLE <= '0';
      W_OUT_J_ENABLE <= '0';
      R_OUT_I_ENABLE <= '0';
      R_OUT_K_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_r <= to_integer(unsigned(SIZE_R_IN));
            len_n <= to_integer(unsigned(SIZE_N_IN));
            len_w <= to_integer(unsigned(SIZE_W_IN));
            idx_i <= 0;
            idx_j <= 0;
            idx_k <= 0;
            if (to_integer(unsigned(SIZE_R_IN)) = 0 or to_integer(unsigned(SIZE_N_IN)) = 0 or to_integer(unsigned(SIZE_W_IN)) = 0) then
              READY <= '1';
            else
              count_m <= 0;
              pos_m_1 <= 0;
              M_OUT_J_ENABLE <= '1';
              M_OUT_K_ENABLE <= '1';
              count_w <= 0;
              pos_w_1 <= 0;
              W_OUT_I_ENABLE <= '1';
              W_OUT_J_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_m < len_n*len_w and M_IN_K_ENABLE = '1' and (M_IN_J_ENABLE = '1' or pos_m_1 /= 0)) then
            m_buf(count_m) <= M_IN;
            count_m <= count_m + 1;
            if (count_m + 1 < len_n*len_w) then
              if (pos_m_1 + 1 = len_w) then
                M_OUT_J_ENABLE <= '1';
              end if;
              M_OUT_K_ENABLE <= '1';
            end if;
            if (pos_m_1 + 1 = len_w) then
              pos_m_1 <= 0;
            else
              pos_m_1 <= pos_m_1 + 1;
            end if;
          end if;
          if (count_w < len_r*len_n and W_IN_J_ENABLE = '1' and (W_IN_I_ENABLE = '1' or pos_w_1 /= 0)) then
            w_buf(count_w) <= W_IN;
            count_w <= count_w + 1;
            if (count_w + 1 < len_r*len_n) then
              if (pos_w_1 + 1 = len_n) then
                W_OUT_I_ENABLE <= '1';
              end if;
              W_OUT_J_ENABLE <= '1';
            end if;
            if (pos_w_1 + 1 = len_n) then
              pos_w_1 <= 0;
            else
              pos_w_1 <= pos_w_1 + 1;
            end if;
          end if;
          if (count_m = len_n*len_w and count_w = len_r*len_n) then
            state <= READ_START_STATE;
          end if;

        when READ_START_STATE =>
          acc_read <= ZERO_DATA;
          state <= READ_SUM_STATE;

        when READ_SUM_STATE =>
          acc_read <= fp_add(acc_read, fp_mul(w_buf((idx_i*len_n + idx_j)), m_buf((idx_j*len_w + idx_k))));
          if (idx_j + 1 = len_n) then
            idx_j <= 0;
            state <= READ_STORE_STATE;
          else
            idx_j <= idx_j + 1;
          end if;

        when READ_STORE_STATE =>
          R_OUT <= acc_read;
          if (idx_k = 0) then
            R_OUT_I_ENABLE <= '1';
          end if;
          R_OUT_K_ENABLE <= '1';
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= '1';
            else
              idx_i <= idx_i + 1;
              state <= READ_START_STATE;
            end if;
          else
            idx_k <= idx_k + 1;
            state <= READ_START_STATE;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
