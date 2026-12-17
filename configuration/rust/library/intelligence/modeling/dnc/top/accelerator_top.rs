///////////////////////////////////////////////////////////////////////////////////
//                                            __ _      _     _                  //
//                                           / _(_)    | |   | |                 //
//                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 //
//               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 //
//              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 //
//               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 //
//                  | |                                                          //
//                  |_|                                                          //
//                                                                               //
//                                                                               //
//              PU-DNC                                                           //
//              Numerical accelerator model                                      //
//                                                                               //
///////////////////////////////////////////////////////////////////////////////////

///////////////////////////////////////////////////////////////////////////////////
//                                                                               //
// Copyright (c) 2020-2024 by the author(s)                                      //
//                                                                               //
// Permission is hereby granted, free of charge, to any person obtaining a copy  //
// of this software and associated documentation files (the "Software"), to deal //
// in the Software without restriction, including without limitation the rights  //
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     //
// copies of the Software, and to permit persons to whom the Software is         //
// furnished to do so, subject to the following conditions:                      //
//                                                                               //
// The above copyright notice and this permission notice shall be included in    //
// all copies or substantial portions of the Software.                           //
//                                                                               //
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    //
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      //
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   //
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        //
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, //
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     //
// THE SOFTWARE.                                                                 //
//                                                                               //
// ============================================================================= //
// Author(s):                                                                    //
//   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           //
//                                                                               //
///////////////////////////////////////////////////////////////////////////////////

// Read external memory and project controller output.
// keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
pub fn accelerator_top(
  h: usize,
  n: usize,
  m: usize,
  p: usize,
  d: usize,
  keys: &[f64],
  memory: &[f64],
  projection: &[f64],
  direct: &[f64],
  hidden: &[f64],
) -> Vec<f64> {
  assert!(
    !(h == 0
      || n == 0
      || m == 0
      || p == 0
      || d == 0
      || keys.len() != h * n
      || memory.len() != m * n
      || projection.len() != p * h * n
      || direct.len() != p * d
      || hidden.len() != d),
    "Invalid top dimensions"
  );
  let mut reads = vec![0.0_f64; h * n];
  let mut scores = vec![0.0_f64; m];
  let mut result = vec![0.0_f64; p];
  let mut peak: f64;
  let mut total: f64;
  let mut dot: f64;
  for i in 0..h {
    for j in 0..m {
      dot = 0.0;
      for k in 0..n {
        dot = dot + (keys[i * n + k] * memory[j * n + k]);
      }
      scores[j] = dot / (n as f64).sqrt();
    }
    peak = scores[0];
    for j in 0..m {
      if scores[j] > peak {
        peak = scores[j];
      }
    }
    total = 0.0;
    for j in 0..m {
      scores[j] = (scores[j] - peak).exp();
      total = total + scores[j];
    }
    for j in 0..m {
      for k in 0..n {
        reads[i * n + k] = reads[i * n + k] + ((scores[j] / total) * memory[j * n + k]);
      }
    }
  }
  for i in 0..p {
    for j in 0..h {
      for k in 0..n {
        result[i] = result[i] + (projection[(i * h + j) * n + k] * reads[j * n + k]);
      }
    }
    for j in 0..d {
      result[i] = result[i] + (direct[i * d + j] * hidden[j]);
    }
  }
  result
}

// PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
// Inputs follow W, K, U, V, D, B, X, P, Q. Return Y followed by the next state.
// State order: hidden, memory, usage, write weights, precedence, links, read weights.
// Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
// weights[inputs * neurons], keys[heads * neurons * width], recurrent[neurons * neurons],
// projection[neurons * (3 * width + 3)], decoder[heads * neurons * (width + 5)],
// bias[neurons], data[inputs], readout[heads * outputs * width], direct[outputs * neurons],
// previous[neurons + slots * width + slots + slots + slots + slots * slots + heads * slots] ->
// result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads *
// slots].
pub fn accelerator_top_frame(inputs: usize, outputs: usize, slots: usize, width: usize,
    neurons: usize, heads: usize, weights: &[f64], keys: &[f64], recurrent: &[f64],
    projection: &[f64], decoder: &[f64], bias: &[f64], data: &[f64], readout: &[f64],
    direct: &[f64], previous: &[f64]) -> Vec<f64> {
  assert!(!(inputs > 15 || inputs == 0 || outputs > 15 || outputs == 0 || slots > 15 || slots == 0 ||
      width > 15 || width == 0 || neurons > 15 || neurons == 0 || heads > 15 || heads == 0 ||
      weights.len() != inputs * neurons || keys.len() != heads * neurons * width ||
      recurrent.len() != neurons * neurons || projection.len() != neurons * (3 * width + 3) ||
      decoder.len() != heads * neurons * (width + 5) || bias.len() != neurons ||
      data.len() != inputs || readout.len() != heads * outputs * width ||
      direct.len() != outputs * neurons ||
      previous.len() != neurons + slots * width + slots + slots + slots + slots * slots + heads * slots), "Invalid frame dimensions");
  let mut scores = vec![0.0; slots];
  let mut out_reads = vec![0.0; heads * width];
  let mut read_keys = vec![0.0; heads * width];
  let mut read_strength = vec![0.0; heads];
  let mut free_gate = vec![0.0; heads];
  let mut modes = vec![0.0; heads * 3];
  let mut write_key = vec![0.0; width];
  let mut write_strength = vec![0.0; 1];
  let mut erase = vec![0.0; width];
  let mut value = vec![0.0; width];
  let mut gates = vec![0.0; 2];
  let mut xi = vec![0.0; 3 * width + 3];
  let mut rho = vec![0.0; heads * (width + 5)];
  let mut memory = vec![0.0; slots * width];
  let mut usage = vec![0.0; slots];
  let mut writes = vec![0.0; slots];
  let mut precedence = vec![0.0; slots];
  let mut links = vec![0.0; slots * slots];
  let mut reads = vec![0.0; heads * slots];
  let mut next_read = vec![0.0; slots];
  let mut hidden = vec![0.0; neurons];
  let mut result = vec![0.0; outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots];
  // Decode the previous hidden vector before modifying any recurrent state.
  for s in 0..3 * width + 3 {
    let mut xi_sum = 0.0;
    for l in 0..neurons {
      xi_sum = xi_sum + projection[l * (3 * width + 3) + s] * previous[l];
    }
    xi[s] = xi_sum;
  }
  for i in 0..heads {
    for t in 0..width + 5 {
      let mut rho_sum = 0.0;
      for l in 0..neurons {
        rho_sum = rho_sum + decoder[(i * neurons + l) * (width + 5) + t] * previous[l];
      }
      rho[i * (width + 5) + t] = rho_sum;
    }
    let mut mode_peak = rho[i * (width + 5)];
    for t in 0..3 {
      if mode_peak < rho[i * (width + 5) + t] {
        mode_peak = rho[i * (width + 5) + t];
      }
    }
    let mut mode_sum = 0.0;
    for t in 0..3 {
      modes[i * 3 + t] = f64::exp(rho[i * (width + 5) + t] - mode_peak);
      mode_sum = mode_sum + modes[i * 3 + t];
    }
    for t in 0..3 {
      modes[i * 3 + t] = modes[i * 3 + t] / mode_sum;
    }
    let free_input = rho[i * (width + 5) + 3];
    let free_decay = f64::exp(-f64::abs(free_input));
    free_gate[i] = 1.0 / (1.0 + free_decay);
    if free_input < 0.0 {
      free_gate[i] = free_decay / (1.0 + free_decay);
    }
    let raw_read = rho[i * (width + 5) + 4];
    read_strength[i] = 1.0 + f64::ln(1.0 + f64::exp(-f64::abs(raw_read)));
    if raw_read > 0.0 {
      read_strength[i] = read_strength[i] + raw_read;
    }
    for k in 0..width {
      read_keys[i * width + k] = rho[i * (width + 5) + k + 5];
    }
  }
  for t in 0..2 {
    let gate_input = xi[t];
    let decay = f64::exp(-f64::abs(gate_input));
    gates[t] = 1.0 / (1.0 + decay);
    if gate_input < 0.0 {
      gates[t] = decay / (1.0 + decay);
    }
  }
  let raw_strength = xi[2 * width + 2];
  write_strength[0] = 1.0 + f64::ln(1.0 + f64::exp(-f64::abs(raw_strength)));
  if raw_strength > 0.0 {
    write_strength[0] = write_strength[0] + raw_strength;
  }
  for k in 0..width {
    value[k] = xi[2 + k];
    write_key[k] = xi[2 * width + 3 + k];
    let erase_input = xi[width + 2 + k];
    let erase_decay = f64::exp(-f64::abs(erase_input));
    erase[k] = 1.0 / (1.0 + erase_decay);
    if erase_input < 0.0 {
      erase[k] = erase_decay / (1.0 + erase_decay);
    }
  }
  for j in 0..slots * width {
    memory[j] = previous[neurons + j];
  }
  for j in 0..slots {
    usage[j] = previous[neurons + slots * width + j];
  }
  for j in 0..slots {
    writes[j] = previous[neurons + slots * width + slots + j];
  }
  for j in 0..slots {
    precedence[j] = previous[neurons + slots * width + slots + slots + j];
  }
  for j in 0..slots * slots {
    links[j] = previous[neurons + slots * width + slots + slots + slots + j];
  }
  for j in 0..heads * slots {
    reads[j] = previous[neurons + slots * width + slots + slots + slots + slots * slots + j];
  }
  // Retention uses the old reads and write weights. Preserve order on equal usages.
  for j in 0..slots {
    let mut retention = 1.0;
    for i in 0..heads {
      retention = retention * (1.0 - free_gate[i] * reads[i * slots + j]);
    }
    usage[j] = (usage[j] + writes[j] - usage[j] * writes[j]) * retention;
  }
  // Normalize cosine scores with a zero score for a zero-norm key or row.
  for j in 0..slots {
    let mut dot = 0.0;
    let mut key_norm = 0.0;
    let mut row_norm = 0.0;
    for k in 0..width {
      let key_value = write_key[k];
      let cell_value = memory[j * width + k];
      dot = dot + key_value * cell_value;
      key_norm = key_norm + key_value * key_value;
      row_norm = row_norm + cell_value * cell_value;
    }
    let norm = f64::sqrt(key_norm * row_norm);
    scores[j] = 0.0;
    if norm > 0.0 {
      scores[j] = write_strength[0] * (dot / norm);
    }
  }
  let mut peak = scores[0];
  for j in 0..slots {
    if scores[j] > peak {
      peak = scores[j];
    }
  }
  let mut total = 0.0;
  for j in 0..slots {
    scores[j] = f64::exp(scores[j] - peak);
    total = total + scores[j];
  }
  let mut write_total = 0.0;
  for j in 0..slots {
    let mut prefix = 1.0;
    for g in 0..slots {
      if usage[g] < usage[j] || (usage[g] == usage[j] && g < j) {
        prefix = prefix * usage[g];
      }
    }
    let allocation = (1.0 - usage[j]) * prefix;
    writes[j] = gates[0] * (gates[1] * allocation + (1.0 - gates[1]) * (scores[j] / total));
    write_total = write_total + writes[j];
    for k in 0..width {
      memory[j * width + k] = memory[j * width + k] * (1.0 - writes[j] * erase[k]) + writes[j] * value[k];
    }
  }
  // Advance temporal links before committing the new precedence vector.
  for j in 0..slots {
    for g in 0..slots {
      if j == g {
        links[j * slots + g] = 0.0;
      }
      if j != g {
        links[j * slots + g] = (1.0 - writes[j] - writes[g]) * links[j * slots + g] + writes[j] * precedence[g];
      }
    }
  }
  for j in 0..slots {
    precedence[j] = (1.0 - write_total) * precedence[j] + writes[j];
  }
  // Traverse both link directions with the old head weights.
  for i in 0..heads {
    for j in 0..slots {
      let mut read_dot = 0.0;
      let mut read_key_norm = 0.0;
      let mut read_row_norm = 0.0;
      for k in 0..width {
        let read_key_value = read_keys[i * width + k];
        let read_cell_value = memory[j * width + k];
        read_dot = read_dot + read_key_value * read_cell_value;
        read_key_norm = read_key_norm + read_key_value * read_key_value;
        read_row_norm = read_row_norm + read_cell_value * read_cell_value;
      }
      let read_norm = f64::sqrt(read_key_norm * read_row_norm);
      scores[j] = 0.0;
      if read_norm > 0.0 {
        scores[j] = read_strength[i] * (read_dot / read_norm);
      }
    }
    let mut read_peak = scores[0];
    for j in 0..slots {
      if scores[j] > read_peak {
        read_peak = scores[j];
      }
    }
    let mut read_total = 0.0;
    for j in 0..slots {
      scores[j] = f64::exp(scores[j] - read_peak);
      read_total = read_total + scores[j];
    }
    for j in 0..slots {
      let mut forward = 0.0;
      let mut backward = 0.0;
      for g in 0..slots {
        forward = forward + links[j * slots + g] * reads[i * slots + g];
        backward = backward + links[g * slots + j] * reads[i * slots + g];
      }
      next_read[j] = modes[i * 3] * backward + modes[i * 3 + 1] * (scores[j] / read_total) + modes[i * 3 + 2] * forward;
    }
    for j in 0..slots {
      reads[i * slots + j] = next_read[j];
    }
    for k in 0..width {
      let mut read_sum = 0.0;
      for j in 0..slots {
        read_sum = read_sum + next_read[j] * memory[j * width + k];
      }
      out_reads[i * width + k] = read_sum;
    }
  }
  // Evaluate W, K, D, V and U in the same order as the controller.
  for l in 0..neurons {
    let mut activation = bias[l];
    for x in 0..inputs {
      activation = activation + weights[x * neurons + l] * data[x];
    }
    for i in 0..heads {
      for k in 0..width {
        activation = activation + keys[(i * neurons + l) * width + k] * out_reads[i * width + k];
      }
    }
    for i in 0..heads {
      for t in 0..width + 5 {
        activation = activation + decoder[(i * neurons + l) * (width + 5) + t] * rho[i * (width + 5) + t];
      }
    }
    for s in 0..3 * width + 3 {
      activation = activation + projection[l * (3 * width + 3) + s] * xi[s];
    }
    for t in 0..neurons {
      activation = activation + recurrent[l * neurons + t] * previous[t];
    }
    let hidden_input = activation;
    let hidden_decay = f64::exp(-f64::abs(hidden_input));
    hidden[l] = 1.0 / (1.0 + hidden_decay);
    if hidden_input < 0.0 {
      hidden[l] = hidden_decay / (1.0 + hidden_decay);
    }
  }
  for y in 0..outputs {
    let mut projected = 0.0;
    for i in 0..heads {
      for k in 0..width {
        projected = projected + readout[(i * outputs + y) * width + k] * out_reads[i * width + k];
      }
    }
    for l in 0..neurons {
      projected = projected + direct[y * neurons + l] * hidden[l];
    }
    result[y] = projected;
  }
  // Append the complete next state so independent instances never share storage.
  for j in 0..neurons {
    result[outputs + j] = hidden[j];
  }
  for j in 0..slots * width {
    result[outputs + neurons + j] = memory[j];
  }
  for j in 0..slots {
    result[outputs + neurons + slots * width + j] = usage[j];
  }
  for j in 0..slots {
    result[outputs + neurons + slots * width + slots + j] = writes[j];
  }
  for j in 0..slots {
    result[outputs + neurons + slots * width + slots + slots + j] = precedence[j];
  }
  for j in 0..slots * slots {
    result[outputs + neurons + slots * width + slots + slots + slots + j] = links[j];
  }
  for j in 0..heads * slots {
    result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
  }
  result
}
