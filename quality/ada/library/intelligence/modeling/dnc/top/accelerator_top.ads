-----------------------------------------------------------------------------------
--                                            __ _      _     _                  --
--                                           / _(_)    | |   | |                 --
--                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 --
--               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 --
--              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 --
--               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 --
--                  | |                                                          --
--                  |_|                                                          --
--                                                                               --
--                                                                               --
--              PU-DNC                                                           --
--              Numerical accelerator model                                      --
--                                                                               --
-----------------------------------------------------------------------------------

-----------------------------------------------------------------------------------
--                                                                               --
-- Copyright (c) 2020-2024 by the author(s)                                      --
--                                                                               --
-- Permission is hereby granted, free of charge, to any person obtaining a copy  --
-- of this software and associated documentation files (the "Software"), to deal --
-- in the Software without restriction, including without limitation the rights  --
-- to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     --
-- copies of the Software, and to permit persons to whom the Software is         --
-- furnished to do so, subject to the following conditions:                      --
--                                                                               --
-- The above copyright notice and this permission notice shall be included in    --
-- all copies or substantial portions of the Software.                           --
--                                                                               --
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    --
-- IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      --
-- FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   --
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        --
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, --
-- OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     --
-- THE SOFTWARE.                                                                 --
--                                                                               --
-- ============================================================================= --
-- Author(s):                                                                    --
--   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           --
--                                                                               --
-----------------------------------------------------------------------------------

package accelerator_top is
  -- Flat row-major storage, indexed from zero.
  type Vector is array (Natural range <>) of Long_Float;

  -- Read external memory and project controller output.
  -- keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
  function Evaluate (h: Natural; n: Natural; m: Natural; p: Natural; d: Natural; keys: Vector; memory: Vector; projection: Vector; direct: Vector; hidden: Vector) return Vector;

  -- PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
  -- Inputs follow W, K, U, V, D, B, X, P, Q. Return Y followed by the next state.
  -- State order: hidden, memory, usage, write weights, precedence, links, read weights.
  -- Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
  -- weights[inputs * neurons], keys[heads * neurons * width], recurrent[neurons * neurons],
  -- projection[neurons * (3 * width + 3)], decoder[heads * neurons * (width + 5)],
  -- bias[neurons], data[inputs], readout[heads * outputs * width], direct[outputs * neurons],
  -- previous[neurons + slots * width + slots + slots + slots + slots * slots + heads * slots] ->
  -- result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads *
  -- slots].
  function Evaluate_Frame(inputs : Natural; outputs : Natural; slots : Natural; width : Natural;
      neurons : Natural; heads : Natural; weights : Vector; keys : Vector; recurrent : Vector;
      projection : Vector; decoder : Vector; bias : Vector; data : Vector; readout : Vector;
      direct : Vector; previous : Vector) return Vector;
end accelerator_top;
