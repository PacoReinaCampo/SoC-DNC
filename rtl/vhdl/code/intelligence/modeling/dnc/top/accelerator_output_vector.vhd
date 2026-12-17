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

entity accelerator_output_vector is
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

    P_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    P_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
    P_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

    P_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    P_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
    P_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

    R_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
    R_IN_K_ENABLE : in std_logic;       -- for j in 0 to W-1

    R_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
    R_OUT_K_ENABLE : out std_logic;     -- for j in 0 to W-1

    Q_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
    Q_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

    Q_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
    Q_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

    H_IN_ENABLE : in std_logic;         -- for l in 0 to L-1

    H_OUT_ENABLE : out std_logic;       -- for l in 0 to L-1

    Y_OUT_ENABLE : out std_logic;       -- for y in 0 to Y-1

    -- DATA
    SIZE_Y_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_L_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
    SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

    P_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    R_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    Q_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
    H_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

    Y_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
    );
end entity;

architecture accelerator_output_vector_architecture of accelerator_output_vector is

  ------------------------------------------------------------------------------
  -- Functionality
  ------------------------------------------------------------------------------

  -- y = P*r + Q*h.
  -- Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  ------------------------------------------------------------------------------
  -- Types
  ------------------------------------------------------------------------------

  constant MAX_DIM : positive := 2**CONTROL_SIZE-1;
  type controller_fsm is (
    STARTER_STATE,
    INPUT_STATE,
    OUTPUT_START_STATE,
    OUTPUT_READ_STATE,
    OUTPUT_HIDDEN_STATE,
    OUTPUT_VALID_STATE
    );

  ------------------------------------------------------------------------------
  -- Signals
  ------------------------------------------------------------------------------

  signal state : controller_fsm;
  signal len_y : natural range 0 to MAX_DIM;
  signal len_l : natural range 0 to MAX_DIM;
  signal len_w : natural range 0 to MAX_DIM;
  signal len_r : natural range 0 to MAX_DIM;
  signal idx_i : natural range 0 to MAX_DIM;
  signal idx_k : natural range 0 to MAX_DIM;
  signal idx_l : natural range 0 to MAX_DIM;
  signal idx_y : natural range 0 to MAX_DIM;
  signal count_p : natural range 0 to MAX_DIM*MAX_DIM*MAX_DIM;
  signal pos_p_1 : natural range 0 to MAX_DIM;
  signal pos_p_2 : natural range 0 to MAX_DIM;
  signal count_r : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_r_1 : natural range 0 to MAX_DIM;
  signal count_q : natural range 0 to MAX_DIM*MAX_DIM;
  signal pos_q_1 : natural range 0 to MAX_DIM;
  signal count_h : natural range 0 to MAX_DIM;

  signal projection : dnc_word;
  signal p_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM*MAX_DIM-1);
  signal r_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal q_buf : dnc_buffer(0 to MAX_DIM*MAX_DIM-1);
  signal h_buf : dnc_buffer(0 to MAX_DIM-1);

begin

  ------------------------------------------------------------------------------
  -- Body
  ------------------------------------------------------------------------------

  ctrl_fsm : process(CLK, RST)
  begin
    if (RST = '0') then
      state <= STARTER_STATE;
      READY <= '0';
      P_OUT_I_ENABLE <= '0';
      P_OUT_Y_ENABLE <= '0';
      P_OUT_K_ENABLE <= '0';
      R_OUT_I_ENABLE <= '0';
      R_OUT_K_ENABLE <= '0';
      Q_OUT_Y_ENABLE <= '0';
      Q_OUT_L_ENABLE <= '0';
      H_OUT_ENABLE <= '0';
      Y_OUT_ENABLE <= '0';
      Y_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_k <= 0;
      idx_l <= 0;
      idx_y <= 0;
      len_y <= 0;
      len_l <= 0;
      len_w <= 0;
      len_r <= 0;
      count_p <= 0;
      pos_p_1 <= 0;
      pos_p_2 <= 0;
      count_r <= 0;
      pos_r_1 <= 0;
      count_q <= 0;
      pos_q_1 <= 0;
      count_h <= 0;
    elsif rising_edge(CLK) then
      READY <= '0';
      P_OUT_I_ENABLE <= '0';
      P_OUT_Y_ENABLE <= '0';
      P_OUT_K_ENABLE <= '0';
      R_OUT_I_ENABLE <= '0';
      R_OUT_K_ENABLE <= '0';
      Q_OUT_Y_ENABLE <= '0';
      Q_OUT_L_ENABLE <= '0';
      H_OUT_ENABLE <= '0';
      Y_OUT_ENABLE <= '0';
      case state is

        when STARTER_STATE =>
          if (START = '1') then
            len_y <= to_integer(unsigned(SIZE_Y_IN));
            len_l <= to_integer(unsigned(SIZE_L_IN));
            len_w <= to_integer(unsigned(SIZE_W_IN));
            len_r <= to_integer(unsigned(SIZE_R_IN));
            idx_i <= 0;
            idx_k <= 0;
            idx_l <= 0;
            idx_y <= 0;
            if (to_integer(unsigned(SIZE_Y_IN)) = 0 or to_integer(unsigned(SIZE_L_IN)) = 0 or to_integer(unsigned(SIZE_W_IN)) = 0 or to_integer(unsigned(SIZE_R_IN)) = 0) then
              READY <= '1';
            else
              count_p <= 0;
              pos_p_1 <= 0;
              pos_p_2 <= 0;
              P_OUT_I_ENABLE <= '1';
              P_OUT_Y_ENABLE <= '1';
              P_OUT_K_ENABLE <= '1';
              count_r <= 0;
              pos_r_1 <= 0;
              R_OUT_I_ENABLE <= '1';
              R_OUT_K_ENABLE <= '1';
              count_q <= 0;
              pos_q_1 <= 0;
              Q_OUT_Y_ENABLE <= '1';
              Q_OUT_L_ENABLE <= '1';
              count_h <= 0;
              H_OUT_ENABLE <= '1';
              state <= INPUT_STATE;
            end if;
          end if;

        when INPUT_STATE =>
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
          if (count_r < len_r*len_w and R_IN_K_ENABLE = '1' and (R_IN_I_ENABLE = '1' or pos_r_1 /= 0)) then
            r_buf(count_r) <= R_IN;
            count_r <= count_r + 1;
            if (count_r + 1 < len_r*len_w) then
              if (pos_r_1 + 1 = len_w) then
                R_OUT_I_ENABLE <= '1';
              end if;
              R_OUT_K_ENABLE <= '1';
            end if;
            if (pos_r_1 + 1 = len_w) then
              pos_r_1 <= 0;
            else
              pos_r_1 <= pos_r_1 + 1;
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
          if (count_h < len_l and H_IN_ENABLE = '1') then
            h_buf(count_h) <= H_IN;
            count_h <= count_h + 1;
            if (count_h + 1 < len_l) then
              H_OUT_ENABLE <= '1';
            end if;
          end if;
          if (count_p = len_r*len_y*len_w and count_r = len_r*len_w and count_q = len_y*len_l and count_h = len_l) then
            state <= OUTPUT_START_STATE;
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
