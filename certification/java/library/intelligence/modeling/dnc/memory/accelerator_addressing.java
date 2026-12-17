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

package dnc.library.intelligence.modeling.dnc.memory;

public final class accelerator_addressing {
  // Combine content addressing with usage-based write allocation.
  // keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
  public static double[] accelerator_addressing(int n, int m, double[] keys, double strength, double[] memory,
      double[] usage, double allocation_gate, double write_gate) {
    if (n <= 0 || m <= 0 || keys == null || keys.length != n || memory == null || memory.length != m * n
        || usage == null || usage.length != m)
      throw new IllegalArgumentException("Invalid addressing dimensions");
    double[] scores = new double[m];
    double[] lookup = new double[m];
    int[] order = new int[m];
    double[] result = new double[m];
    double peak;
    double total;
    double prefix;
    double dot;
    double aa;
    double bb;
    int position;
    int slot;
    for (int i = 0; i < m; ++i) {
      dot = 0.0;
      aa = 0.0;
      bb = 0.0;
      for (int j = 0; j < n; ++j) {
        dot = dot + (keys[j] * memory[i * n + j]);
        aa = aa + (keys[j] * keys[j]);
        bb = bb + (memory[i * n + j] * memory[i * n + j]);
      }
      scores[i] = aa * bb > 0.0 ? strength * (dot / Math.sqrt(aa * bb)) : 0.0;
    }
    peak = scores[0];
    for (int i = 0; i < m; ++i) {
      if (scores[i] > peak) {
        peak = scores[i];
      }
    }
    total = 0.0;
    for (int i = 0; i < m; ++i) {
      scores[i] = Math.exp((scores[i] - peak));
      total = total + scores[i];
    }
    for (int i = 0; i < m; ++i) {
      lookup[i] = (scores[i] / total);
    }
    for (int i = 0; i < m; ++i) {
      position = 0;
      for (int j = 0; j < m; ++j) {
        if ((usage[j] < usage[i] || (usage[j] == usage[i] && j < i))) {
          position = position + 1;
        }
      }
      order[position] = i;
    }
    prefix = 1.0;
    for (int i = 0; i < m; ++i) {
      slot = order[i];
      result[slot] = ((1.0 - usage[slot]) * prefix);
      prefix = prefix * usage[slot];
    }
    for (int i = 0; i < m; ++i) {
      result[i] = (write_gate * ((allocation_gate * result[i]) + ((1.0 - allocation_gate) * lookup[i])));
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
  public static double[] evaluateFrame(int slots, int width, int heads, double[] readKeys,
      double[] readStrength, double[] freeGate, double[] modes, double[] writeKey,
      double[] writeStrength, double[] erase, double[] value, double[] gates, double[] previous) {
    if (slots > 15 || slots <= 0 || width > 15 || width <= 0 || heads > 15 || heads <= 0 ||
        readKeys == null || readKeys.length != heads * width || readStrength == null ||
        readStrength.length != heads || freeGate == null || freeGate.length != heads || modes == null ||
        modes.length != heads * 3 || writeKey == null || writeKey.length != width ||
        writeStrength == null || writeStrength.length != 1 || erase == null || erase.length != width ||
        value == null || value.length != width || gates == null || gates.length != 2 ||
        previous == null ||
        previous.length != slots * width + slots + slots + slots + slots * slots + heads * slots)
      throw new IllegalArgumentException("Invalid frame dimensions");
    double[] scores = new double[slots];
    double[] outReads = new double[heads * width];
    double[] memory = new double[slots * width];
    double[] usage = new double[slots];
    double[] writes = new double[slots];
    double[] precedence = new double[slots];
    double[] links = new double[slots * slots];
    double[] reads = new double[heads * slots];
    double[] nextRead = new double[slots];
    double[] result = new double[heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots];
    for (int j = 0; j < slots * width; ++j) {
      memory[j] = previous[j];
    }
    for (int j = 0; j < slots; ++j) {
      usage[j] = previous[slots * width + j];
    }
    for (int j = 0; j < slots; ++j) {
      writes[j] = previous[slots * width + slots + j];
    }
    for (int j = 0; j < slots; ++j) {
      precedence[j] = previous[slots * width + slots + slots + j];
    }
    for (int j = 0; j < slots * slots; ++j) {
      links[j] = previous[slots * width + slots + slots + slots + j];
    }
    for (int j = 0; j < heads * slots; ++j) {
      reads[j] = previous[slots * width + slots + slots + slots + slots * slots + j];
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
    for (int j = 0; j < heads * width; ++j) {
      result[j] = outReads[j];
    }
    // Append the complete next state so independent instances never share storage.
    for (int j = 0; j < slots * width; ++j) {
      result[heads * width + j] = memory[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[heads * width + slots * width + j] = usage[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[heads * width + slots * width + slots + j] = writes[j];
    }
    for (int j = 0; j < slots; ++j) {
      result[heads * width + slots * width + slots + slots + j] = precedence[j];
    }
    for (int j = 0; j < slots * slots; ++j) {
      result[heads * width + slots * width + slots + slots + slots + j] = links[j];
    }
    for (int j = 0; j < heads * slots; ++j) {
      result[heads * width + slots * width + slots + slots + slots + slots * slots + j] = reads[j];
    }
    return result;
  }
}
