###################################################################################
##                                            __ _      _     _                  ##
##                                           / _(_)    | |   | |                 ##
##                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 ##
##               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 ##
##              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 ##
##               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 ##
##                  | |                                                          ##
##                  |_|                                                          ##
##                                                                               ##
##                                                                               ##
##              PU-DNC                                                           ##
##              Numerical accelerator model                                      ##
##                                                                               ##
###################################################################################

###################################################################################
##                                                                               ##
## Copyright (c) 2020-2024 by the author(s)                                      ##
##                                                                               ##
## Permission is hereby granted, free of charge, to any person obtaining a copy  ##
## of this software and associated documentation files (the "Software"), to deal ##
## in the Software without restriction, including without limitation the rights  ##
## to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     ##
## copies of the Software, and to permit persons to whom the Software is         ##
## furnished to do so, subject to the following conditions:                      ##
##                                                                               ##
## The above copyright notice and this permission notice shall be included in    ##
## all copies or substantial portions of the Software.                           ##
##                                                                               ##
## THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    ##
## IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      ##
## FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   ##
## AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        ##
## LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, ##
## OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     ##
## THE SOFTWARE.                                                                 ##
##                                                                               ##
## ============================================================================= ##
## Author(s):                                                                    ##
##   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           ##
##                                                                               ##
###################################################################################

import math

import numpy as np


def accelerator_top(keys, memory, projection, direct, hidden):
  """Read external memory and project controller output.
  keys[h, n], memory[m, n], projection[p, h, n], direct[p, d], hidden[d] -> result[p]."""
  keys = np.asarray(keys, dtype=float)
  if keys.ndim != 2 or not keys.size:
    raise ValueError("Invalid rank or empty keys")
  h = keys.shape[0]
  n = keys.shape[1]
  memory = np.asarray(memory, dtype=float)
  if memory.ndim != 2 or not memory.size:
    raise ValueError("Invalid rank or empty memory")
  m = memory.shape[0]
  if memory.shape != (m, n):
    raise ValueError("Incompatible memory dimensions")
  projection = np.asarray(projection, dtype=float)
  if projection.ndim != 3 or not projection.size:
    raise ValueError("Invalid rank or empty projection")
  p = projection.shape[0]
  if projection.shape != (p, h, n):
    raise ValueError("Incompatible projection dimensions")
  direct = np.asarray(direct, dtype=float)
  if direct.ndim != 2 or not direct.size:
    raise ValueError("Invalid rank or empty direct")
  d = direct.shape[1]
  if direct.shape != (p, d):
    raise ValueError("Incompatible direct dimensions")
  hidden = np.asarray(hidden, dtype=float)
  if hidden.ndim == 2 and 1 in hidden.shape:
    hidden = hidden.reshape(-1)
  if hidden.ndim != 1 or not hidden.size:
    raise ValueError("Invalid rank or empty hidden")
  if hidden.shape != (d,):
    raise ValueError("Incompatible hidden dimensions")
  reads = np.zeros((h, n))
  scores = np.zeros((m,))
  result = np.zeros((p,))
  for i in range(h):
    for j in range(m):
      dot = 0.0
      for k in range(n):
        dot += keys[i, k] * memory[j, k]
      scores[j] = dot / math.sqrt(float(n))
    peak = scores[0]
    for j in range(m):
      if scores[j] > peak:
        peak = scores[j]
    total = 0.0
    for j in range(m):
      scores[j] = math.exp(scores[j] - peak)
      total += scores[j]
    for j in range(m):
      for k in range(n):
        reads[i, k] += scores[j] / total * memory[j, k]
  for i in range(p):
    for j in range(h):
      for k in range(n):
        result[i] += projection[i, j, k] * reads[j, k]
    for j in range(d):
      result[i] += direct[i, j] * hidden[j]
  return result

# PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
# Inputs follow W, K, U, V, D, B, X, P, Q. Return Y followed by the next state.
# State order: hidden, memory, usage, write weights, precedence, links, read weights.
# Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
# weights[inputs * neurons], keys[heads * neurons * width], recurrent[neurons * neurons],
# projection[neurons * (3 * width + 3)], decoder[heads * neurons * (width + 5)],
# bias[neurons], data[inputs], readout[heads * outputs * width], direct[outputs * neurons],
# previous[neurons + slots * width + slots + slots + slots + slots * slots + heads * slots] ->
# result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads *
# slots].
def accelerator_top_frame(inputs, outputs, slots, width, neurons, heads, weights, keys, recurrent,
    projection, decoder, bias, data, readout, direct, previous):
  weights = np.asarray(weights, dtype=float).reshape(-1)
  keys = np.asarray(keys, dtype=float).reshape(-1)
  recurrent = np.asarray(recurrent, dtype=float).reshape(-1)
  projection = np.asarray(projection, dtype=float).reshape(-1)
  decoder = np.asarray(decoder, dtype=float).reshape(-1)
  bias = np.asarray(bias, dtype=float).reshape(-1)
  data = np.asarray(data, dtype=float).reshape(-1)
  readout = np.asarray(readout, dtype=float).reshape(-1)
  direct = np.asarray(direct, dtype=float).reshape(-1)
  previous = np.asarray(previous, dtype=float).reshape(-1)
  if (inputs > 15 or inputs <= 0 or not isinstance(inputs, (int, np.integer)) or outputs > 15 or
      outputs <= 0 or not isinstance(outputs, (int, np.integer)) or slots > 15 or slots <= 0 or
      not isinstance(slots, (int, np.integer)) or width > 15 or width <= 0 or
      not isinstance(width, (int, np.integer)) or neurons > 15 or neurons <= 0 or
      not isinstance(neurons, (int, np.integer)) or heads > 15 or heads <= 0 or
      not isinstance(heads, (int, np.integer)) or weights.size != inputs * neurons or
      keys.size != heads * neurons * width or recurrent.size != neurons * neurons or
      projection.size != neurons * (3 * width + 3) or decoder.size != heads * neurons * (width + 5) or
      bias.size != neurons or data.size != inputs or readout.size != heads * outputs * width or
      direct.size != outputs * neurons or
      previous.size != neurons + slots * width + slots + slots + slots + slots * slots + heads * slots):
    raise ValueError("Invalid frame dimensions")
  scores = np.zeros(slots)
  out_reads = np.zeros(heads * width)
  read_keys = np.zeros(heads * width)
  read_strength = np.zeros(heads)
  free_gate = np.zeros(heads)
  modes = np.zeros(heads * 3)
  write_key = np.zeros(width)
  write_strength = np.zeros(1)
  erase = np.zeros(width)
  value = np.zeros(width)
  gates = np.zeros(2)
  xi = np.zeros(3 * width + 3)
  rho = np.zeros(heads * (width + 5))
  memory = np.zeros(slots * width)
  usage = np.zeros(slots)
  writes = np.zeros(slots)
  precedence = np.zeros(slots)
  links = np.zeros(slots * slots)
  reads = np.zeros(heads * slots)
  next_read = np.zeros(slots)
  hidden = np.zeros(neurons)
  result = np.zeros(outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots)
  # Decode the previous hidden vector before modifying any recurrent state.
  for s in range(3 * width + 3):
    xi_sum = 0.0
    for l in range(neurons):
      xi_sum = xi_sum + projection[l * (3 * width + 3) + s] * previous[l]
    xi[s] = xi_sum
  for i in range(heads):
    for t in range(width + 5):
      rho_sum = 0.0
      for l in range(neurons):
        rho_sum = rho_sum + decoder[(i * neurons + l) * (width + 5) + t] * previous[l]
      rho[i * (width + 5) + t] = rho_sum
    mode_peak = rho[i * (width + 5)]
    for t in range(3):
      if mode_peak < rho[i * (width + 5) + t]:
        mode_peak = rho[i * (width + 5) + t]
    mode_sum = 0.0
    for t in range(3):
      modes[i * 3 + t] = math.exp(rho[i * (width + 5) + t] - mode_peak)
      mode_sum = mode_sum + modes[i * 3 + t]
    for t in range(3):
      modes[i * 3 + t] = modes[i * 3 + t] / mode_sum
    free_input = rho[i * (width + 5) + 3]
    free_decay = math.exp(-abs(free_input))
    free_gate[i] = 1.0 / (1.0 + free_decay)
    if free_input < 0.0:
      free_gate[i] = free_decay / (1.0 + free_decay)
    raw_read = rho[i * (width + 5) + 4]
    read_strength[i] = 1.0 + math.log(1.0 + math.exp(-abs(raw_read)))
    if raw_read > 0.0:
      read_strength[i] = read_strength[i] + raw_read
    for k in range(width):
      read_keys[i * width + k] = rho[i * (width + 5) + k + 5]
  for t in range(2):
    gate_input = xi[t]
    decay = math.exp(-abs(gate_input))
    gates[t] = 1.0 / (1.0 + decay)
    if gate_input < 0.0:
      gates[t] = decay / (1.0 + decay)
  raw_strength = xi[2 * width + 2]
  write_strength[0] = 1.0 + math.log(1.0 + math.exp(-abs(raw_strength)))
  if raw_strength > 0.0:
    write_strength[0] = write_strength[0] + raw_strength
  for k in range(width):
    value[k] = xi[2 + k]
    write_key[k] = xi[2 * width + 3 + k]
    erase_input = xi[width + 2 + k]
    erase_decay = math.exp(-abs(erase_input))
    erase[k] = 1.0 / (1.0 + erase_decay)
    if erase_input < 0.0:
      erase[k] = erase_decay / (1.0 + erase_decay)
  for j in range(slots * width):
    memory[j] = previous[neurons + j]
  for j in range(slots):
    usage[j] = previous[neurons + slots * width + j]
  for j in range(slots):
    writes[j] = previous[neurons + slots * width + slots + j]
  for j in range(slots):
    precedence[j] = previous[neurons + slots * width + slots + slots + j]
  for j in range(slots * slots):
    links[j] = previous[neurons + slots * width + slots + slots + slots + j]
  for j in range(heads * slots):
    reads[j] = previous[neurons + slots * width + slots + slots + slots + slots * slots + j]
  # Retention uses the old reads and write weights. Preserve order on equal usages.
  for j in range(slots):
    retention = 1.0
    for i in range(heads):
      retention = retention * (1.0 - free_gate[i] * reads[i * slots + j])
    usage[j] = (usage[j] + writes[j] - usage[j] * writes[j]) * retention
  # Normalize cosine scores with a zero score for a zero-norm key or row.
  for j in range(slots):
    dot = 0.0
    key_norm = 0.0
    row_norm = 0.0
    for k in range(width):
      key_value = write_key[k]
      cell_value = memory[j * width + k]
      dot = dot + key_value * cell_value
      key_norm = key_norm + key_value * key_value
      row_norm = row_norm + cell_value * cell_value
    norm = math.sqrt(key_norm * row_norm)
    scores[j] = 0.0
    if norm > 0.0:
      scores[j] = write_strength[0] * (dot / norm)
  peak = scores[0]
  for j in range(slots):
    if scores[j] > peak:
      peak = scores[j]
  total = 0.0
  for j in range(slots):
    scores[j] = math.exp(scores[j] - peak)
    total = total + scores[j]
  write_total = 0.0
  for j in range(slots):
    prefix = 1.0
    for g in range(slots):
      if usage[g] < usage[j] or (usage[g] == usage[j] and g < j):
        prefix = prefix * usage[g]
    allocation = (1.0 - usage[j]) * prefix
    writes[j] = gates[0] * (gates[1] * allocation + (1.0 - gates[1]) * (scores[j] / total))
    write_total = write_total + writes[j]
    for k in range(width):
      memory[j * width + k] = memory[j * width + k] * (1.0 - writes[j] * erase[k]) + writes[j] * value[k]
  # Advance temporal links before committing the new precedence vector.
  for j in range(slots):
    for g in range(slots):
      if j == g:
        links[j * slots + g] = 0.0
      if j != g:
        links[j * slots + g] = (1.0 - writes[j] - writes[g]) * links[j * slots + g] + writes[j] * precedence[g]
  for j in range(slots):
    precedence[j] = (1.0 - write_total) * precedence[j] + writes[j]
  # Traverse both link directions with the old head weights.
  for i in range(heads):
    for j in range(slots):
      read_dot = 0.0
      read_key_norm = 0.0
      read_row_norm = 0.0
      for k in range(width):
        read_key_value = read_keys[i * width + k]
        read_cell_value = memory[j * width + k]
        read_dot = read_dot + read_key_value * read_cell_value
        read_key_norm = read_key_norm + read_key_value * read_key_value
        read_row_norm = read_row_norm + read_cell_value * read_cell_value
      read_norm = math.sqrt(read_key_norm * read_row_norm)
      scores[j] = 0.0
      if read_norm > 0.0:
        scores[j] = read_strength[i] * (read_dot / read_norm)
    read_peak = scores[0]
    for j in range(slots):
      if scores[j] > read_peak:
        read_peak = scores[j]
    read_total = 0.0
    for j in range(slots):
      scores[j] = math.exp(scores[j] - read_peak)
      read_total = read_total + scores[j]
    for j in range(slots):
      forward = 0.0
      backward = 0.0
      for g in range(slots):
        forward = forward + links[j * slots + g] * reads[i * slots + g]
        backward = backward + links[g * slots + j] * reads[i * slots + g]
      next_read[j] = modes[i * 3] * backward + modes[i * 3 + 1] * (scores[j] / read_total) + modes[i * 3 + 2] * forward
    for j in range(slots):
      reads[i * slots + j] = next_read[j]
    for k in range(width):
      read_sum = 0.0
      for j in range(slots):
        read_sum = read_sum + next_read[j] * memory[j * width + k]
      out_reads[i * width + k] = read_sum
  # Evaluate W, K, D, V and U in the same order as the controller.
  for l in range(neurons):
    activation = bias[l]
    for x in range(inputs):
      activation = activation + weights[x * neurons + l] * data[x]
    for i in range(heads):
      for k in range(width):
        activation = activation + keys[(i * neurons + l) * width + k] * out_reads[i * width + k]
    for i in range(heads):
      for t in range(width + 5):
        activation = activation + decoder[(i * neurons + l) * (width + 5) + t] * rho[i * (width + 5) + t]
    for s in range(3 * width + 3):
      activation = activation + projection[l * (3 * width + 3) + s] * xi[s]
    for t in range(neurons):
      activation = activation + recurrent[l * neurons + t] * previous[t]
    hidden_input = activation
    hidden_decay = math.exp(-abs(hidden_input))
    hidden[l] = 1.0 / (1.0 + hidden_decay)
    if hidden_input < 0.0:
      hidden[l] = hidden_decay / (1.0 + hidden_decay)
  for y in range(outputs):
    projected = 0.0
    for i in range(heads):
      for k in range(width):
        projected = projected + readout[(i * outputs + y) * width + k] * out_reads[i * width + k]
    for l in range(neurons):
      projected = projected + direct[y * neurons + l] * hidden[l]
    result[y] = projected
  # Append the complete next state so independent instances never share storage.
  for j in range(neurons):
    result[outputs + j] = hidden[j]
  for j in range(slots * width):
    result[outputs + neurons + j] = memory[j]
  for j in range(slots):
    result[outputs + neurons + slots * width + j] = usage[j]
  for j in range(slots):
    result[outputs + neurons + slots * width + slots + j] = writes[j]
  for j in range(slots):
    result[outputs + neurons + slots * width + slots + slots + j] = precedence[j]
  for j in range(slots * slots):
    result[outputs + neurons + slots * width + slots + slots + slots + j] = links[j]
  for j in range(heads * slots):
    result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + j] = reads[j]
  return result
