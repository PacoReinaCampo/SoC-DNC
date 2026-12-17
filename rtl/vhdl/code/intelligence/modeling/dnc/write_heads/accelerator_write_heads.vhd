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

entity accelerator_write_heads is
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

    XI_IN_ENABLE : in std_logic;        -- for s in 0 to S-1

    XI_OUT_ENABLE : out std_logic;      -- for s in 0 to S-1

    K_OUT_ENABLE : out std_logic;       -- for i in 0 to W-1
    E_OUT_ENABLE : out std_logic;       -- for i in 0 to W-1
    V_OUT_ENABLE : out std_logic;       -- for i in 0 to W-1

    -- DATA
    SIZE_S_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    XI_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    K_OUT    : out std_logic_vector(DATA_SIZE-1 downto 0);
    BETA_OUT : out std_logic_vector(DATA_SIZE-1 downto 0);
    E_OUT    : out std_logic_vector(DATA_SIZE-1 downto 0);
    V_OUT    : out std_logic_vector(DATA_SIZE-1 downto 0);
    GA_OUT   : out std_logic_vector(DATA_SIZE-1 downto 0);
    GW_OUT   : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_write_heads_architecture of accelerator_write_heads is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- Decode 3*W+3 interface values. Scalar gates remain stable during vector output.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    WRITE_GATE_STATE,
    WRITE_KEY_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_s : natural range 0 to MAX_DIM;
  signal len_w : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal count_xi : natural range 0 to MAX_DIM;

  signal xi_buf : dnc_buffer(0 to MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      XI_OUT_ENABLE <= '0';
      K_OUT_ENABLE <= '0';
      E_OUT_ENABLE <= '0';
      V_OUT_ENABLE <= '0';
      K_OUT <= ZERO_DATA;
      BETA_OUT <= ZERO_DATA;
      E_OUT <= ZERO_DATA;
      V_OUT <= ZERO_DATA;
      GA_OUT <= ZERO_DATA;
      GW_OUT <= ZERO_DATA;
      idx_k <= 0;
      len_s <= 0;
      len_w <= 0;
      count_xi <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      XI_OUT_ENABLE <= '0';
      K_OUT_ENABLE <= '0';
      E_OUT_ENABLE <= '0';
      V_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_s <= to_integer(unsigned(SIZE_S_IN));
            len_w <= to_integer(unsigned(SIZE_W_IN));
            idx_k <= 0;
            if (to_integer(unsigned(SIZE_S_IN)) = 0 or to_integer(unsigned(SIZE_W_IN)) = 0 or to_integer(unsigned(SIZE_S_IN)) < 3*to_integer(unsigned(SIZE_W_IN)) + 3) then
              READY <= '1';
            else
              count_xi <= 0;
              XI_OUT_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_xi < len_s and XI_IN_ENABLE = '1') then
            xi_buf(count_xi) <= XI_IN;
            count_xi <= count_xi + 1;
            if (count_xi + 1 < len_s) then
              XI_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_xi = len_s) then
            state <= WRITE_GATE_STATE;
          end if;

        when WRITE_GATE_STATE =>
          -- Xi layout: write gate, allocation gate, value, erase, strength, key.
          GW_OUT <= logistic(xi_buf(0));
          GA_OUT <= logistic(xi_buf(1));
          BETA_OUT <= oneplus(xi_buf(2 * len_w + 2));
          state <= WRITE_KEY_STATE;

        when WRITE_KEY_STATE =>
          V_OUT <= xi_buf(idx_k + 2);
          E_OUT <= logistic(xi_buf(len_w + idx_k + 2));
          K_OUT <= xi_buf(2 * len_w + idx_k + 3);
          V_OUT_ENABLE <= '1';
          E_OUT_ENABLE <= '1';
          K_OUT_ENABLE <= '1';
          if (idx_k + 1 = len_w) then
            idx_k <= 0;
            state <= STARTER_STATE;
            READY <= '1';
          else
            idx_k <= idx_k + 1;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
