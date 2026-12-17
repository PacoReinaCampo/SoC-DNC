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

package dnc.intelligence.modeling.dnc.memory

object accelerator_addressing {
  // Combine content addressing with usage-based write allocation.
  // keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
  def accelerator_addressing(n: Int, m: Int, keys: Array[Double], strength: Double, memory: Array[Double], usage: Array[Double], allocation_gate: Double, write_gate: Double): Array[Double] = {
    require(!(n <= 0 || m <= 0 || keys.length != n || memory.length != m * n || usage.length != m), "Invalid addressing dimensions")
    val scores = new Array[Double](m)
    val lookup = new Array[Double](m)
    val order = new Array[Int](m)
    val result = new Array[Double](m)
    var peak: Double = 0.0
    var total: Double = 0.0
    var prefix: Double = 0.0
    var dot: Double = 0.0
    var aa: Double = 0.0
    var bb: Double = 0.0
    var position: Int = 0
    var slot: Int = 0
    for (i <- 0 until m) {
      dot = 0.0
      aa = 0.0
      bb = 0.0
      for (j <- 0 until n) {
        dot = dot + (keys(j) * memory((i) * n + j))
        aa = aa + (keys(j) * keys(j))
        bb = bb + (memory((i) * n + j) * memory((i) * n + j))
      }
      scores(i) = if (aa * bb > 0.0) strength * (dot / scala.math.sqrt(aa * bb)) else 0.0
    }
    peak = scores(0)
    for (i <- 0 until m) {
      if (scores(i) > peak) {
        peak = scores(i)
      }
    }
    total = 0.0
    for (i <- 0 until m) {
      scores(i) = scala.math.exp((scores(i) - peak))
      total = total + scores(i)
    }
    for (i <- 0 until m) {
      lookup(i) = scores(i) / total
    }
    for (i <- 0 until m) {
      position = 0
      for (j <- 0 until m) {
        if ((usage(j) < usage(i) || (usage(j) == usage(i) && j < i))) {
          position = position + 1
        }
      }
      order(position) = i
    }
    prefix = 1.0
    for (i <- 0 until m) {
      slot = order(i)
      result(slot) = (1.0 - usage(slot)) * prefix
      prefix = prefix * usage(slot)
    }
    for (i <- 0 until m) {
      result(i) = write_gate * ((allocation_gate * result(i)) + ((1.0 - allocation_gate) * lookup(i)))
    }
    result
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
  def evaluateFrame(slots: Int, width: Int, heads: Int, readKeys: Array[Double],
      readStrength: Array[Double], freeGate: Array[Double], modes: Array[Double],
      writeKey: Array[Double], writeStrength: Array[Double], erase: Array[Double],
      value: Array[Double], gates: Array[Double], previous: Array[Double]): Array[Double] = {
    require(!(slots > 15 || slots <= 0 || width > 15 || width <= 0 || heads > 15 || heads <= 0 ||
        readKeys.length != heads * width || readStrength.length != heads || freeGate.length != heads ||
        modes.length != heads * 3 || writeKey.length != width || writeStrength.length != 1 ||
        erase.length != width || value.length != width || gates.length != 2 ||
        previous.length != slots * width + slots + slots + slots + slots * slots + heads * slots), "Invalid frame dimensions")
    val scores = new Array[Double](slots)
    val outReads = new Array[Double](heads * width)
    val memory = new Array[Double](slots * width)
    val usage = new Array[Double](slots)
    val writes = new Array[Double](slots)
    val precedence = new Array[Double](slots)
    val links = new Array[Double](slots * slots)
    val reads = new Array[Double](heads * slots)
    val nextRead = new Array[Double](slots)
    val result = new Array[Double](heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots)
    for (j <- 0 until (slots * width)) {
      memory(j) = previous(j)
    }
    for (j <- 0 until (slots)) {
      usage(j) = previous(slots * width + j)
    }
    for (j <- 0 until (slots)) {
      writes(j) = previous(slots * width + slots + j)
    }
    for (j <- 0 until (slots)) {
      precedence(j) = previous(slots * width + slots + slots + j)
    }
    for (j <- 0 until (slots * slots)) {
      links(j) = previous(slots * width + slots + slots + slots + j)
    }
    for (j <- 0 until (heads * slots)) {
      reads(j) = previous(slots * width + slots + slots + slots + slots * slots + j)
    }
    // Retention uses the old reads and write weights. Preserve order on equal usages.
    for (j <- 0 until (slots)) {
      var retention = 1.0
      for (i <- 0 until (heads)) {
        retention = retention * (1.0 - freeGate(i) * reads(i * slots + j))
      }
      usage(j) = (usage(j) + writes(j) - usage(j) * writes(j)) * retention
    }
    // Normalize cosine scores with a zero score for a zero-norm key or row.
    for (j <- 0 until (slots)) {
      var dot = 0.0
      var keyNorm = 0.0
      var rowNorm = 0.0
      for (k <- 0 until (width)) {
        val keyValue = writeKey(k)
        val cellValue = memory(j * width + k)
        dot = dot + keyValue * cellValue
        keyNorm = keyNorm + keyValue * keyValue
        rowNorm = rowNorm + cellValue * cellValue
      }
      val norm = math.sqrt(keyNorm * rowNorm)
      scores(j) = 0.0
      if (norm > 0.0) {
        scores(j) = writeStrength(0) * (dot / norm)
      }
    }
    var peak = scores(0)
    for (j <- 0 until (slots)) {
      if (scores(j) > peak) {
        peak = scores(j)
      }
    }
    var total = 0.0
    for (j <- 0 until (slots)) {
      scores(j) = math.exp(scores(j) - peak)
      total = total + scores(j)
    }
    var writeTotal = 0.0
    for (j <- 0 until (slots)) {
      var prefix = 1.0
      for (g <- 0 until (slots)) {
        if (usage(g) < usage(j) || (usage(g) == usage(j) && g < j)) {
          prefix = prefix * usage(g)
        }
      }
      val allocation = (1.0 - usage(j)) * prefix
      writes(j) = gates(0) * (gates(1) * allocation + (1.0 - gates(1)) * (scores(j) / total))
      writeTotal = writeTotal + writes(j)
      for (k <- 0 until (width)) {
        memory(j * width + k) = memory(j * width + k) * (1.0 - writes(j) * erase(k)) + writes(j) * value(k)
      }
    }
    // Advance temporal links before committing the new precedence vector.
    for (j <- 0 until (slots)) {
      for (g <- 0 until (slots)) {
        if (j == g) {
          links(j * slots + g) = 0.0
        }
        if (j != g) {
          links(j * slots + g) = (1.0 - writes(j) - writes(g)) * links(j * slots + g) + writes(j) * precedence(g)
        }
      }
    }
    for (j <- 0 until (slots)) {
      precedence(j) = (1.0 - writeTotal) * precedence(j) + writes(j)
    }
    // Traverse both link directions with the old head weights.
    for (i <- 0 until (heads)) {
      for (j <- 0 until (slots)) {
        var readDot = 0.0
        var readKeyNorm = 0.0
        var readRowNorm = 0.0
        for (k <- 0 until (width)) {
          val readKeyValue = readKeys(i * width + k)
          val readCellValue = memory(j * width + k)
          readDot = readDot + readKeyValue * readCellValue
          readKeyNorm = readKeyNorm + readKeyValue * readKeyValue
          readRowNorm = readRowNorm + readCellValue * readCellValue
        }
        val readNorm = math.sqrt(readKeyNorm * readRowNorm)
        scores(j) = 0.0
        if (readNorm > 0.0) {
          scores(j) = readStrength(i) * (readDot / readNorm)
        }
      }
      var readPeak = scores(0)
      for (j <- 0 until (slots)) {
        if (scores(j) > readPeak) {
          readPeak = scores(j)
        }
      }
      var readTotal = 0.0
      for (j <- 0 until (slots)) {
        scores(j) = math.exp(scores(j) - readPeak)
        readTotal = readTotal + scores(j)
      }
      for (j <- 0 until (slots)) {
        var forward = 0.0
        var backward = 0.0
        for (g <- 0 until (slots)) {
          forward = forward + links(j * slots + g) * reads(i * slots + g)
          backward = backward + links(g * slots + j) * reads(i * slots + g)
        }
        nextRead(j) = modes(i * 3) * backward + modes(i * 3 + 1) * (scores(j) / readTotal) + modes(i * 3 + 2) * forward
      }
      for (j <- 0 until (slots)) {
        reads(i * slots + j) = nextRead(j)
      }
      for (k <- 0 until (width)) {
        var readSum = 0.0
        for (j <- 0 until (slots)) {
          readSum = readSum + nextRead(j) * memory(j * width + k)
        }
        outReads(i * width + k) = readSum
      }
    }
    for (j <- 0 until (heads * width)) {
      result(j) = outReads(j)
    }
    // Append the complete next state so independent instances never share storage.
    for (j <- 0 until (slots * width)) {
      result(heads * width + j) = memory(j)
    }
    for (j <- 0 until (slots)) {
      result(heads * width + slots * width + j) = usage(j)
    }
    for (j <- 0 until (slots)) {
      result(heads * width + slots * width + slots + j) = writes(j)
    }
    for (j <- 0 until (slots)) {
      result(heads * width + slots * width + slots + slots + j) = precedence(j)
    }
    for (j <- 0 until (slots * slots)) {
      result(heads * width + slots * width + slots + slots + slots + j) = links(j)
    }
    for (j <- 0 until (heads * slots)) {
      result(heads * width + slots * width + slots + slots + slots + slots * slots + j) = reads(j)
    }
    result
  }
}
