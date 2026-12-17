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

#include "../accelerator_controller.hpp"
#include <cmath>
#include <stdexcept>

// Combine content addressing with usage-based write allocation.
// keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
std::vector<double> dnc_modeling_dnc_memory_addressing(std::size_t n, std::size_t m,
                                                      const std::vector<double>& keys, double strength,
                                                      const std::vector<double>& memory,
                                                      const std::vector<double>& usage,
                                                      double allocation_gate, double write_gate) {
  if (n == 0 || m == 0 || keys.size() != n || memory.size() != m * n || usage.size() != m)
    throw std::invalid_argument("Invalid addressing dimensions");
  std::vector<double> scores(m);
  std::vector<double> lookup(m);
  std::vector<std::size_t> order(m);
  std::vector<double> result(m);
  double peak;
  double total;
  double prefix;
  double dot;
  double aa;
  double bb;
  std::size_t position;
  std::size_t slot;
  for (size_t i = 0; i < m; ++i) {
    dot = 0.0;
    aa = 0.0;
    bb = 0.0;
    for (size_t j = 0; j < n; ++j) {
      dot = dot + (keys[j] * memory[i * n + j]);
      aa = aa + (keys[j] * keys[j]);
      bb = bb + (memory[i * n + j] * memory[i * n + j]);
    }
    scores[i] = aa * bb > 0.0 ? strength * (dot / std::sqrt(aa * bb)) : 0.0;
  }
  peak = scores[0];
  for (size_t i = 0; i < m; ++i) {
    if (scores[i] > peak) {
      peak = scores[i];
    }
  }
  total = 0.0;
  for (size_t i = 0; i < m; ++i) {
    scores[i] = std::exp((scores[i] - peak));
    total = total + scores[i];
  }
  for (size_t i = 0; i < m; ++i) {
    lookup[i] = scores[i] / total;
  }
  for (size_t i = 0; i < m; ++i) {
    position = 0;
    for (size_t j = 0; j < m; ++j) {
      if ((usage[j] < usage[i] || (usage[j] == usage[i] && j < i))) {
        position = position + 1;
      }
    }
    order[position] = i;
  }
  prefix = 1.0;
  for (size_t i = 0; i < m; ++i) {
    slot = order[i];
    result[slot] = (1.0 - usage[slot]) * prefix;
    prefix = prefix * usage[slot];
  }
  for (size_t i = 0; i < m; ++i) {
    result[i] = write_gate * ((allocation_gate * result[i]) + ((1.0 - allocation_gate) * lookup[i]));
  }
  return result;
}

// PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
// Gates are write then allocation. Modes are backward, content, forward.
// Return the head read vectors followed by the next state.
// State order: memory, usage, write weights, precedence, links, read weights.
// Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
// readKeys[heads * width], readStrength[heads], freeGate[heads], modes[heads * 3],
// writeKey[width], writeStrength[1], erase[width], value[width], gates[2], previous[slots *
// width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
// slots * width + slots + slots + slots + slots * slots + heads * slots].
std::vector<double> accelerator_addressing_frame(std::size_t slots, std::size_t width,
    std::size_t heads, const std::vector<double>& readKeys,
    const std::vector<double>& readStrength, const std::vector<double>& freeGate,
    const std::vector<double>& modes, const std::vector<double>& writeKey,
    const std::vector<double>& writeStrength, const std::vector<double>& erase,
    const std::vector<double>& value, const std::vector<double>& gates,
    const std::vector<double>& previous) {
  if (slots > 15 || slots == 0 || width > 15 || width == 0 || heads > 15 || heads == 0 ||
      readKeys.size() != heads * width || readStrength.size() != heads || freeGate.size() != heads ||
      modes.size() != heads * 3 || writeKey.size() != width || writeStrength.size() != 1 ||
      erase.size() != width || value.size() != width || gates.size() != 2 ||
      previous.size() != slots * width + slots + slots + slots + slots * slots + heads * slots)
    throw std::invalid_argument("Invalid frame dimensions");
  std::vector<double> scores(slots);
  std::vector<double> outReads(heads * width);
  std::vector<double> memory(slots * width);
  std::vector<double> usage(slots);
  std::vector<double> writes(slots);
  std::vector<double> precedence(slots);
  std::vector<double> links(slots * slots);
  std::vector<double> reads(heads * slots);
  std::vector<double> nextRead(slots);
  std::vector<double> result(heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots);
  for (std::size_t j = 0; j < slots * width; ++j) {
    memory[j] = previous[j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    usage[j] = previous[slots * width + j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    writes[j] = previous[slots * width + slots + j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    precedence[j] = previous[slots * width + slots + slots + j];
  }
  for (std::size_t j = 0; j < slots * slots; ++j) {
    links[j] = previous[slots * width + slots + slots + slots + j];
  }
  for (std::size_t j = 0; j < heads * slots; ++j) {
    reads[j] = previous[slots * width + slots + slots + slots + slots * slots + j];
  }
  // Retention uses the old reads and write weights. Preserve order on equal usages.
  for (std::size_t j = 0; j < slots; ++j) {
    double retention = 1.0;
    for (std::size_t i = 0; i < heads; ++i) {
      retention = retention * (1.0 - freeGate[i] * reads[i * slots + j]);
    }
    usage[j] = (usage[j] + writes[j] - usage[j] * writes[j]) * retention;
  }
  // Normalize cosine scores with a zero score for a zero-norm key or row.
  for (std::size_t j = 0; j < slots; ++j) {
    double dot = 0.0;
    double keyNorm = 0.0;
    double rowNorm = 0.0;
    for (std::size_t k = 0; k < width; ++k) {
      double keyValue = writeKey[k];
      double cellValue = memory[j * width + k];
      dot = dot + keyValue * cellValue;
      keyNorm = keyNorm + keyValue * keyValue;
      rowNorm = rowNorm + cellValue * cellValue;
    }
    double norm = std::sqrt(keyNorm * rowNorm);
    scores[j] = 0.0;
    if (norm > 0.0) {
      scores[j] = writeStrength[0] * (dot / norm);
    }
  }
  double peak = scores[0];
  for (std::size_t j = 0; j < slots; ++j) {
    if (scores[j] > peak) {
      peak = scores[j];
    }
  }
  double total = 0.0;
  for (std::size_t j = 0; j < slots; ++j) {
    scores[j] = std::exp(scores[j] - peak);
    total = total + scores[j];
  }
  double writeTotal = 0.0;
  for (std::size_t j = 0; j < slots; ++j) {
    double prefix = 1.0;
    for (std::size_t g = 0; g < slots; ++g) {
      if (usage[g] < usage[j] || (usage[g] == usage[j] && g < j)) {
        prefix = prefix * usage[g];
      }
    }
    double allocation = (1.0 - usage[j]) * prefix;
    writes[j] = gates[0] * (gates[1] * allocation + (1.0 - gates[1]) * (scores[j] / total));
    writeTotal = writeTotal + writes[j];
    for (std::size_t k = 0; k < width; ++k) {
      memory[j * width + k] = memory[j * width + k] * (1.0 - writes[j] * erase[k]) + writes[j] * value[k];
    }
  }
  // Advance temporal links before committing the new precedence vector.
  for (std::size_t j = 0; j < slots; ++j) {
    for (std::size_t g = 0; g < slots; ++g) {
      if (j == g) {
        links[j * slots + g] = 0.0;
      }
      if (j != g) {
        links[j * slots + g] = (1.0 - writes[j] - writes[g]) * links[j * slots + g] + writes[j] * precedence[g];
      }
    }
  }
  for (std::size_t j = 0; j < slots; ++j) {
    precedence[j] = (1.0 - writeTotal) * precedence[j] + writes[j];
  }
  // Traverse both link directions with the old head weights.
  for (std::size_t i = 0; i < heads; ++i) {
    for (std::size_t j = 0; j < slots; ++j) {
      double readDot = 0.0;
      double readKeyNorm = 0.0;
      double readRowNorm = 0.0;
      for (std::size_t k = 0; k < width; ++k) {
        double readKeyValue = readKeys[i * width + k];
        double readCellValue = memory[j * width + k];
        readDot = readDot + readKeyValue * readCellValue;
        readKeyNorm = readKeyNorm + readKeyValue * readKeyValue;
        readRowNorm = readRowNorm + readCellValue * readCellValue;
      }
      double readNorm = std::sqrt(readKeyNorm * readRowNorm);
      scores[j] = 0.0;
      if (readNorm > 0.0) {
        scores[j] = readStrength[i] * (readDot / readNorm);
      }
    }
    double readPeak = scores[0];
    for (std::size_t j = 0; j < slots; ++j) {
      if (scores[j] > readPeak) {
        readPeak = scores[j];
      }
    }
    double readTotal = 0.0;
    for (std::size_t j = 0; j < slots; ++j) {
      scores[j] = std::exp(scores[j] - readPeak);
      readTotal = readTotal + scores[j];
    }
    for (std::size_t j = 0; j < slots; ++j) {
      double forward = 0.0;
      double backward = 0.0;
      for (std::size_t g = 0; g < slots; ++g) {
        forward = forward + links[j * slots + g] * reads[i * slots + g];
        backward = backward + links[g * slots + j] * reads[i * slots + g];
      }
      nextRead[j] = modes[i * 3] * backward + modes[i * 3 + 1] * (scores[j] / readTotal) + modes[i * 3 + 2] * forward;
    }
    for (std::size_t j = 0; j < slots; ++j) {
      reads[i * slots + j] = nextRead[j];
    }
    for (std::size_t k = 0; k < width; ++k) {
      double readSum = 0.0;
      for (std::size_t j = 0; j < slots; ++j) {
        readSum = readSum + nextRead[j] * memory[j * width + k];
      }
      outReads[i * width + k] = readSum;
    }
  }
  for (std::size_t j = 0; j < heads * width; ++j) {
    result[j] = outReads[j];
  }
  // Append the complete next state so independent instances never share storage.
  for (std::size_t j = 0; j < slots * width; ++j) {
    result[heads * width + j] = memory[j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    result[heads * width + slots * width + j] = usage[j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    result[heads * width + slots * width + slots + j] = writes[j];
  }
  for (std::size_t j = 0; j < slots; ++j) {
    result[heads * width + slots * width + slots + slots + j] = precedence[j];
  }
  for (std::size_t j = 0; j < slots * slots; ++j) {
    result[heads * width + slots * width + slots + slots + slots + j] = links[j];
  }
  for (std::size_t j = 0; j < heads * slots; ++j) {
    result[heads * width + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
  }
  return result;
}
