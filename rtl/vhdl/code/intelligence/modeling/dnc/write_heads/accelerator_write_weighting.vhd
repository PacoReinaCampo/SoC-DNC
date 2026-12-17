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

entity accelerator_write_weighting is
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

    A_IN_ENABLE : in std_logic;         -- for j in 0 to N-1
    C_IN_ENABLE : in std_logic;         -- for j in 0 to N-1

    A_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1
    C_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

    W_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

    -- DATA
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    A_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    C_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    GA_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    GW_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    W_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_write_weighting_architecture of accelerator_write_weighting is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- Interpolate allocation and content with the allocation and write gates.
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
  signal len_n : natural range 0 to MAX_DIM;
  signal idx_j : natural range 0 to MAX_DIM;
  signal count_a : natural range 0 to MAX_DIM;
  signal count_c : natural range 0 to MAX_DIM;

  signal ga_buf : dnc_word;
  signal gw_buf : dnc_word;
  signal a_buf : dnc_buffer(0 to MAX_DIM-1);
  signal c_buf : dnc_buffer(0 to MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      A_OUT_ENABLE <= '0';
      C_OUT_ENABLE <= '0';
      W_OUT_ENABLE <= '0';
      W_OUT <= ZERO_DATA;
      idx_j <= 0;
      len_n <= 0;
      count_a <= 0;
      count_c <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      A_OUT_ENABLE <= '0';
      C_OUT_ENABLE <= '0';
      W_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_n <= to_integer(unsigned(SIZE_N_IN));
            idx_j <= 0;
            if (to_integer(unsigned(SIZE_N_IN)) = 0) then
              READY <= '1';
            else
              count_a <= 0;
              A_OUT_ENABLE <= '1';
              count_c <= 0;
              C_OUT_ENABLE <= '1';
              ga_buf <= GA_IN;
              gw_buf <= GW_IN;
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_a < len_n and A_IN_ENABLE = '1') then
            a_buf(count_a) <= A_IN;
            count_a <= count_a + 1;
            if (count_a + 1 < len_n) then
              A_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_c < len_n and C_IN_ENABLE = '1') then
            c_buf(count_c) <= C_IN;
            count_c <= count_c + 1;
            if (count_c + 1 < len_n) then
              C_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_a = len_n and count_c = len_n) then
            state <= OUTPUT_STATE;
          end if;

        when OUTPUT_STATE =>
          W_OUT <= fp_mul(gw_buf, fp_add(fp_mul(ga_buf, a_buf(idx_j)), fp_mul(fp_sub(ONE_DATA, ga_buf), c_buf(idx_j))));
          W_OUT_ENABLE <= '1';
          if (idx_j + 1 = len_n) then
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
