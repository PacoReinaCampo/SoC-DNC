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

package dnc.library.intelligence.modeling.dnc.top;

public final class accelerator_top {
  // Read external memory and project controller output.
  // keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
  public static double[] accelerator_top(int h, int n, int m, int p, int d, double[] keys, double[] memory,
      double[] projection, double[] direct, double[] hidden) {
    if (h <= 0 || n <= 0 || m <= 0 || p <= 0 || d <= 0 || keys == null || keys.length != h * n
        || memory == null || memory.length != m * n || projection == null || projection.length != p * h * n
        || direct == null || direct.length != p * d || hidden == null || hidden.length != d)
      throw new IllegalArgumentException("Invalid top dimensions");
    double[] reads = new double[h * n];
    double[] scores = new double[m];
    double[] result = new double[p];
    double peak;
    double total;
    double dot;
    for (int i = 0; i < h; ++i) {
      for (int j = 0; j < m; ++j) {
        dot = 0.0;
        for (int k = 0; k < n; ++k) {
          dot = dot + (keys[i * n + k] * memory[j * n + k]);
        }
        scores[j] = (dot / Math.sqrt((double) n));
      }
      peak = scores[0];
      for (int j = 0; j < m; ++j) {
        if (scores[j] > peak) {
          peak = scores[j];
        }
      }
      total = 0.0;
      for (int j = 0; j < m; ++j) {
        scores[j] = Math.exp((scores[j] - peak));
        total = total + scores[j];
      }
      for (int j = 0; j < m; ++j) {
        for (int k = 0; k < n; ++k) {
          reads[i * n + k] = reads[i * n + k] + ((scores[j] / total) * memory[j * n + k]);
        }
      }
    }
    for (int i = 0; i < p; ++i) {
      for (int j = 0; j < h; ++j) {
        for (int k = 0; k < n; ++k) {
          result[i] = result[i] + (projection[(i * h + j) * n + k] * reads[j * n + k]);
        }
      }
      for (int j = 0; j < d; ++j) {
        result[i] = result[i] + (direct[i * d + j] * hidden[j]);
      }
    }
    return result;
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
  public static double[] evaluateFrame(int inputs, int outputs, int slots, int width, int neurons,
      int heads, double[] weights, double[] keys, double[] recurrent, double[] projection,
      double[] decoder, double[] bias, double[] data, double[] readout, double[] direct,
      double[] previous) {
    if (inputs > 15 || inputs <= 0 || outputs > 15 || outputs <= 0 || slots > 15 || slots <= 0 ||
        width > 15 || width <= 0 || neurons > 15 || neurons <= 0 || heads > 15 || heads <= 0 ||
        weights == null || weights.length != inputs * neurons || keys == null ||
        keys.length != heads * neurons * width || recurrent == null ||
        recurrent.length != neurons * neurons || projection == null ||
        projection.length != neurons * (3 * width + 3) || decoder == null ||
        decoder.length != heads * neurons * (width + 5) || bias == null || bias.length != neurons ||
        data == null || data.length != inputs || readout == null ||
        readout.length != heads * outputs * width || direct == null ||
        direct.length != outputs * neurons || previous == null ||
        previous.length != neurons + slots * width + slots + slots + slots + slots * slots + heads * slots)
      throw new IllegalArgumentException("Invalid frame dimensions");
    double[] scores = new double[slots];
    double[] outReads = new double[heads * width];
    double[] readKeys = new double[heads * width];
    double[] readStrength = new double[heads];
    double[] freeGate = new double[heads];
    double[] modes = new double[heads * 3];
    double[] writeKey = new double[width];
    double[] writeStrength = new double[1];
    double[] erase = new double[width];
    double[] value = new double[width];
    double[] gates = new double[2];
    double[] xi = new double[3 * width + 3];
    double[] rho = new double[heads * (width + 5)];
    double[] memory = new double[slots * width];
    double[] usage = new double[slots];
    double[] writes = new double[slots];
    double[] precedence = new double[slots];
    double[] links = new double[slots * slots];
    double[] reads = new double[heads * slots];
    double[] nextRead = new double[slots];
    double[] hidden = new double[neurons];
    double[] result = new double[outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots];
    // Decode the previous hidden vector before modifying any recurrent state.
    for (int s = 0; s < 3 * width + 3; ++s) {
      double xiSum = 0.0;
      for (int l = 0; l < neurons; ++l) {
        xiSum = xiSum + projection[l * (3 * width + 3) + s] * previous[l];
      }
      xi[s] = xiSum;
    }
    for (int i = 0; i < heads; ++i) {
      for (int t = 0; t < width + 5; ++t) {
        double rhoSum = 0.0;
        for (int l = 0; l < neurons; ++l) {
          rhoSum = rhoSum + decoder[(i * neurons + l) * (width + 5) + t] * previous[l];
        }
        rho[i * (width + 5) + t] = rhoSum;
      }
      double modePeak = rho[i * (width + 5)];
      for (int t = 0; t < 3; ++t) {
        if (modePeak < rho[i * (width + 5) + t]) {
          modePeak = rho[i * (width + 5) + t];
        }
      }
      double modeSum = 0.0;
      for (int t = 0; t < 3; ++t) {
        modes[i * 3 + t] = Math.exp(rho[i * (width + 5) + t] - modePeak);
        modeSum = modeSum + modes[i * 3 + t];
      }
      for (int t = 0; t < 3; ++t) {
        modes[i * 3 + t] = modes[i * 3 + t] / modeSum;
      }
      double freeInput = rho[i * (width + 5) + 3];
      double freeDecay = Math.exp(-Math.abs(freeInput));
      freeGate[i] = 1.0 / (1.0 + freeDecay);
      if (freeInput < 0.0) {
        freeGate[i] = freeDecay / (1.0 + freeDecay);
      }
      double rawRead = rho[i * (width + 5) + 4];
      readStrength[i] = 1.0 + Math.log(1.0 + Math.exp(-Math.abs(rawRead)));
      if (rawRead > 0.0) {
        readStrength[i] = readStrength[i] + rawRead;
      }
      for (int k = 0; k < width; ++k) {
        readKeys[i * width + k] = rho[i * (width + 5) + k + 5];
      }
    }
    for (int t = 0; t < 2; ++t) {
      double gateInput = xi[t];
      double decay = Math.exp(-Math.abs(gateInput));
      gates[t] = 1.0 / (1.0 + decay);
      if (gateInput < 0.0) {
        gates[t] = decay / (1.0 + decay);
      }
    }
    double rawStrength = xi[2 * width + 2];
    writeStrength[0] = 1.0 + Math.log(1.0 + Math.exp(-Math.abs(rawStrength)));
    if (rawStrength > 0.0) {
      writeStrength[0] = writeStrength[0] + rawStrength;
    }
    for (int k = 0; k < width; ++k) {
      value[k] = xi[2 + k];
      writeKey[k] = xi[2 * width + 3 + k];
      double eraseInput = xi[width + 2 + k];
      double eraseDecay = Math.exp(-Math.abs(eraseInput));
      erase[k] = 1.0 / (1.0 + eraseDecay);
      if (eraseInput < 0.0) {
        erase[k] = eraseDecay / (1.0 + eraseDecay);
      }
    }
    for (int j = 0; j < slots * width; ++j) {
      memory[j] = previous[neurons + j];
    }
    for (int j = 0; j < slots; ++j) {
      usage[j] = previous[neurons + slots * width + j];
    }
    for (int j = 0; j < slots; ++j) {
      writes[j] = previous[neurons + slots * width + slots + j];
    }
    for (int j = 0; j < slots; ++j) {
      precedence[j] = previous[neurons + slots * width + slots + slots + j];
    }
    for (int j = 0; j < slots * slots; ++j) {
      links[j] = previous[neurons + slots * width + slots + slots + slots + j];
    }
    for (int j = 0; j < heads * slots; ++j) {
      reads[j] = previous[neurons + slots * width + slots + slots + slots + slots * slots + j];
    }
    // Retention uses the old reads and write weights. Preserve order on equal usages.
    for (int j = 0; j < slots; ++j) {
      double retention = 1.0;
      for (int i = 0; i < heads; ++i) {
        retention = retention * (1.0 - freeGate[i] * reads[i * slots + j]);
      }
      usage[j] = (usage[j] + writes[j] - usage[j] * writes[j]) * retention;
    }
    // Normalize cosine scores with a zero score for a zero-norm key or row.
    for (int j = 0; j < slots; ++j) {
      double dot = 0.0;
      double keyNorm = 0.0;
      double rowNorm = 0.0;
      for (int k = 0; k < width; ++k) {
        double keyValue = writeKey[k];
        double cellValue = memory[j * width + k];
        dot = dot + keyValue * cellValue;
        keyNorm = keyNorm + keyValue * keyValue;
        rowNorm = rowNorm + cellValue * cellValue;
      }
      double norm = Math.sqrt(keyNorm * rowNorm);
      scores[j] = 0.0;
      if (norm > 0.0) {
        scores[j] = writeStrength[0] * (dot / norm);
      }
    }
    double peak = scores[0];
    for (int j = 0; j < slots; ++j) {
      if (scores[j] > peak) {
        peak = scores[j];
      }
    }
    double total = 0.0;
    for (int j = 0; j < slots; ++j) {
      scores[j] = Math.exp(scores[j] - peak);
      total = total + scores[j];
    }
    double writeTotal = 0.0;
    for (int j = 0; j < slots; ++j) {
      double prefix = 1.0;
      for (int g = 0; g < slots; ++g) {
        if (usage[g] < usage[j] || (usage[g] == usage[j] && g < j)) {
          prefix = prefix * usage[g];
        }
      }
      double allocation = (1.0 - usage[j]) * prefix;
      writes[j] = gates[0] * (gates[1] * allocation + (1.0 - gates[1]) * (scores[j] / total));
      writeTotal = writeTotal + writes[j];
      for (int k = 0; k < width; ++k) {
        memory[j * width + k] = memory[j * width + k] * (1.0 - writes[j] * erase[k]) + writes[j] * value[k];
      }
    }
    // Advance temporal links before committing the new precedence vector.
    for (int j = 0; j < slots; ++j) {
      for (int g = 0; g < slots; ++g) {
        if (j == g) {
          links[j * slots + g] = 0.0;
        }
        if (j != g) {
          links[j * slots + g] = (1.0 - writes[j] - writes[g]) * links[j * slots + g] + writes[j] * precedence[g];
        }
      }
    }
    for (int j = 0; j < slots; ++j) {
      precedence[j] = (1.0 - writeTotal) * precedence[j] + writes[j];
    }
    // Traverse both link directions with the old head weights.
    for (int i = 0; i < heads; ++i) {
      for (int j = 0; j < slots; ++j) {
        double readDot = 0.0;
        double readKeyNorm = 0.0;
        double readRowNorm = 0.0;
        for (int k = 0; k < width; ++k) {
          double readKeyValue = readKeys[i * width + k];
          double readCellValue = memory[j * width + k];
          readDot = readDot + readKeyValue * readCellValue;
          readKeyNorm = readKeyNorm + readKeyValue * readKeyValue;
          readRowNorm = readRowNorm + readCellValue * readCellValue;
        }
        double readNorm = Math.sqrt(readKeyNorm * readRowNorm);
        scores[j] = 0.0;
        if (readNorm > 0.0) {
          scores[j] = readStrength[i] * (readDot / readNorm);
        }
      }
      double readPeak = scores[0];
      for (int j = 0; j < slots; ++j) {
        if (scores[j] > readPeak) {
          readPeak = scores[j];
        }
      }
      double readTotal = 0.0;
      for (int j = 0; j < slots; ++j) {
        scores[j] = Math.exp(scores[j] - readPeak);
        readTotal = readTotal + scores[j];
      }
      for (int j = 0; j < slots; ++j) {
        double forward = 0.0;
        double backward = 0.0;
        for (int g = 0; g < slots; ++g) {
          forward = forward + links[j * slots + g] * reads[i * slots + g];
          backward = backward + links[g * slots + j] * reads[i * slots + g];
        }
        nextRead[j] = modes[i * 3] * backward + modes[i * 3 + 1] * (scores[j] / readTotal) + modes[i * 3 + 2] * forward;
      }
      for (int j = 0; j < slots; ++j) {
        reads[i * slots + j] = nextRead[j];
      }
      for (int k = 0; k < width; ++k) {
        double readSum = 0.0;
        for (int j = 0; j < slots; ++j) {
          readSum = readSum + nextRead[j] * memory[j * width + k];
        }
        outReads[i * width + k] = readSum;
      }
    }
    // Evaluate W, K, D, V and U in the same order as the controller.
    for (int l = 0; l < neurons; ++l) {
      double activation = bias[l];
      for (int x = 0; x < inputs; ++x) {
        activation = activation + weights[x * neurons + l] * data[x];
      }
      for (int i = 0; i < heads; ++i) {
        for (int k = 0; k < width; ++k) {
          activation = activation + keys[(i * neurons + l) * width + k] * outReads[i * width + k];
        }
      }
      for (int i = 0; i < heads; ++i) {
        for (int t = 0; t < width + 5; ++t) {
          activation = activation + decoder[(i * neurons + l) * (width + 5) + t] * rho[i * (width + 5) + t];
        }
      }
      for (int s = 0; s < 3 * width + 3; ++s) {
        activation = activation + projection[l * (3 * width + 3) + s] * xi[s];
      }
      for (int t = 0; t < neurons; ++t) {
        activation = activation + recurrent[l * neurons + t] * previous[t];
      }
      double hiddenInput = activation;
      double hiddenDecay = Math.exp(-Math.abs(hiddenInput));
      hidden[l] = 1.0 / (1.0 + hiddenDecay);
      if (hiddenInput < 0.0) {
        hidden[l] = hiddenDecay / (1.0 + hiddenDecay);
      }
    }
    for (int y = 0; y < outputs; ++y) {
      double projected = 0.0;
      for (int i = 0; i < heads; ++i) {
        for (int k = 0; k < width; ++k) {
          projected = projected + readout[(i * outputs + y) * width + k] * outReads[i * width + k];
        }
      }
      for (int l = 0; l < neurons; ++l) {
        projected = projected + direct[y * neurons + l] * hidden[l];
      }
      result[y] = projected;
    }
    // Append the complete next state so independent instances never share storage.
    for (int j = 0; j < neurons; ++j) {
      result[outputs + j] = hidden[j];
    }
    for (int j = 0; j < slots * width; ++j) {
      result[outputs + neurons + j] = memory[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[outputs + neurons + slots * width + j] = usage[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[outputs + neurons + slots * width + slots + j] = writes[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[outputs + neurons + slots * width + slots + slots + j] = precedence[j];
    }
    for (int j = 0; j < slots * slots; ++j) {
      result[outputs + neurons + slots * width + slots + slots + slots + j] = links[j];
    }
    for (int j = 0; j < heads * slots; ++j) {
      result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
    }
    return result;
  }
}
