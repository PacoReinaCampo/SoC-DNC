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

// Combine content addressing with usage-based write allocation.
// keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
pub fn accelerator_addressing(
  n: usize,
  m: usize,
  keys: &[f64],
  strength: f64,
  memory: &[f64],
  usage: &[f64],
  allocation_gate: f64,
  write_gate: f64,
) -> Vec<f64> {
  assert!(
    !(n == 0 || m == 0 || keys.len() != n || memory.len() != m * n || usage.len() != m),
    "Invalid addressing dimensions"
  );
  let mut scores = vec![0.0_f64; m];
  let mut lookup = vec![0.0_f64; m];
  let mut order = vec![0usize; m];
  let mut result = vec![0.0_f64; m];
  let mut peak: f64;
  let mut total: f64;
  let mut prefix: f64;
  let mut dot: f64;
  let mut aa: f64;
  let mut bb: f64;
  let mut position: usize;
  let mut slot: usize;
  for i in 0..m {
    dot = 0.0;
    aa = 0.0;
    bb = 0.0;
    for j in 0..n {
      dot = dot + (keys[j] * memory[i * n + j]);
      aa = aa + (keys[j] * keys[j]);
      bb = bb + (memory[i * n + j] * memory[i * n + j]);
    }
    scores[i] = if aa * bb > 0.0 { strength * (dot / (aa * bb).sqrt()) } else { 0.0 };
  }
  peak = scores[0];
  for i in 0..m {
    if scores[i] > peak {
      peak = scores[i];
    }
  }
  total = 0.0;
  for i in 0..m {
    scores[i] = (scores[i] - peak).exp();
    total = total + scores[i];
  }
  for i in 0..m {
    lookup[i] = scores[i] / total;
  }
  for i in 0..m {
    position = 0;
    for j in 0..m {
      if usage[j] < usage[i] || (usage[j] == usage[i] && j < i) {
        position = position + 1;
      }
    }
    order[position] = i;
  }
  prefix = 1.0;
  for i in 0..m {
    slot = order[i];
    result[slot] = (1.0 - usage[slot]) * prefix;
    prefix = prefix * usage[slot];
  }
  for i in 0..m {
    result[i] = write_gate * ((allocation_gate * result[i]) + ((1.0 - allocation_gate) * lookup[i]));
  }
  result
}

// PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
// Gates are write then allocation. Modes are backward, content, forward.
// Return the head read vectors followed by the next state.
// State order: memory, usage, write weights, precedence, links, read weights.
// Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
// read_keys[heads * width], read_strength[heads], free_gate[heads], modes[heads * 3],
// write_key[width], write_strength[1], erase[width], value[width], gates[2], previous[slots *
// width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
// slots * width + slots + slots + slots + slots * slots + heads * slots].
pub fn accelerator_addressing_frame(slots: usize, width: usize, heads: usize, read_keys: &[f64],
    read_strength: &[f64], free_gate: &[f64], modes: &[f64], write_key: &[f64], write_strength: &[f64],
    erase: &[f64], value: &[f64], gates: &[f64], previous: &[f64]) -> Vec<f64> {
  assert!(!(slots > 15 || slots == 0 || width > 15 || width == 0 || heads > 15 || heads == 0 ||
      read_keys.len() != heads * width || read_strength.len() != heads || free_gate.len() != heads ||
      modes.len() != heads * 3 || write_key.len() != width || write_strength.len() != 1 ||
      erase.len() != width || value.len() != width || gates.len() != 2 ||
      previous.len() != slots * width + slots + slots + slots + slots * slots + heads * slots), "Invalid frame dimensions");
  let mut scores = vec![0.0; slots];
  let mut out_reads = vec![0.0; heads * width];
  let mut memory = vec![0.0; slots * width];
  let mut usage = vec![0.0; slots];
  let mut writes = vec![0.0; slots];
  let mut precedence = vec![0.0; slots];
  let mut links = vec![0.0; slots * slots];
  let mut reads = vec![0.0; heads * slots];
  let mut next_read = vec![0.0; slots];
  let mut result = vec![0.0; heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots];
  for j in 0..slots * width {
    memory[j] = previous[j];
  }
  for j in 0..slots {
    usage[j] = previous[slots * width + j];
  }
  for j in 0..slots {
    writes[j] = previous[slots * width + slots + j];
  }
  for j in 0..slots {
    precedence[j] = previous[slots * width + slots + slots + j];
  }
  for j in 0..slots * slots {
    links[j] = previous[slots * width + slots + slots + slots + j];
  }
  for j in 0..heads * slots {
    reads[j] = previous[slots * width + slots + slots + slots + slots * slots + j];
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
  for j in 0..heads * width {
    result[j] = out_reads[j];
  }
  // Append the complete next state so independent instances never share storage.
  for j in 0..slots * width {
    result[heads * width + j] = memory[j];
  }
  for j in 0..slots {
    result[heads * width + slots * width + j] = usage[j];
  }
  for j in 0..slots {
    result[heads * width + slots * width + slots + j] = writes[j];
  }
  for j in 0..slots {
    result[heads * width + slots * width + slots + slots + j] = precedence[j];
  }
  for j in 0..slots * slots {
    result[heads * width + slots * width + slots + slots + slots + j] = links[j];
  }
  for j in 0..heads * slots {
    result[heads * width + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
  }
  result
}
