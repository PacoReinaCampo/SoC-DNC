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

entity accelerator_allocation_weighting is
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

    U_IN_ENABLE : in std_logic;         -- for j in 0 to N-1

    U_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

    A_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

    -- DATA
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    A_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_allocation_weighting_architecture of accelerator_allocation_weighting is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- a[phi[j]] = (1-u[phi[j]]) times the product of earlier usages.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    ALLOCATION_START_STATE,
    ALLOCATION_PRODUCT_STATE,
    ALLOCATION_STORE_STATE,
    OUTPUT_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_n : natural range 0 to MAX_DIM;
  signal idx_j : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal count_u : natural range 0 to MAX_DIM;

  signal product_int : dnc_word;
  signal u_buf : dnc_buffer(0 to MAX_DIM-1);
  signal alloc_buf : dnc_buffer(0 to MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      U_OUT_ENABLE <= '0';
      A_OUT_ENABLE <= '0';
      A_OUT <= ZERO_DATA;
      idx_j <= 0;
      idx_k <= 0;
      len_n <= 0;
      count_u <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      U_OUT_ENABLE <= '0';
      A_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_n <= to_integer(unsigned(SIZE_N_IN));
            idx_j <= 0;
            idx_k <= 0;
            if (to_integer(unsigned(SIZE_N_IN)) = 0) then
              READY <= '1';
            else
              count_u <= 0;
              U_OUT_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_u < len_n and U_IN_ENABLE = '1') then
            u_buf(count_u) <= U_IN;
            count_u <= count_u + 1;
            if (count_u + 1 < len_n) then
              U_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_u = len_n) then
            state <= ALLOCATION_START_STATE;
          end if;

        when ALLOCATION_START_STATE =>
          -- Multiply preceding usages directly, with stable tie breaking.
          product_int <= ONE_DATA;
          state <= ALLOCATION_PRODUCT_STATE;

        when ALLOCATION_PRODUCT_STATE =>
          if (fp_less(u_buf(idx_k), u_buf(idx_j)) or (u_buf(idx_k) = u_buf(idx_j) and idx_k < idx_j)) then
            product_int <= fp_mul(product_int, u_buf(idx_k));
          end if;
          if (idx_k + 1 = len_n) then
            idx_k <= 0;
            state <= ALLOCATION_STORE_STATE;
          else
            idx_k <= idx_k + 1;
          end if;

        when ALLOCATION_STORE_STATE =>
          alloc_buf(idx_j) <= fp_mul(fp_sub(ONE_DATA, u_buf(idx_j)), product_int);
          if (idx_j + 1 = len_n) then
            idx_j <= 0;
            state <= OUTPUT_STATE;
          else
            idx_j <= idx_j + 1;
            state <= ALLOCATION_START_STATE;
          end if;

        when OUTPUT_STATE =>
          A_OUT <= alloc_buf(idx_j);
          A_OUT_ENABLE <= '1';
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
