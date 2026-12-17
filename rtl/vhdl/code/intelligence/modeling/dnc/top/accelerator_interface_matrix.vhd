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

-- Copyright (c) 2020-2021 by the author(m)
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
-- Author(m):
--   Paco Reina Campo <pacoreinacampo@queenfield.tech>

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.accelerator_arithmetic_vhdl_pkg.all;
use work.accelerator_core_vhdl_pkg.all;

entity accelerator_interface_matrix is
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

    -- Weight
    U_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    U_IN_M_ENABLE : in std_logic;       -- for m in 0 to M-1
    U_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

    U_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    U_OUT_M_ENABLE : out std_logic;     -- for m in 0 to M-1
    U_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

    -- Hidden State
    H_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    H_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

    H_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    H_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

    -- Interface
    RHO_OUT_I_ENABLE : out std_logic;   -- for i in 0 to R-1
    RHO_OUT_M_ENABLE : out std_logic;   -- for m in 0 to M-1

    -- DATA
    SIZE_M_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_L_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    H_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    RHO_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_interface_matrix_architecture of accelerator_interface_matrix is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- rho[i,m] = sum over l of U[i,m,l]*h[i,l].
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    INTERFACE_START_STATE,
    INTERFACE_SUM_STATE,
    INTERFACE_STORE_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_m : natural range 0 to MAX_DIM;
  signal len_r : natural range 0 to MAX_DIM;
  signal len_l : natural range 0 to MAX_DIM;
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_l : natural range 0 to MAX_DIM;
  signal idx_m : natural range 0 to MAX_DIM;
  signal count_u : natural range 0 to MAX_DIM*MAX_DIM*MAX_DIM;
  signal pos_u_1 : natural range 0 to MAX_DIM;
  signal pos_u_2 : natural range 0 to MAX_DIM;
  signal count_h : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_h_1 : natural range 0 to MAX_DIM;

  signal acc_interface : dnc_word;
  signal u_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM*MAX_DIM-1);
  signal h_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      U_OUT_I_ENABLE <= '0';
      U_OUT_M_ENABLE <= '0';
      U_OUT_L_ENABLE <= '0';
      H_OUT_I_ENABLE <= '0';
      H_OUT_L_ENABLE <= '0';
      RHO_OUT_I_ENABLE <= '0';
      RHO_OUT_M_ENABLE <= '0';
      RHO_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_l <= 0;
      idx_m <= 0;
      len_m <= 0;
      len_r <= 0;
      len_l <= 0;
      count_u <= 0;
      pos_u_1 <= 0;
      pos_u_2 <= 0;
      count_h <= 0;
      pos_h_1 <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      U_OUT_I_ENABLE <= '0';
      U_OUT_M_ENABLE <= '0';
      U_OUT_L_ENABLE <= '0';
      H_OUT_I_ENABLE <= '0';
      H_OUT_L_ENABLE <= '0';
      RHO_OUT_I_ENABLE <= '0';
      RHO_OUT_M_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_m <= to_integer(unsigned(SIZE_M_IN));
            len_r <= to_integer(unsigned(SIZE_R_IN));
            len_l <= to_integer(unsigned(SIZE_L_IN));
            idx_i <= 0;
            idx_l <= 0;
            idx_m <= 0;
            if (to_integer(unsigned(SIZE_M_IN)) = 0 or to_integer(unsigned(SIZE_R_IN)) = 0 or to_integer(unsigned(SIZE_L_IN)) = 0) then
              READY <= '1';
            else
              count_u <= 0;
              pos_u_1 <= 0;
              pos_u_2 <= 0;
              U_OUT_I_ENABLE <= '1';
              U_OUT_M_ENABLE <= '1';
              U_OUT_L_ENABLE <= '1';
              count_h <= 0;
              pos_h_1 <= 0;
              H_OUT_I_ENABLE <= '1';
              H_OUT_L_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
          if (count_u < len_r*len_m*len_l and U_IN_L_ENABLE = '1' and (U_IN_I_ENABLE = '1' or pos_u_1 /= 0 or pos_u_2 /= 0) and (U_IN_M_ENABLE = '1' or pos_u_2 /= 0)) then
            u_buf(count_u) <= U_IN;
            count_u <= count_u + 1;
            if (count_u + 1 < len_r*len_m*len_l) then
              if (pos_u_1 + 1 = len_m and pos_u_2 + 1 = len_l) then
                U_OUT_I_ENABLE <= '1';
              end if;
              if (pos_u_2 + 1 = len_l) then
                U_OUT_M_ENABLE <= '1';
              end if;
              U_OUT_L_ENABLE <= '1';
            end if;
            if (pos_u_2 + 1 = len_l) then
              pos_u_2 <= 0;
              if (pos_u_1 + 1 = len_m) then
                pos_u_1 <= 0;
              else
                pos_u_1 <= pos_u_1 + 1;
              end if;
            else
              pos_u_2 <= pos_u_2 + 1;
            end if;
          end if;
          if (count_h < len_r*len_l and H_IN_L_ENABLE = '1' and (H_IN_I_ENABLE = '1' or pos_h_1 /= 0)) then
            h_buf(count_h) <= H_IN;
            count_h <= count_h + 1;
            if (count_h + 1 < len_r*len_l) then
              if (pos_h_1 + 1 = len_l) then
                H_OUT_I_ENABLE <= '1';
              end if;
              H_OUT_L_ENABLE <= '1';
            end if;
            if (pos_h_1 + 1 = len_l) then
              pos_h_1 <= 0;
            else
              pos_h_1 <= pos_h_1 + 1;
            end if;
          end if;
          if (count_u = len_r*len_m*len_l and count_h = len_r*len_l) then
            state <= INTERFACE_START_STATE;
          end if;

        when INTERFACE_START_STATE =>
          acc_interface <= ZERO_DATA;
          state <= INTERFACE_SUM_STATE;

        when INTERFACE_SUM_STATE =>
          acc_interface <= fp_add(acc_interface, fp_mul(u_buf(((idx_i*len_m + idx_m)*len_l + idx_l)), h_buf((idx_i*len_l + idx_l))));
          if (idx_l + 1 = len_l) then
            idx_l <= 0;
            state <= INTERFACE_STORE_STATE;
          else
            idx_l <= idx_l + 1;
          end if;

        when INTERFACE_STORE_STATE =>
          RHO_OUT <= acc_interface;
          if (idx_m = 0) then
            RHO_OUT_I_ENABLE <= '1';
          end if;
          RHO_OUT_M_ENABLE <= '1';
          if (idx_m + 1 = len_m) then
            idx_m <= 0;
            if (idx_i + 1 = len_r) then
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= '1';
            else
              idx_i <= idx_i + 1;
              state <= INTERFACE_START_STATE;
            end if;
          else
            idx_m <= idx_m + 1;
            state <= INTERFACE_START_STATE;
          end if;

        when others => state <= STARTER_STATE;
      end case;
    end if;
  end process;

end architecture;
