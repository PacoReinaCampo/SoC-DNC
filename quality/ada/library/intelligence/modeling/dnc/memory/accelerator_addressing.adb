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

with Ada.Numerics.Long_Elementary_Functions; use Ada.Numerics.Long_Elementary_Functions;

package body accelerator_addressing is
  function Evaluate (n: Natural; m: Natural; keys: Vector; strength: Long_Float; memory: Vector; usage: Vector; allocation_gate: Long_Float; write_gate: Long_Float) return Vector is
    scores : Vector (0 .. m - 1) := (others => 0.0);
    lookup : Vector (0 .. m - 1) := (others => 0.0);
    order : array (0 .. m - 1) of Natural := (others => 0);
    result : Vector (0 .. m - 1) := (others => 0.0);
    peak : Long_Float;
    total : Long_Float;
    prefix : Long_Float;
    dot : Long_Float;
    aa : Long_Float;
    bb : Long_Float;
    position : Natural;
    slot : Natural;
  begin
    if n = 0 or else m = 0 or else keys'First /= 0 or else keys'Length /= n or else memory'First /= 0 or else memory'Length /= m * n or else usage'First /= 0 or else usage'Length /= m then raise Constraint_Error with "Invalid addressing dimensions"; end if;
    for i in 0 .. m - 1 loop
      dot := 0.0;
      aa := 0.0;
      bb := 0.0;
      for j in 0 .. n - 1 loop
        dot := dot + (keys(j) * memory((i) * n + j));
        aa := aa + (keys(j) * keys(j));
        bb := bb + (memory((i) * n + j) * memory((i) * n + j));
      end loop;
      scores(i) := (if aa * bb > 0.0 then strength * (dot / Sqrt (aa * bb)) else 0.0);
    end loop;
    peak := scores(0);
    for i in 0 .. m - 1 loop
      if scores(i) > peak then
        peak := scores(i);
      end if;
    end loop;
    total := 0.0;
    for i in 0 .. m - 1 loop
      scores(i) := exp((scores(i) - peak));
      total := total + scores(i);
    end loop;
    for i in 0 .. m - 1 loop
      lookup(i) := scores(i) / total;
    end loop;
    for i in 0 .. m - 1 loop
      position := 0;
      for j in 0 .. m - 1 loop
        if (usage(j) < usage(i) or else (usage(j) = usage(i) and then j < i)) then
          position := position + 1;
        end if;
      end loop;
      order(position) := i;
    end loop;
    prefix := 1.0;
    for i in 0 .. m - 1 loop
      slot := order(i);
      result(slot) := (1.0 - usage(slot)) * prefix;
      prefix := prefix * usage(slot);
    end loop;
    for i in 0 .. m - 1 loop
      result(i) := write_gate * ((allocation_gate * result(i)) + ((1.0 - allocation_gate) * lookup(i)));
    end loop;
    return result;
  end Evaluate;

  -- PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
  -- Gates are write then allocation. Modes are backward, content, forward.
  -- Return the head read vectors followed by the next state.
  -- State order: memory, usage, write weights, precedence, links, read weights.
  -- Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
  -- read_keys[heads * width], read_strength[heads], free_gate[heads], modes[heads * 3],
  -- write_key[width], write_strength[1], erase[width], value[width], gates[2], previous[slots *
  -- width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
  -- slots * width + slots + slots + slots + slots * slots + heads * slots].
  function Evaluate_Frame(slots : Natural; width : Natural; heads : Natural; read_keys : Vector;
      read_strength : Vector; free_gate : Vector; modes : Vector; write_key : Vector;
      write_strength : Vector; erase : Vector; value : Vector; gates : Vector; previous : Vector) return Vector is
    scores : Vector (0 .. slots - 1) := (others => 0.0);
    out_reads : Vector (0 .. heads * width - 1) := (others => 0.0);
    memory : Vector (0 .. slots * width - 1) := (others => 0.0);
    usage : Vector (0 .. slots - 1) := (others => 0.0);
    writes : Vector (0 .. slots - 1) := (others => 0.0);
    precedence : Vector (0 .. slots - 1) := (others => 0.0);
    links : Vector (0 .. slots * slots - 1) := (others => 0.0);
    reads : Vector (0 .. heads * slots - 1) := (others => 0.0);
    next_read : Vector (0 .. slots - 1) := (others => 0.0);
    result : Vector (0 .. heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots - 1) := (others => 0.0);
    retention, dot, key_norm, row_norm, key_value, cell_value, norm, peak, total, write_total, prefix, allocation, read_dot, read_key_norm, read_row_norm, read_key_value, read_cell_value, read_norm, read_peak, read_total, forward, backward, read_sum : Long_Float;
  begin
    if slots > 15 or else slots = 0 or else width > 15 or else width = 0 or else heads > 15 or else
        heads = 0 or else read_keys'First /= 0 or else read_keys'Length /= heads * width or else
        read_strength'First /= 0 or else read_strength'Length /= heads or else free_gate'First /= 0 or else
        free_gate'Length /= heads or else modes'First /= 0 or else modes'Length /= heads * 3 or else
        write_key'First /= 0 or else write_key'Length /= width or else write_strength'First /= 0 or else
        write_strength'Length /= 1 or else erase'First /= 0 or else erase'Length /= width or else
        value'First /= 0 or else value'Length /= width or else gates'First /= 0 or else gates'Length /= 2 or else
        previous'First /= 0 or else
        previous'Length /= slots * width + slots + slots + slots + slots * slots + heads * slots then
      raise Constraint_Error with "Invalid frame dimensions";
    end if;
    for j in 0 .. slots * width - 1 loop
      memory(j) := previous(j);
    end loop;
    for j in 0 .. slots - 1 loop
      usage(j) := previous(slots * width + j);
    end loop;
    for j in 0 .. slots - 1 loop
      writes(j) := previous(slots * width + slots + j);
    end loop;
    for j in 0 .. slots - 1 loop
      precedence(j) := previous(slots * width + slots + slots + j);
    end loop;
    for j in 0 .. slots * slots - 1 loop
      links(j) := previous(slots * width + slots + slots + slots + j);
    end loop;
    for j in 0 .. heads * slots - 1 loop
      reads(j) := previous(slots * width + slots + slots + slots + slots * slots + j);
    end loop;
    -- Retention uses the old reads and write weights. Preserve order on equal usages.
    for j in 0 .. slots - 1 loop
      retention := 1.0;
      for i in 0 .. heads - 1 loop
        retention := retention * (1.0 - free_gate(i) * reads(i * slots + j));
      end loop;
      usage(j) := (usage(j) + writes(j) - usage(j) * writes(j)) * retention;
    end loop;
    -- Normalize cosine scores with a zero score for a zero-norm key or row.
    for j in 0 .. slots - 1 loop
      dot := 0.0;
      key_norm := 0.0;
      row_norm := 0.0;
      for k in 0 .. width - 1 loop
        key_value := write_key(k);
        cell_value := memory(j * width + k);
        dot := dot + key_value * cell_value;
        key_norm := key_norm + key_value * key_value;
        row_norm := row_norm + cell_value * cell_value;
      end loop;
      norm := sqrt(key_norm * row_norm);
      scores(j) := 0.0;
      if norm > 0.0 then
        scores(j) := write_strength(0) * (dot / norm);
      end if;
    end loop;
    peak := scores(0);
    for j in 0 .. slots - 1 loop
      if scores(j) > peak then
        peak := scores(j);
      end if;
    end loop;
    total := 0.0;
    for j in 0 .. slots - 1 loop
      scores(j) := exp(scores(j) - peak);
      total := total + scores(j);
    end loop;
    write_total := 0.0;
    for j in 0 .. slots - 1 loop
      prefix := 1.0;
      for g in 0 .. slots - 1 loop
        if usage(g) < usage(j) or else (usage(g) = usage(j) and then g < j) then
          prefix := prefix * usage(g);
        end if;
      end loop;
      allocation := (1.0 - usage(j)) * prefix;
      writes(j) := gates(0) * (gates(1) * allocation + (1.0 - gates(1)) * (scores(j) / total));
      write_total := write_total + writes(j);
      for k in 0 .. width - 1 loop
        memory(j * width + k) := memory(j * width + k) * (1.0 - writes(j) * erase(k)) + writes(j) * value(k);
      end loop;
    end loop;
    -- Advance temporal links before committing the new precedence vector.
    for j in 0 .. slots - 1 loop
      for g in 0 .. slots - 1 loop
        if j = g then
          links(j * slots + g) := 0.0;
        end if;
        if j /= g then
          links(j * slots + g) := (1.0 - writes(j) - writes(g)) * links(j * slots + g) + writes(j) * precedence(g);
        end if;
      end loop;
    end loop;
    for j in 0 .. slots - 1 loop
      precedence(j) := (1.0 - write_total) * precedence(j) + writes(j);
    end loop;
    -- Traverse both link directions with the old head weights.
    for i in 0 .. heads - 1 loop
      for j in 0 .. slots - 1 loop
        read_dot := 0.0;
        read_key_norm := 0.0;
        read_row_norm := 0.0;
        for k in 0 .. width - 1 loop
          read_key_value := read_keys(i * width + k);
          read_cell_value := memory(j * width + k);
          read_dot := read_dot + read_key_value * read_cell_value;
          read_key_norm := read_key_norm + read_key_value * read_key_value;
          read_row_norm := read_row_norm + read_cell_value * read_cell_value;
        end loop;
        read_norm := sqrt(read_key_norm * read_row_norm);
        scores(j) := 0.0;
        if read_norm > 0.0 then
          scores(j) := read_strength(i) * (read_dot / read_norm);
        end if;
      end loop;
      read_peak := scores(0);
      for j in 0 .. slots - 1 loop
        if scores(j) > read_peak then
          read_peak := scores(j);
        end if;
      end loop;
      read_total := 0.0;
      for j in 0 .. slots - 1 loop
        scores(j) := exp(scores(j) - read_peak);
        read_total := read_total + scores(j);
      end loop;
      for j in 0 .. slots - 1 loop
        forward := 0.0;
        backward := 0.0;
        for g in 0 .. slots - 1 loop
          forward := forward + links(j * slots + g) * reads(i * slots + g);
          backward := backward + links(g * slots + j) * reads(i * slots + g);
        end loop;
        next_read(j) := modes(i * 3) * backward + modes(i * 3 + 1) * (scores(j) / read_total) + modes(i * 3 + 2) * forward;
      end loop;
      for j in 0 .. slots - 1 loop
        reads(i * slots + j) := next_read(j);
      end loop;
      for k in 0 .. width - 1 loop
        read_sum := 0.0;
        for j in 0 .. slots - 1 loop
          read_sum := read_sum + next_read(j) * memory(j * width + k);
        end loop;
        out_reads(i * width + k) := read_sum;
      end loop;
    end loop;
    for j in 0 .. heads * width - 1 loop
      result(j) := out_reads(j);
    end loop;
    -- Append the complete next state so independent instances never share storage.
    for j in 0 .. slots * width - 1 loop
      result(heads * width + j) := memory(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(heads * width + slots * width + j) := usage(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(heads * width + slots * width + slots + j) := writes(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(heads * width + slots * width + slots + slots + j) := precedence(j);
    end loop;
    for j in 0 .. slots * slots - 1 loop
      result(heads * width + slots * width + slots + slots + slots + j) := links(j);
    end loop;
    for j in 0 .. heads * slots - 1 loop
      result(heads * width + slots * width + slots + slots + slots + slots * slots + j) := reads(j);
    end loop;
    return result;
  end Evaluate_Frame;
end accelerator_addressing;
