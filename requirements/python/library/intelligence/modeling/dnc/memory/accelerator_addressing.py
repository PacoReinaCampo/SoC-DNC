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


def accelerator_addressing(keys, strength, memory, usage, allocation_gate, write_gate):
  """Combine content addressing with usage-based write allocation.
  keys[n], strength, memory[m, n], usage[m], allocation_gate, write_gate -> result[m]."""
  keys = np.asarray(keys, dtype=float)
  if keys.ndim == 2 and 1 in keys.shape:
    keys = keys.reshape(-1)
  if keys.ndim != 1 or not keys.size:
    raise ValueError("Invalid rank or empty keys")
  n = keys.shape[0]
  strength = float(strength)
  memory = np.asarray(memory, dtype=float)
  if memory.ndim != 2 or not memory.size:
    raise ValueError("Invalid rank or empty memory")
  m = memory.shape[0]
  if memory.shape != (m, n):
    raise ValueError("Incompatible memory dimensions")
  usage = np.asarray(usage, dtype=float)
  if usage.ndim == 2 and 1 in usage.shape:
    usage = usage.reshape(-1)
  if usage.ndim != 1 or not usage.size:
    raise ValueError("Invalid rank or empty usage")
  if usage.shape != (m,):
    raise ValueError("Incompatible usage dimensions")
  allocation_gate = float(allocation_gate)
  write_gate = float(write_gate)
  scores = np.zeros((m,))
  lookup = np.zeros((m,))
  order = np.zeros((m,), dtype=int)
  result = np.zeros((m,))
  for i in range(m):
    dot = 0.0
    aa = 0.0
    bb = 0.0
    for j in range(n):
      dot += keys[j] * memory[i, j]
      aa += keys[j] * keys[j]
      bb += memory[i, j] * memory[i, j]
    scores[i] = strength * (dot / math.sqrt(aa * bb)) if aa * bb > 0.0 else 0.0
  peak = scores[0]
  for i in range(m):
    if scores[i] > peak:
      peak = scores[i]
  total = 0.0
  for i in range(m):
    scores[i] = math.exp(scores[i] - peak)
    total += scores[i]
  for i in range(m):
    lookup[i] = scores[i] / total
  for i in range(m):
    position = 0
    for j in range(m):
      if usage[j] < usage[i] or (usage[j] == usage[i] and j < i):
        position += 1
    order[position] = i
  prefix = 1.0
  for i in range(m):
    slot = order[i]
    result[slot] = (1.0 - usage[slot]) * prefix
    prefix *= usage[slot]
  for i in range(m):
    result[i] = write_gate * (allocation_gate * result[i] + (1.0 - allocation_gate) * lookup[i])
  return result

# PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
# Gates are write then allocation. Modes are backward, content, forward.
# Return the head read vectors followed by the next state.
# State order: memory, usage, write weights, precedence, links, read weights.
# Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
# read_keys[heads * width], read_strength[heads], free_gate[heads], modes[heads * 3],
# write_key[width], write_strength[1], erase[width], value[width], gates[2], previous[slots *
# width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
# slots * width + slots + slots + slots + slots * slots + heads * slots].
def accelerator_addressing_frame(slots, width, heads, read_keys, read_strength, free_gate, modes,
    write_key, write_strength, erase, value, gates, previous):
  read_keys = np.asarray(read_keys, dtype=float).reshape(-1)
  read_strength = np.asarray(read_strength, dtype=float).reshape(-1)
  free_gate = np.asarray(free_gate, dtype=float).reshape(-1)
  modes = np.asarray(modes, dtype=float).reshape(-1)
  write_key = np.asarray(write_key, dtype=float).reshape(-1)
  write_strength = np.asarray(write_strength, dtype=float).reshape(-1)
  erase = np.asarray(erase, dtype=float).reshape(-1)
  value = np.asarray(value, dtype=float).reshape(-1)
  gates = np.asarray(gates, dtype=float).reshape(-1)
  previous = np.asarray(previous, dtype=float).reshape(-1)
  if (slots > 15 or slots <= 0 or not isinstance(slots, (int, np.integer)) or width > 15 or
      width <= 0 or not isinstance(width, (int, np.integer)) or heads > 15 or heads <= 0 or
      not isinstance(heads, (int, np.integer)) or read_keys.size != heads * width or
      read_strength.size != heads or free_gate.size != heads or modes.size != heads * 3 or
      write_key.size != width or write_strength.size != 1 or erase.size != width or
      value.size != width or gates.size != 2 or
      previous.size != slots * width + slots + slots + slots + slots * slots + heads * slots):
    raise ValueError("Invalid frame dimensions")
  scores = np.zeros(slots)
  out_reads = np.zeros(heads * width)
  memory = np.zeros(slots * width)
  usage = np.zeros(slots)
  writes = np.zeros(slots)
  precedence = np.zeros(slots)
  links = np.zeros(slots * slots)
  reads = np.zeros(heads * slots)
  next_read = np.zeros(slots)
  result = np.zeros(heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots)
  for j in range(slots * width):
    memory[j] = previous[j]
  for j in range(slots):
    usage[j] = previous[slots * width + j]
  for j in range(slots):
    writes[j] = previous[slots * width + slots + j]
  for j in range(slots):
    precedence[j] = previous[slots * width + slots + slots + j]
  for j in range(slots * slots):
    links[j] = previous[slots * width + slots + slots + slots + j]
  for j in range(heads * slots):
    reads[j] = previous[slots * width + slots + slots + slots + slots * slots + j]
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
  for j in range(heads * width):
    result[j] = out_reads[j]
  # Append the complete next state so independent instances never share storage.
  for j in range(slots * width):
    result[heads * width + j] = memory[j]
  for j in range(slots):
    result[heads * width + slots * width + j] = usage[j]
  for j in range(slots):
    result[heads * width + slots * width + slots + j] = writes[j]
  for j in range(slots):
    result[heads * width + slots * width + slots + slots + j] = precedence[j]
  for j in range(slots * slots):
    result[heads * width + slots * width + slots + slots + slots + j] = links[j]
  for j in range(heads * slots):
    result[heads * width + slots * width + slots + slots + slots + slots * slots + j] = reads[j]
  return result
