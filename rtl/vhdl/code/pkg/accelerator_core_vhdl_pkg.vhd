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
--              Peripheral-NTM for MPSoC                                      --
--              Neural Turing Machine for MPSoC                               --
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

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.accelerator_arithmetic_vhdl_pkg.all;
use work.accelerator_math_vhdl_pkg.all;

package accelerator_core_vhdl_pkg is

  ------------------------------------------------------------------------------
  -- Components
  ------------------------------------------------------------------------------

  ------------------------------------------------------------------------------
  -- READ HEADS
  ------------------------------------------------------------------------------

  component accelerator_read_content_weighting is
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

      K_IN_ENABLE : in std_logic;         -- for k in 0 to W-1

      K_OUT_ENABLE : out std_logic;       -- for k in 0 to W-1

      M_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1
      M_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

      M_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1
      M_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      C_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      K_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      M_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      BETA_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      C_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_read_heads is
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
  end component;

  component accelerator_read_vectors is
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
  end component;

  component accelerator_read_weighting is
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
  end component;

  -- WRITE HEADS
  ------------------------------------------------------------------------------

  component accelerator_write_content_weighting is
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

      K_IN_ENABLE : in std_logic;         -- for k in 0 to W-1

      K_OUT_ENABLE : out std_logic;       -- for k in 0 to W-1

      M_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1
      M_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

      M_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1
      M_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      C_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      K_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      M_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      BETA_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      C_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_write_heads is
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
  end component;

  component accelerator_write_weighting is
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
  end component;

  -- MEMORY
  ------------------------------------------------------------------------------

  component accelerator_addressing is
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

      K_READ_IN_I_ENABLE : in std_logic;  -- for i in 0 to R-1 (read heads flow)
      K_READ_IN_K_ENABLE : in std_logic;  -- for k in 0 to W-1

      K_READ_OUT_I_ENABLE : out std_logic;  -- for i in 0 to R-1 (read heads flow)
      K_READ_OUT_K_ENABLE : out std_logic;  -- for k in 0 to W-1

      BETA_READ_IN_ENABLE : in std_logic;  -- for i in 0 to R-1 (read heads flow)

      BETA_READ_OUT_ENABLE : out std_logic;  -- for i in 0 to R-1 (read heads flow)

      F_READ_IN_ENABLE : in std_logic;    -- for i in 0 to R-1 (read heads flow)

      F_READ_OUT_ENABLE : out std_logic;  -- for i in 0 to R-1 (read heads flow)

      PI_READ_IN_I_ENABLE : in std_logic;  -- for i in 0 to R-1 (read heads flow)
      PI_READ_IN_P_ENABLE : in std_logic;  -- for p in 0 to 2

      PI_READ_OUT_I_ENABLE : out std_logic;  -- for i in 0 to R-1 (read heads flow)
      PI_READ_OUT_P_ENABLE : out std_logic;  -- for p in 0 to 2

      K_WRITE_IN_K_ENABLE : in std_logic;  -- for k in 0 to W-1
      E_WRITE_IN_K_ENABLE : in std_logic;  -- for k in 0 to W-1
      V_WRITE_IN_K_ENABLE : in std_logic;  -- for k in 0 to W-1

      K_WRITE_OUT_K_ENABLE : out std_logic;  -- for k in 0 to W-1
      E_WRITE_OUT_K_ENABLE : out std_logic;  -- for k in 0 to W-1
      V_WRITE_OUT_K_ENABLE : out std_logic;  -- for k in 0 to W-1

      R_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      R_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      -- DATA
      SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      K_READ_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      BETA_READ_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      F_READ_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      PI_READ_IN   : in std_logic_vector(DATA_SIZE-1 downto 0);

      K_WRITE_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      BETA_WRITE_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      E_WRITE_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      V_WRITE_IN    : in std_logic_vector(DATA_SIZE-1 downto 0);
      GA_WRITE_IN   : in std_logic_vector(DATA_SIZE-1 downto 0);
      GW_WRITE_IN   : in std_logic_vector(DATA_SIZE-1 downto 0);

      R_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_allocation_weighting is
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
  end component;

  component accelerator_backward_weighting is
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

      L_IN_G_ENABLE : in std_logic;       -- for g in 0 to N-1 (square matrix)
      L_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1 (square matrix)

      L_OUT_G_ENABLE : out std_logic;     -- for g in 0 to N-1 (square matrix)
      L_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1 (square matrix)

      W_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
      W_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

      W_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

      B_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      B_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

      -- DATA
      SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      L_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      B_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_content_based_addressing is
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
  end component;

  component accelerator_forward_weighting is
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

      L_IN_G_ENABLE : in std_logic;       -- for g in 0 to N-1 (square tensor)
      L_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1 (square tensor)

      L_OUT_G_ENABLE : out std_logic;     -- for g in 0 to N-1 (square tensor)
      L_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1 (square tensor)

      W_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
      W_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

      W_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

      F_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      F_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

      -- DATA
      SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_X_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      L_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      F_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_memory_matrix is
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

      W_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1
      V_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1
      E_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

      W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1
      V_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1
      E_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      M_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1
      M_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      M_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      V_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      E_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      M_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_memory_retention_vector is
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

      F_IN_ENABLE : in std_logic;         -- for i in 0 to R-1

      F_OUT_ENABLE : out std_logic;       -- for i in 0 to R-1

      W_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
      W_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1

      W_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
      W_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1

      PSI_OUT_ENABLE : out std_logic;     -- for j in 0 to N-1

      -- DATA
      SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      F_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      PSI_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_precedence_weighting is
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

      W_IN_ENABLE : in std_logic;         -- for j in 0 to N-1
      P_IN_ENABLE : in std_logic;         -- for j in 0 to N-1

      W_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1
      P_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      P_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      P_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_sort_vector is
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

      PHI_OUT_ENABLE : out std_logic;     -- for j in 0 to N-1

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      PHI_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_temporal_link_matrix is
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

      L_IN_G_ENABLE : in std_logic;       -- for g in 0 to N-1 (square matrix)
      L_IN_J_ENABLE : in std_logic;       -- for j in 0 to N-1 (square matrix)

      W_IN_ENABLE : in std_logic;         -- for j in 0 to N-1
      P_IN_ENABLE : in std_logic;         -- for j in 0 to N-1

      W_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1
      P_OUT_ENABLE : out std_logic;       -- for j in 0 to N-1

      L_OUT_G_ENABLE : out std_logic;     -- for g in 0 to N-1 (square matrix)
      L_OUT_J_ENABLE : out std_logic;     -- for j in 0 to N-1 (square matrix)

      -- DATA
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      L_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      P_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      L_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_usage_vector is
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
  end component;

  -- TOP
  ------------------------------------------------------------------------------

  component accelerator_interface_matrix is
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
  end component;

  component accelerator_interface_vector is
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
      U_IN_S_ENABLE : in std_logic;       -- for s in 0 to S-1
      U_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

      U_OUT_S_ENABLE : out std_logic;     -- for s in 0 to S-1
      U_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

      -- Hidden State
      H_IN_ENABLE : in std_logic;         -- for l in 0 to L-1

      H_OUT_ENABLE : out std_logic;       -- for l in 0 to L-1

      -- Interface
      XI_OUT_ENABLE : out std_logic;      -- for s in 0 to S-1

      -- DATA
      SIZE_S_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_L_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      H_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      XI_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  component accelerator_output_vector is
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
  end component;

  component accelerator_top is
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

      W_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
      W_IN_X_ENABLE : in std_logic;       -- for x in 0 to X-1

      W_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
      W_OUT_X_ENABLE : out std_logic;     -- for x in 0 to X-1

      K_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
      K_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
      K_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

      K_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      K_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
      K_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      U_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
      U_IN_P_ENABLE : in std_logic;       -- for p in 0 to L-1

      U_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
      U_OUT_P_ENABLE : out std_logic;     -- for p in 0 to L-1

      V_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
      V_IN_S_ENABLE : in std_logic;       -- for s in 0 to S-1

      V_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
      V_OUT_S_ENABLE : out std_logic;     -- for s in 0 to S-1

      D_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1 (read heads flow)
      D_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1
      D_IN_M_ENABLE : in std_logic;       -- for m in 0 to M-1

      D_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1 (read heads flow)
      D_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1
      D_OUT_M_ENABLE : out std_logic;     -- for m in 0 to M-1

      B_IN_ENABLE : in std_logic;         -- for l in 0 to L-1

      B_OUT_ENABLE : out std_logic;       -- for l in 0 to L-1

      X_IN_ENABLE : in std_logic;         -- for x in 0 to X-1

      X_OUT_ENABLE : out std_logic;       -- for x in 0 to X-1

      P_IN_I_ENABLE : in std_logic;       -- for i in 0 to R-1
      P_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
      P_IN_K_ENABLE : in std_logic;       -- for k in 0 to W-1

      P_OUT_I_ENABLE : out std_logic;     -- for i in 0 to R-1
      P_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
      P_OUT_K_ENABLE : out std_logic;     -- for k in 0 to W-1

      Q_IN_Y_ENABLE : in std_logic;       -- for y in 0 to Y-1
      Q_IN_L_ENABLE : in std_logic;       -- for l in 0 to L-1

      Q_OUT_Y_ENABLE : out std_logic;     -- for y in 0 to Y-1
      Q_OUT_L_ENABLE : out std_logic;     -- for l in 0 to L-1

      Y_OUT_ENABLE : out std_logic;       -- for y in 0 to Y-1

      -- DATA
      SIZE_X_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_Y_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_N_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_W_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_L_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);
      SIZE_R_IN : in std_logic_vector(CONTROL_SIZE-1 downto 0);

      W_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      K_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      U_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      V_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      D_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      B_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      X_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      P_IN : in std_logic_vector(DATA_SIZE-1 downto 0);
      Q_IN : in std_logic_vector(DATA_SIZE-1 downto 0);

      Y_OUT : out std_logic_vector(DATA_SIZE-1 downto 0)
      );
  end component;

  -- Binary64 datapath for finite, normal operands. Flush subnormals to zero
  -- and saturate overflow. Gate functions use 54 fractional guard bits.
  subtype dnc_word is std_logic_vector(63 downto 0);
  type dnc_buffer is array (natural range <>) of dnc_word;

  function fp_less(a, b : dnc_word) return boolean;
  function fp_add(a, b : dnc_word) return dnc_word;
  function fp_sub(a, b : dnc_word) return dnc_word;
  function fp_mul(a, b : dnc_word) return dnc_word;
  function fp_div(a, b : dnc_word) return dnc_word;
  function fp_sqrt(a : dnc_word) return dnc_word;
  function exp_negative(a : dnc_word) return dnc_word;
  function logistic(a : dnc_word) return dnc_word;
  function fp_tanh(a : dnc_word) return dnc_word;
  function oneplus(a : dnc_word) return dnc_word;
