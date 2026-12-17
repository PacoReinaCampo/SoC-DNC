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

package body accelerator_top is
  function Evaluate (h: Natural; n: Natural; m: Natural; p: Natural; d: Natural; keys: Vector; memory: Vector; projection: Vector; direct: Vector; hidden: Vector) return Vector is
    reads : Vector (0 .. h * n - 1) := (others => 0.0);
    scores : Vector (0 .. m - 1) := (others => 0.0);
    result : Vector (0 .. p - 1) := (others => 0.0);
    peak : Long_Float;
    total : Long_Float;
    dot : Long_Float;
  begin
    if h = 0 or else n = 0 or else m = 0 or else p = 0 or else d = 0 or else keys'First /= 0 or else keys'Length /= h * n or else memory'First /= 0 or else memory'Length /= m * n or else projection'First /= 0 or else projection'Length /= p * h * n or else direct'First /= 0 or else direct'Length /= p * d or else hidden'First /= 0 or else hidden'Length /= d then raise Constraint_Error with "Invalid top dimensions"; end if;
    for i in 0 .. h - 1 loop
      for j in 0 .. m - 1 loop
        dot := 0.0;
        for k in 0 .. n - 1 loop
          dot := dot + (keys((i) * n + k) * memory((j) * n + k));
        end loop;
        scores(j) := dot / sqrt(Long_Float (n));
      end loop;
      peak := scores(0);
      for j in 0 .. m - 1 loop
        if scores(j) > peak then
          peak := scores(j);
        end if;
      end loop;
      total := 0.0;
      for j in 0 .. m - 1 loop
        scores(j) := exp((scores(j) - peak));
        total := total + scores(j);
      end loop;
      for j in 0 .. m - 1 loop
        for k in 0 .. n - 1 loop
          reads((i) * n + k) := reads((i) * n + k) + ((scores(j) / total) * memory((j) * n + k));
        end loop;
      end loop;
    end loop;
    for i in 0 .. p - 1 loop
      for j in 0 .. h - 1 loop
        for k in 0 .. n - 1 loop
          result(i) := result(i) + (projection(((i) * h + j) * n + k) * reads((j) * n + k));
        end loop;
      end loop;
      for j in 0 .. d - 1 loop
        result(i) := result(i) + (direct((i) * d + j) * hidden(j));
      end loop;
    end loop;
    return result;
  end Evaluate;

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
      direct : Vector; previous : Vector) return Vector is
    scores : Vector (0 .. slots - 1) := (others => 0.0);
    out_reads : Vector (0 .. heads * width - 1) := (others => 0.0);
    read_keys : Vector (0 .. heads * width - 1) := (others => 0.0);
    read_strength : Vector (0 .. heads - 1) := (others => 0.0);
    free_gate : Vector (0 .. heads - 1) := (others => 0.0);
    modes : Vector (0 .. heads * 3 - 1) := (others => 0.0);
    write_key : Vector (0 .. width - 1) := (others => 0.0);
    write_strength : Vector (0 .. 1 - 1) := (others => 0.0);
    erase : Vector (0 .. width - 1) := (others => 0.0);
    value : Vector (0 .. width - 1) := (others => 0.0);
    gates : Vector (0 .. 2 - 1) := (others => 0.0);
    xi : Vector (0 .. 3 * width + 3 - 1) := (others => 0.0);
    rho : Vector (0 .. heads * (width + 5) - 1) := (others => 0.0);
    memory : Vector (0 .. slots * width - 1) := (others => 0.0);
    usage : Vector (0 .. slots - 1) := (others => 0.0);
    writes : Vector (0 .. slots - 1) := (others => 0.0);
    precedence : Vector (0 .. slots - 1) := (others => 0.0);
    links : Vector (0 .. slots * slots - 1) := (others => 0.0);
    reads : Vector (0 .. heads * slots - 1) := (others => 0.0);
    next_read : Vector (0 .. slots - 1) := (others => 0.0);
    hidden : Vector (0 .. neurons - 1) := (others => 0.0);
    result : Vector (0 .. outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots - 1) := (others => 0.0);
    xi_sum, rho_sum, mode_peak, mode_sum, free_input, free_decay, raw_read, gate_input, decay, raw_strength, erase_input, erase_decay, retention, dot, key_norm, row_norm, key_value, cell_value, norm, peak, total, write_total, prefix, allocation, read_dot, read_key_norm, read_row_norm, read_key_value, read_cell_value, read_norm, read_peak, read_total, forward, backward, read_sum, activation, hidden_input, hidden_decay, projected : Long_Float;
  begin
    if inputs > 15 or else inputs = 0 or else outputs > 15 or else outputs = 0 or else slots > 15 or else
        slots = 0 or else width > 15 or else width = 0 or else neurons > 15 or else neurons = 0 or else
        heads > 15 or else heads = 0 or else weights'First /= 0 or else weights'Length /= inputs * neurons or else
        keys'First /= 0 or else keys'Length /= heads * neurons * width or else recurrent'First /= 0 or else
        recurrent'Length /= neurons * neurons or else projection'First /= 0 or else
        projection'Length /= neurons * (3 * width + 3) or else decoder'First /= 0 or else
        decoder'Length /= heads * neurons * (width + 5) or else bias'First /= 0 or else
        bias'Length /= neurons or else data'First /= 0 or else data'Length /= inputs or else
        readout'First /= 0 or else readout'Length /= heads * outputs * width or else direct'First /= 0 or else
        direct'Length /= outputs * neurons or else previous'First /= 0 or else
        previous'Length /= neurons + slots * width + slots + slots + slots + slots * slots + heads * slots then
      raise Constraint_Error with "Invalid frame dimensions";
    end if;
    -- Decode the previous hidden vector before modifying any recurrent state.
    for s in 0 .. 3 * width + 3 - 1 loop
      xi_sum := 0.0;
      for l in 0 .. neurons - 1 loop
        xi_sum := xi_sum + projection(l * (3 * width + 3) + s) * previous(l);
      end loop;
      xi(s) := xi_sum;
    end loop;
    for i in 0 .. heads - 1 loop
      for t in 0 .. width + 5 - 1 loop
        rho_sum := 0.0;
        for l in 0 .. neurons - 1 loop
          rho_sum := rho_sum + decoder((i * neurons + l) * (width + 5) + t) * previous(l);
        end loop;
        rho(i * (width + 5) + t) := rho_sum;
      end loop;
      mode_peak := rho(i * (width + 5));
      for t in 0 .. 3 - 1 loop
        if mode_peak < rho(i * (width + 5) + t) then
          mode_peak := rho(i * (width + 5) + t);
        end if;
      end loop;
      mode_sum := 0.0;
      for t in 0 .. 3 - 1 loop
        modes(i * 3 + t) := exp(rho(i * (width + 5) + t) - mode_peak);
        mode_sum := mode_sum + modes(i * 3 + t);
      end loop;
      for t in 0 .. 3 - 1 loop
        modes(i * 3 + t) := modes(i * 3 + t) / mode_sum;
      end loop;
      free_input := rho(i * (width + 5) + 3);
      free_decay := exp(-abs(free_input));
      free_gate(i) := 1.0 / (1.0 + free_decay);
      if free_input < 0.0 then
        free_gate(i) := free_decay / (1.0 + free_decay);
      end if;
      raw_read := rho(i * (width + 5) + 4);
      read_strength(i) := 1.0 + log(1.0 + exp(-abs(raw_read)));
      if raw_read > 0.0 then
        read_strength(i) := read_strength(i) + raw_read;
      end if;
      for k in 0 .. width - 1 loop
        read_keys(i * width + k) := rho(i * (width + 5) + k + 5);
      end loop;
    end loop;
    for t in 0 .. 2 - 1 loop
      gate_input := xi(t);
      decay := exp(-abs(gate_input));
      gates(t) := 1.0 / (1.0 + decay);
      if gate_input < 0.0 then
        gates(t) := decay / (1.0 + decay);
      end if;
    end loop;
    raw_strength := xi(2 * width + 2);
    write_strength(0) := 1.0 + log(1.0 + exp(-abs(raw_strength)));
    if raw_strength > 0.0 then
      write_strength(0) := write_strength(0) + raw_strength;
    end if;
    for k in 0 .. width - 1 loop
      value(k) := xi(2 + k);
      write_key(k) := xi(2 * width + 3 + k);
      erase_input := xi(width + 2 + k);
      erase_decay := exp(-abs(erase_input));
      erase(k) := 1.0 / (1.0 + erase_decay);
      if erase_input < 0.0 then
        erase(k) := erase_decay / (1.0 + erase_decay);
      end if;
    end loop;
    for j in 0 .. slots * width - 1 loop
      memory(j) := previous(neurons + j);
    end loop;
    for j in 0 .. slots - 1 loop
      usage(j) := previous(neurons + slots * width + j);
    end loop;
    for j in 0 .. slots - 1 loop
      writes(j) := previous(neurons + slots * width + slots + j);
    end loop;
    for j in 0 .. slots - 1 loop
      precedence(j) := previous(neurons + slots * width + slots + slots + j);
    end loop;
    for j in 0 .. slots * slots - 1 loop
      links(j) := previous(neurons + slots * width + slots + slots + slots + j);
    end loop;
    for j in 0 .. heads * slots - 1 loop
      reads(j) := previous(neurons + slots * width + slots + slots + slots + slots * slots + j);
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
    -- Evaluate W, K, D, V and U in the same order as the controller.
    for l in 0 .. neurons - 1 loop
      activation := bias(l);
      for x in 0 .. inputs - 1 loop
        activation := activation + weights(x * neurons + l) * data(x);
      end loop;
      for i in 0 .. heads - 1 loop
        for k in 0 .. width - 1 loop
          activation := activation + keys((i * neurons + l) * width + k) * out_reads(i * width + k);
        end loop;
      end loop;
      for i in 0 .. heads - 1 loop
        for t in 0 .. width + 5 - 1 loop
          activation := activation + decoder((i * neurons + l) * (width + 5) + t) * rho(i * (width + 5) + t);
        end loop;
      end loop;
      for s in 0 .. 3 * width + 3 - 1 loop
        activation := activation + projection(l * (3 * width + 3) + s) * xi(s);
      end loop;
      for t in 0 .. neurons - 1 loop
        activation := activation + recurrent(l * neurons + t) * previous(t);
      end loop;
      hidden_input := activation;
      hidden_decay := exp(-abs(hidden_input));
      hidden(l) := 1.0 / (1.0 + hidden_decay);
      if hidden_input < 0.0 then
        hidden(l) := hidden_decay / (1.0 + hidden_decay);
      end if;
    end loop;
    for y in 0 .. outputs - 1 loop
      projected := 0.0;
      for i in 0 .. heads - 1 loop
        for k in 0 .. width - 1 loop
          projected := projected + readout((i * outputs + y) * width + k) * out_reads(i * width + k);
        end loop;
      end loop;
      for l in 0 .. neurons - 1 loop
        projected := projected + direct(y * neurons + l) * hidden(l);
      end loop;
      result(y) := projected;
    end loop;
    -- Append the complete next state so independent instances never share storage.
    for j in 0 .. neurons - 1 loop
      result(outputs + j) := hidden(j);
    end loop;
    for j in 0 .. slots * width - 1 loop
      result(outputs + neurons + j) := memory(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(outputs + neurons + slots * width + j) := usage(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(outputs + neurons + slots * width + slots + j) := writes(j);
    end loop;
    for j in 0 .. slots - 1 loop
      result(outputs + neurons + slots * width + slots + slots + j) := precedence(j);
    end loop;
    for j in 0 .. slots * slots - 1 loop
      result(outputs + neurons + slots * width + slots + slots + slots + j) := links(j);
    end loop;
    for j in 0 .. heads * slots - 1 loop
      result(outputs + neurons + slots * width + slots + slots + slots + slots * slots + j) := reads(j);
    end loop;
    return result;
  end Evaluate_Frame;
end accelerator_top;
