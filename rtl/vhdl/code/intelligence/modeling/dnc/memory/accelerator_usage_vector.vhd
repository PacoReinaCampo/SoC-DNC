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

entity accelerator_usage_vector is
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

    U_IN_ENABLE   : in std_logic;       -- for j in 0 to N-1
    W_IN_ENABLE   : in std_logic;       -- for j in 0 to N-1
    PSI_IN_ENABLE : in std_logic;       -- for j in 0 to N-1

    U_OUT_ENABLE   : out std_logic;     -- for j in 0 to N-1
    W_OUT_ENABLE   : out std_logic;     -- for j in 0 to N-1
    PSI_OUT_ENABLE : out std_logic;     -- for j in 0 to N-1

    -- DATA
    SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    U_IN   : in std_logic_vector(DATA_SIZE-1 downto 0);
    W_IN   : in std_logic_vector(DATA_SIZE-1 downto 0);
    PSI_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    U_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_usage_vector_architecture of accelerator_usage_vector is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- u[j] = (u[j]+w[j]-u[j]*w[j])*psi[j]. U_OUT_ENABLE qualifies results.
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
  signal count_u : natural range 0 to MAX_DIM;
  signal count_w : natural range 0 to MAX_DIM;
  signal count_psi : natural range 0 to MAX_DIM;

  signal u_buf : dnc_buffer(0 to MAX_DIM-1);
  signal w_buf : dnc_buffer(0 to MAX_DIM-1);
  signal psi_buf : dnc_buffer(0 to MAX_DIM-1);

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
      W_OUT_ENABLE <= '0';
      PSI_OUT_ENABLE <= '0';
      U_OUT <= ZERO_DATA;
      idx_j <= 0;
      len_n <= 0;
      count_u <= 0;
      count_w <= 0;
      count_psi <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      U_OUT_ENABLE <= '0';
      W_OUT_ENABLE <= '0';
      PSI_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_n <= to_integer(unsigned(SIZE_N_IN));
            idx_j <= 0;
            if (to_integer(unsigned(SIZE_N_IN)) = 0) then
              READY <= '1';
            else
              count_u <= 0;
              count_w <= 0;
              W_OUT_ENABLE <= '1';
              count_psi <= 0;
              PSI_OUT_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_u < len_n and U_IN_ENABLE = '1') then
            u_buf(count_u) <= U_IN;
            count_u <= count_u + 1;
          end if;
          if (count_w < len_n and W_IN_ENABLE = '1') then
            w_buf(count_w) <= W_IN;
            count_w <= count_w + 1;
            if (count_w + 1 < len_n) then
              W_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_psi < len_n and PSI_IN_ENABLE = '1') then
            psi_buf(count_psi) <= PSI_IN;
            count_psi <= count_psi + 1;
            if (count_psi + 1 < len_n) then
              PSI_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_u = len_n and count_w = len_n and count_psi = len_n) then
            state <= OUTPUT_STATE;
          end if;

        when OUTPUT_STATE =>
          U_OUT <= fp_mul(fp_sub(fp_add(u_buf(idx_j), w_buf(idx_j)), fp_mul(u_buf(idx_j), w_buf(idx_j))), psi_buf(idx_j));
          U_OUT_ENABLE <= '1';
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
