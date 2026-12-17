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

#include "accelerator_top.h"
#include <math.h>

// Read external memory and project controller output.
// keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
bool dnc_modeling_dnc_top_top(size_t h, size_t n, size_t m, size_t p, size_t d, const double *keys,
                             const double *memory, const double *projection, const double *direct,
                             const double *hidden, double *result) {
  if (h == 0 || n == 0 || m == 0 || p == 0 || d == 0 || !keys || !memory || !projection || !direct ||
      !hidden || !result)
    return false;
  for (size_t idx = 0; idx < p; ++idx) result[idx] = 0.0;
  double reads[h * n];
  double scores[m];
  double peak;
  double total;
  double dot;
  for (size_t i = 0; i < h; ++i) {
    for (size_t j = 0; j < m; ++j) {
      dot = 0.0;
      for (size_t k = 0; k < n; ++k) {
        dot = dot + (keys[i * n + k] * memory[j * n + k]);
      }
      scores[j] = dot / sqrt((double)n);
    }
    peak = scores[0];
    for (size_t j = 0; j < m; ++j) {
      if (scores[j] > peak) {
        peak = scores[j];
      }
    }
    total = 0.0;
    for (size_t j = 0; j < m; ++j) {
      scores[j] = exp((scores[j] - peak));
      total = total + scores[j];
    }
    for (size_t j = 0; j < m; ++j) {
      for (size_t k = 0; k < n; ++k) {
        reads[i * n + k] = reads[i * n + k] + ((scores[j] / total) * memory[j * n + k]);
      }
    }
  }
  for (size_t i = 0; i < p; ++i) {
    for (size_t j = 0; j < h; ++j) {
      for (size_t k = 0; k < n; ++k) {
        result[i] = result[i] + (projection[(i * h + j) * n + k] * reads[j * n + k]);
      }
    }
    for (size_t j = 0; j < d; ++j) {
      result[i] = result[i] + (direct[i * d + j] * hidden[j]);
    }
  }
  return true;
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
bool accelerator_top_frame(size_t inputs, size_t outputs, size_t slots, size_t width,
    size_t neurons, size_t heads, const double *weights, const double *keys,
    const double *recurrent, const double *projection, const double *decoder, const double *bias,
    const double *data, const double *readout, const double *direct, const double *previous, double *result) {
  if (inputs > 15 || inputs == 0 || outputs > 15 || outputs == 0 || slots > 15 || slots == 0 ||
      width > 15 || width == 0 || neurons > 15 || neurons == 0 || heads > 15 || heads == 0 ||
      !weights || !keys || !recurrent || !projection || !decoder || !bias || !data || !readout ||
      !direct || !previous || !result)
    return false;
  double scores[slots];
  double outReads[heads * width];
  double readKeys[heads * width];
  double readStrength[heads];
  double freeGate[heads];
  double modes[heads * 3];
  double writeKey[width];
  double writeStrength[1];
  double erase[width];
  double value[width];
  double gates[2];
  double xi[3 * width + 3];
  double rho[heads * (width + 5)];
  double memory[slots * width];
  double usage[slots];
  double writes[slots];
  double precedence[slots];
  double links[slots * slots];
  double reads[heads * slots];
  double nextRead[slots];
  double hidden[neurons];
  // Decode the previous hidden vector before modifying any recurrent state.
  for (size_t s = 0; s < 3 * width + 3; ++s) {
    double xiSum = 0.0;
    for (size_t l = 0; l < neurons; ++l) {
      xiSum = xiSum + projection[l * (3 * width + 3) + s] * previous[l];
    }
    xi[s] = xiSum;
  }
  for (size_t i = 0; i < heads; ++i) {
    for (size_t t = 0; t < width + 5; ++t) {
      double rhoSum = 0.0;
      for (size_t l = 0; l < neurons; ++l) {
        rhoSum = rhoSum + decoder[(i * neurons + l) * (width + 5) + t] * previous[l];
      }
      rho[i * (width + 5) + t] = rhoSum;
    }
    double modePeak = rho[i * (width + 5)];
    for (size_t t = 0; t < 3; ++t) {
      if (modePeak < rho[i * (width + 5) + t]) {
        modePeak = rho[i * (width + 5) + t];
      }
    }
    double modeSum = 0.0;
    for (size_t t = 0; t < 3; ++t) {
      modes[i * 3 + t] = exp(rho[i * (width + 5) + t] - modePeak);
      modeSum = modeSum + modes[i * 3 + t];
    }
    for (size_t t = 0; t < 3; ++t) {
      modes[i * 3 + t] = modes[i * 3 + t] / modeSum;
    }
    double freeInput = rho[i * (width + 5) + 3];
    double freeDecay = exp(-fabs(freeInput));
    freeGate[i] = 1.0 / (1.0 + freeDecay);
    if (freeInput < 0.0) {
      freeGate[i] = freeDecay / (1.0 + freeDecay);
    }
    double rawRead = rho[i * (width + 5) + 4];
    readStrength[i] = 1.0 + log(1.0 + exp(-fabs(rawRead)));
    if (rawRead > 0.0) {
      readStrength[i] = readStrength[i] + rawRead;
    }
    for (size_t k = 0; k < width; ++k) {
      readKeys[i * width + k] = rho[i * (width + 5) + k + 5];
    }
  }
  for (size_t t = 0; t < 2; ++t) {
    double gateInput = xi[t];
    double decay = exp(-fabs(gateInput));
    gates[t] = 1.0 / (1.0 + decay);
    if (gateInput < 0.0) {
      gates[t] = decay / (1.0 + decay);
    }
  }
  double rawStrength = xi[2 * width + 2];
  writeStrength[0] = 1.0 + log(1.0 + exp(-fabs(rawStrength)));
  if (rawStrength > 0.0) {
    writeStrength[0] = writeStrength[0] + rawStrength;
  }
  for (size_t k = 0; k < width; ++k) {
    value[k] = xi[2 + k];
    writeKey[k] = xi[2 * width + 3 + k];
    double eraseInput = xi[width + 2 + k];
    double eraseDecay = exp(-fabs(eraseInput));
    erase[k] = 1.0 / (1.0 + eraseDecay);
    if (eraseInput < 0.0) {
      erase[k] = eraseDecay / (1.0 + eraseDecay);
    }
  }
  for (size_t j = 0; j < slots * width; ++j) {
    memory[j] = previous[neurons + j];
  }
  for (size_t j = 0; j < slots; ++j) {
    usage[j] = previous[neurons + slots * width + j];
  }
  for (size_t j = 0; j < slots; ++j) {
    writes[j] = previous[neurons + slots * width + slots + j];
  }
  for (size_t j = 0; j < slots; ++j) {
    precedence[j] = previous[neurons + slots * width + slots + slots + j];
  }
  for (size_t j = 0; j < slots * slots; ++j) {
    links[j] = previous[neurons + slots * width + slots + slots + slots + j];
  }
  for (size_t j = 0; j < heads * slots; ++j) {
    reads[j] = previous[neurons + slots * width + slots + slots + slots + slots * slots + j];
  }
  // Retention uses the old reads and write weights. Preserve order on equal usages.
  for (size_t j = 0; j < slots; ++j) {
    double retention = 1.0;
    for (size_t i = 0; i < heads; ++i) {
      retention = retention * (1.0 - freeGate[i] * reads[i * slots + j]);
    }
    usage[j] = (usage[j] + writes[j] - usage[j] * writes[j]) * retention;
  }
  // Normalize cosine scores with a zero score for a zero-norm key or row.
  for (size_t j = 0; j < slots; ++j) {
    double dot = 0.0;
    double keyNorm = 0.0;
    double rowNorm = 0.0;
    for (size_t k = 0; k < width; ++k) {
      double keyValue = writeKey[k];
      double cellValue = memory[j * width + k];
      dot = dot + keyValue * cellValue;
      keyNorm = keyNorm + keyValue * keyValue;
      rowNorm = rowNorm + cellValue * cellValue;
    }
    double norm = sqrt(keyNorm * rowNorm);
    scores[j] = 0.0;
    if (norm > 0.0) {
      scores[j] = writeStrength[0] * (dot / norm);
    }
  }
  double peak = scores[0];
  for (size_t j = 0; j < slots; ++j) {
    if (scores[j] > peak) {
      peak = scores[j];
    }
  }
  double total = 0.0;
  for (size_t j = 0; j < slots; ++j) {
    scores[j] = exp(scores[j] - peak);
    total = total + scores[j];
  }
  double writeTotal = 0.0;
  for (size_t j = 0; j < slots; ++j) {
    double prefix = 1.0;
    for (size_t g = 0; g < slots; ++g) {
      if (usage[g] < usage[j] || (usage[g] == usage[j] && g < j)) {
        prefix = prefix * usage[g];
      }
    }
    double allocation = (1.0 - usage[j]) * prefix;
    writes[j] = gates[0] * (gates[1] * allocation + (1.0 - gates[1]) * (scores[j] / total));
    writeTotal = writeTotal + writes[j];
    for (size_t k = 0; k < width; ++k) {
      memory[j * width + k] = memory[j * width + k] * (1.0 - writes[j] * erase[k]) + writes[j] * value[k];
    }
  }
  // Advance temporal links before committing the new precedence vector.
  for (size_t j = 0; j < slots; ++j) {
    for (size_t g = 0; g < slots; ++g) {
      if (j == g) {
        links[j * slots + g] = 0.0;
      }
      if (j != g) {
        links[j * slots + g] = (1.0 - writes[j] - writes[g]) * links[j * slots + g] + writes[j] * precedence[g];
      }
    }
  }
  for (size_t j = 0; j < slots; ++j) {
    precedence[j] = (1.0 - writeTotal) * precedence[j] + writes[j];
  }
  // Traverse both link directions with the old head weights.
  for (size_t i = 0; i < heads; ++i) {
    for (size_t j = 0; j < slots; ++j) {
      double readDot = 0.0;
      double readKeyNorm = 0.0;
      double readRowNorm = 0.0;
      for (size_t k = 0; k < width; ++k) {
        double readKeyValue = readKeys[i * width + k];
        double readCellValue = memory[j * width + k];
        readDot = readDot + readKeyValue * readCellValue;
        readKeyNorm = readKeyNorm + readKeyValue * readKeyValue;
        readRowNorm = readRowNorm + readCellValue * readCellValue;
      }
      double readNorm = sqrt(readKeyNorm * readRowNorm);
      scores[j] = 0.0;
      if (readNorm > 0.0) {
        scores[j] = readStrength[i] * (readDot / readNorm);
      }
    }
    double readPeak = scores[0];
    for (size_t j = 0; j < slots; ++j) {
      if (scores[j] > readPeak) {
        readPeak = scores[j];
      }
    }
    double readTotal = 0.0;
    for (size_t j = 0; j < slots; ++j) {
      scores[j] = exp(scores[j] - readPeak);
      readTotal = readTotal + scores[j];
    }
    for (size_t j = 0; j < slots; ++j) {
      double forward = 0.0;
      double backward = 0.0;
      for (size_t g = 0; g < slots; ++g) {
        forward = forward + links[j * slots + g] * reads[i * slots + g];
        backward = backward + links[g * slots + j] * reads[i * slots + g];
      }
      nextRead[j] = modes[i * 3] * backward + modes[i * 3 + 1] * (scores[j] / readTotal) + modes[i * 3 + 2] * forward;
    }
    for (size_t j = 0; j < slots; ++j) {
      reads[i * slots + j] = nextRead[j];
    }
    for (size_t k = 0; k < width; ++k) {
      double readSum = 0.0;
      for (size_t j = 0; j < slots; ++j) {
        readSum = readSum + nextRead[j] * memory[j * width + k];
      }
      outReads[i * width + k] = readSum;
    }
  }
  // Evaluate W, K, D, V and U in the same order as the controller.
  for (size_t l = 0; l < neurons; ++l) {
    double activation = bias[l];
    for (size_t x = 0; x < inputs; ++x) {
      activation = activation + weights[x * neurons + l] * data[x];
    }
    for (size_t i = 0; i < heads; ++i) {
      for (size_t k = 0; k < width; ++k) {
        activation = activation + keys[(i * neurons + l) * width + k] * outReads[i * width + k];
      }
    }
    for (size_t i = 0; i < heads; ++i) {
      for (size_t t = 0; t < width + 5; ++t) {
        activation = activation + decoder[(i * neurons + l) * (width + 5) + t] * rho[i * (width + 5) + t];
      }
    }
    for (size_t s = 0; s < 3 * width + 3; ++s) {
      activation = activation + projection[l * (3 * width + 3) + s] * xi[s];
    }
    for (size_t t = 0; t < neurons; ++t) {
      activation = activation + recurrent[l * neurons + t] * previous[t];
    }
    double hiddenInput = activation;
    double hiddenDecay = exp(-fabs(hiddenInput));
    hidden[l] = 1.0 / (1.0 + hiddenDecay);
    if (hiddenInput < 0.0) {
      hidden[l] = hiddenDecay / (1.0 + hiddenDecay);
    }
  }
  for (size_t y = 0; y < outputs; ++y) {
    double projected = 0.0;
    for (size_t i = 0; i < heads; ++i) {
      for (size_t k = 0; k < width; ++k) {
        projected = projected + readout[(i * outputs + y) * width + k] * outReads[i * width + k];
      }
    }
    for (size_t l = 0; l < neurons; ++l) {
      projected = projected + direct[y * neurons + l] * hidden[l];
    }
    result[y] = projected;
  }
  // Append the complete next state so independent instances never share storage.
  for (size_t j = 0; j < neurons; ++j) {
    result[outputs + j] = hidden[j];
  }
  for (size_t j = 0; j < slots * width; ++j) {
    result[outputs + neurons + j] = memory[j];
  }
  for (size_t j = 0; j < slots; ++j) {
    result[outputs + neurons + slots * width + j] = usage[j];
  }
  for (size_t j = 0; j < slots; ++j) {
    result[outputs + neurons + slots * width + slots + j] = writes[j];
  }
  for (size_t j = 0; j < slots; ++j) {
    result[outputs + neurons + slots * width + slots + slots + j] = precedence[j];
  }
  for (size_t j = 0; j < slots * slots; ++j) {
    result[outputs + neurons + slots * width + slots + slots + slots + j] = links[j];
  }
  for (size_t j = 0; j < heads * slots; ++j) {
    result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
  }
  return true;
}