end package;

package body accelerator_core_vhdl_pkg is

  subtype magnitude is unsigned(63 downto 0);
  constant unit_q : magnitude := x"0040000000000000";

  function fp_less(a, b : dnc_word) return boolean is
  begin
    if a(63) /= b(63) then
      return a(63) = '1';
    elsif a(63) = '1' then
      return unsigned(a) > unsigned(b);
    end if;
    return unsigned(a) < unsigned(b);
  end function;

  function exponent(a : dnc_word) return natural is
  begin
    return to_integer(unsigned(a(62 downto 52)));
  end function;

  -- Normalize bit 55 and round to nearest, ties to even.
  function pack_word(sign_bit : std_logic; power : integer; value : magnitude) return dnc_word is
    variable mantissa : magnitude := value;
    variable e : integer := power;
  begin
    if value = 0 then return ZERO_DATA; end if;
    if mantissa(56) = '1' then
      mantissa(1) := mantissa(1) or mantissa(0);
      mantissa := shift_right(mantissa, 1);
      e := e + 1;
    end if;
    for i in 0 to 54 loop
      if mantissa(55) = '0' then
        mantissa := shift_left(mantissa, 1);
        e := e - 1;
      end if;
    end loop;
    if mantissa(2) = '1' and (mantissa(3) or mantissa(1) or mantissa(0)) = '1' then
      mantissa := mantissa + 8;
      if mantissa(56) = '1' then e := e + 1; end if;
    end if;
    if e < 1 then return ZERO_DATA; end if;
    if e > 2046 then return sign_bit & "111" & x"FEFFFFFFFFFFFFF"; end if;
    return sign_bit & std_logic_vector(to_unsigned(e, 11)) & std_logic_vector(mantissa(54 downto 3));
  end function;

  function fraction(a : dnc_word) return unsigned is
  begin
    return unsigned('1' & a(51 downto 0));
  end function;

  function fp_add(a, b : dnc_word) return dnc_word is
    variable large, small : dnc_word;
    variable x, y : magnitude;
    variable distance : natural;
  begin
    if unsigned(a(62 downto 0)) >= unsigned(b(62 downto 0)) then
      large := a; small := b;
    else
      large := b; small := a;
    end if;
    if exponent(large) = 0 then return ZERO_DATA; end if;
    distance := exponent(large) - exponent(small);
    if exponent(small) = 0 or distance > 55 then return large; end if;
    x := shift_left(resize(fraction(large), 64), 3);
    y := shift_left(resize(fraction(small), 64), 3);
    if shift_left(shift_right(y, distance), distance) /= y then
      y := shift_right(y, distance); y(0) := '1';
    else
      y := shift_right(y, distance);
    end if;
    if large(63) = small(63) then x := x + y; else x := x - y; end if;
    return pack_word(large(63), exponent(large), x);
  end function;

  function fp_sub(a, b : dnc_word) return dnc_word is
  begin
    return fp_add(a, (not b(63)) & b(62 downto 0));
  end function;

  function fp_mul(a, b : dnc_word) return dnc_word is
    variable product : unsigned(105 downto 0);
    variable m : magnitude;
  begin
    if exponent(a) = 0 or exponent(b) = 0 then return ZERO_DATA; end if;
    product := fraction(a) * fraction(b);
    m := resize(product(105 downto 49), 64);
    if product(48 downto 0) /= 0 then m(0) := '1'; end if;
    return pack_word(a(63) xor b(63), exponent(a) + exponent(b) - 1023, m);
  end function;

  -- A zero norm contributes zero similarity.
  function fp_div(a, b : dnc_word) return dnc_word is
    variable rem_q, divisor, quotient : magnitude;
  begin
    if exponent(a) = 0 or exponent(b) = 0 then return ZERO_DATA; end if;
    rem_q := resize(fraction(a), 64);
    divisor := resize(fraction(b), 64);
    quotient := (others => '0');
    for i in 55 downto 0 loop
      if rem_q >= divisor then
        quotient(i) := '1';
        rem_q := rem_q - divisor;
      end if;
      rem_q := shift_left(rem_q, 1);
    end loop;
    if rem_q /= 0 then quotient(0) := '1'; end if;
    return pack_word(a(63) xor b(63), exponent(a) - exponent(b) + 1023, quotient);
  end function;

  function fp_sqrt(a : dnc_word) return dnc_word is
    variable radicand : unsigned(111 downto 0);
    variable rem_q, root, trial : magnitude := (others => '0');
  begin
    if exponent(a) = 0 or a(63) = '1' then return ZERO_DATA; end if;
    radicand := shift_left(resize(fraction(a), 112), 58);
    if a(52) = '0' then radicand := shift_left(radicand, 1); end if;
    for i in 55 downto 0 loop
      rem_q := shift_left(rem_q, 2);
      rem_q(1 downto 0) := radicand(2*i+1 downto 2*i);
      trial := shift_left(root, 2) + 1;
      root := shift_left(root, 1);
      if rem_q >= trial then rem_q := rem_q - trial; root(0) := '1'; end if;
    end loop;
    if rem_q /= 0 then root(0) := '1'; end if;
    return pack_word('0', (exponent(a)+1023)/2, root);
  end function;

  -- -ln(1 - 2**(-i)) in Q10.54. Each rotation uses one shift and subtraction.
  type log_table is array (1 to 54) of magnitude;
  constant step_q : log_table := (
     1 => x"002C5C85FDF473DE",
     2 => x"001269621134DB92",
     3 => x"00088BC74113F23E",
     4 => x"000421662D678E82",
     5 => x"0002082BB13CE888",
     6 => x"0001020565893584",
     7 => x"00008080ABAC46F4",
     8 => x"000040201565622D",
     9 => x"0000200802ABAB11",
    10 => x"0000100200556559",
    11 => x"00000800800AABAB",
    12 => x"0000040020015565",
    13 => x"0000020008002AAC",
    14 => x"0000010002000555",
    15 => x"00000080008000AB",
    16 => x"0000004000200015",
    17 => x"0000002000080003",
    18 => x"0000001000020000",
    19 => x"0000000800008000",
    20 => x"0000000400002000",
    21 => x"0000000200000800",
    22 => x"0000000100000200",
    23 => x"0000000080000080",
    24 => x"0000000040000020",
    25 => x"0000000020000008",
    26 => x"0000000010000002",
    27 => x"0000000008000000",
    28 => x"0000000004000000",
    29 => x"0000000002000000",
    30 => x"0000000001000000",
    31 => x"0000000000800000",
    32 => x"0000000000400000",
    33 => x"0000000000200000",
    34 => x"0000000000100000",
    35 => x"0000000000080000",
    36 => x"0000000000040000",
    37 => x"0000000000020000",
    38 => x"0000000000010000",
    39 => x"0000000000008000",
    40 => x"0000000000004000",
    41 => x"0000000000002000",
    42 => x"0000000000001000",
    43 => x"0000000000000800",
    44 => x"0000000000000400",
    45 => x"0000000000000200",
    46 => x"0000000000000100",
    47 => x"0000000000000080",
    48 => x"0000000000000040",
    49 => x"0000000000000020",
    50 => x"0000000000000010",
    51 => x"0000000000000008",
    52 => x"0000000000000004",
    53 => x"0000000000000002",
    54 => x"0000000000000001"
    );

  function decay_q(a : dnc_word) return magnitude is
    variable residual, result : magnitude;
  begin
    if exponent(a) >= 1029 then
      residual := (others => '0');
      result := (others => '0');
    else
      residual := shift_right(shift_left(resize(fraction(a), 64), 7), 1028 - exponent(a));
      result := unit_q;
    end if;
    for i in 6 downto 0 loop
      if residual >= shift_left(step_q(1), i) then
        residual := residual - shift_left(step_q(1), i);
        result := shift_right(result, 2**i);
      end if;
    end loop;
    for i in 2 to 54 loop
      for j in 1 to 2 loop
        if residual >= step_q(i) then
          residual := residual - step_q(i);
          result := result - shift_right(result, i);
        end if;
      end loop;
    end loop;
    return result;
  end function;

  function exp_negative(a : dnc_word) return dnc_word is
  begin
    return pack_word('0', 1024, decay_q(a));
  end function;

  function logistic(a : dnc_word) return dnc_word is
    variable decay : dnc_word := exp_negative(a);
  begin
    if a(63) = '1' then return fp_div(decay, fp_add(ONE_DATA, decay)); end if;
    return fp_div(ONE_DATA, fp_add(ONE_DATA, decay));
  end function;

  function fp_tanh(a : dnc_word) return dnc_word is
  begin
    return fp_sub(fp_mul(TWO_DATA, logistic(fp_add(a, a))), ONE_DATA);
  end function;

  function oneplus(a : dnc_word) return dnc_word is
    variable residual, trial, result : magnitude;
    variable base : dnc_word := ONE_DATA;
  begin
    if a(63) = '0' then base := fp_add(base, a); end if;
    residual := unit_q + decay_q(a);
    result := (others => '0');
    for i in 1 to 54 loop
      for j in 1 to 2 loop
        trial := residual - shift_right(residual, i);
        if trial >= unit_q then
          residual := trial;
          result := result + step_q(i);
        end if;
      end loop;
    end loop;
    return fp_add(base, pack_word('0', 1024, result));
  end function;
end package body;
