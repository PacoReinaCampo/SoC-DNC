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

package dnc.intelligence.modeling.dnc.top

object accelerator_top {
  // Read external memory and project controller output.
  // keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
  def accelerator_top(h: Int, n: Int, m: Int, p: Int, d: Int, keys: Array[Double], memory: Array[Double], projection: Array[Double], direct: Array[Double], hidden: Array[Double]): Array[Double] = {
    require(!(h <= 0 || n <= 0 || m <= 0 || p <= 0 || d <= 0 || keys.length != h * n || memory.length != m * n || projection.length != p * h * n || direct.length != p * d || hidden.length != d), "Invalid top dimensions")
    val reads = new Array[Double](h * n)
    val scores = new Array[Double](m)
    val result = new Array[Double](p)
    var peak: Double = 0.0
    var total: Double = 0.0
    var dot: Double = 0.0
    for (i <- 0 until h) {
      for (j <- 0 until m) {
        dot = 0.0
        for (k <- 0 until n) {
          dot = dot + (keys((i) * n + k) * memory((j) * n + k))
        }
        scores(j) = dot / scala.math.sqrt(n.toDouble)
      }
      peak = scores(0)
      for (j <- 0 until m) {
        if (scores(j) > peak) {
          peak = scores(j)
        }
      }
      total = 0.0
      for (j <- 0 until m) {
        scores(j) = scala.math.exp((scores(j) - peak))
        total = total + scores(j)
      }
      for (j <- 0 until m) {
        for (k <- 0 until n) {
          reads((i) * n + k) = reads((i) * n + k) + ((scores(j) / total) * memory((j) * n + k))
        }
      }
    }
    for (i <- 0 until p) {
      for (j <- 0 until h) {
        for (k <- 0 until n) {
          result(i) = result(i) + (projection(((i) * h + j) * n + k) * reads((j) * n + k))
        }
      }
      for (j <- 0 until d) {
        result(i) = result(i) + (direct((i) * d + j) * hidden(j))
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
  def evaluateFrame(inputs: Int, outputs: Int, slots: Int, width: Int, neurons: Int, heads: Int,
      weights: Array[Double], keys: Array[Double], recurrent: Array[Double],
      projection: Array[Double], decoder: Array[Double], bias: Array[Double], data: Array[Double],
      readout: Array[Double], direct: Array[Double], previous: Array[Double]): Array[Double] = {
    require(!(inputs > 15 || inputs <= 0 || outputs > 15 || outputs <= 0 || slots > 15 || slots <= 0 ||
        width > 15 || width <= 0 || neurons > 15 || neurons <= 0 || heads > 15 || heads <= 0 ||
        weights.length != inputs * neurons || keys.length != heads * neurons * width ||
        recurrent.length != neurons * neurons || projection.length != neurons * (3 * width + 3) ||
        decoder.length != heads * neurons * (width + 5) || bias.length != neurons ||
        data.length != inputs || readout.length != heads * outputs * width ||
        direct.length != outputs * neurons ||
        previous.length != neurons + slots * width + slots + slots + slots + slots * slots + heads * slots), "Invalid frame dimensions")
    val scores = new Array[Double](slots)
    val outReads = new Array[Double](heads * width)
    val readKeys = new Array[Double](heads * width)
    val readStrength = new Array[Double](heads)
    val freeGate = new Array[Double](heads)
    val modes = new Array[Double](heads * 3)
    val writeKey = new Array[Double](width)
    val writeStrength = new Array[Double](1)
    val erase = new Array[Double](width)
    val value = new Array[Double](width)
    val gates = new Array[Double](2)
    val xi = new Array[Double](3 * width + 3)
    val rho = new Array[Double](heads * (width + 5))
    val memory = new Array[Double](slots * width)
    val usage = new Array[Double](slots)
    val writes = new Array[Double](slots)
    val precedence = new Array[Double](slots)
    val links = new Array[Double](slots * slots)
    val reads = new Array[Double](heads * slots)
    val nextRead = new Array[Double](slots)
    val hidden = new Array[Double](neurons)
    val result = new Array[Double](outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots)
    // Decode the previous hidden vector before modifying any recurrent state.
    for (s <- 0 until (3 * width + 3)) {
      var xiSum = 0.0
      for (l <- 0 until (neurons)) {
        xiSum = xiSum + projection(l * (3 * width + 3) + s) * previous(l)
      }
      xi(s) = xiSum
    }
    for (i <- 0 until (heads)) {
      for (t <- 0 until (width + 5)) {
        var rhoSum = 0.0
        for (l <- 0 until (neurons)) {
          rhoSum = rhoSum + decoder((i * neurons + l) * (width + 5) + t) * previous(l)
        }
        rho(i * (width + 5) + t) = rhoSum
      }
      var modePeak = rho(i * (width + 5))
      for (t <- 0 until (3)) {
        if (modePeak < rho(i * (width + 5) + t)) {
          modePeak = rho(i * (width + 5) + t)
        }
      }
      var modeSum = 0.0
      for (t <- 0 until (3)) {
        modes(i * 3 + t) = math.exp(rho(i * (width + 5) + t) - modePeak)
        modeSum = modeSum + modes(i * 3 + t)
      }
      for (t <- 0 until (3)) {
        modes(i * 3 + t) = modes(i * 3 + t) / modeSum
      }
      val freeInput = rho(i * (width + 5) + 3)
      val freeDecay = math.exp(-math.abs(freeInput))
      freeGate(i) = 1.0 / (1.0 + freeDecay)
      if (freeInput < 0.0) {
        freeGate(i) = freeDecay / (1.0 + freeDecay)
      }
      val rawRead = rho(i * (width + 5) + 4)
      readStrength(i) = 1.0 + math.log(1.0 + math.exp(-math.abs(rawRead)))
      if (rawRead > 0.0) {
        readStrength(i) = readStrength(i) + rawRead
      }
      for (k <- 0 until (width)) {
        readKeys(i * width + k) = rho(i * (width + 5) + k + 5)
      }
    }
    for (t <- 0 until (2)) {
      val gateInput = xi(t)
      val decay = math.exp(-math.abs(gateInput))
      gates(t) = 1.0 / (1.0 + decay)
      if (gateInput < 0.0) {
        gates(t) = decay / (1.0 + decay)
      }
    }
    val rawStrength = xi(2 * width + 2)
    writeStrength(0) = 1.0 + math.log(1.0 + math.exp(-math.abs(rawStrength)))
    if (rawStrength > 0.0) {
      writeStrength(0) = writeStrength(0) + rawStrength
    }
    for (k <- 0 until (width)) {
      value(k) = xi(2 + k)
      writeKey(k) = xi(2 * width + 3 + k)
      val eraseInput = xi(width + 2 + k)
      val eraseDecay = math.exp(-math.abs(eraseInput))
      erase(k) = 1.0 / (1.0 + eraseDecay)
      if (eraseInput < 0.0) {
        erase(k) = eraseDecay / (1.0 + eraseDecay)
      }
    }
    for (j <- 0 until (slots * width)) {
      memory(j) = previous(neurons + j)
    }
    for (j <- 0 until (slots)) {
      usage(j) = previous(neurons + slots * width + j)
    }
    for (j <- 0 until (slots)) {
      writes(j) = previous(neurons + slots * width + slots + j)
    }
    for (j <- 0 until (slots)) {
      precedence(j) = previous(neurons + slots * width + slots + slots + j)
    }
    for (j <- 0 until (slots * slots)) {
      links(j) = previous(neurons + slots * width + slots + slots + slots + j)
    }
    for (j <- 0 until (heads * slots)) {
      reads(j) = previous(neurons + slots * width + slots + slots + slots + slots * slots + j)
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
    // Evaluate W, K, D, V and U in the same order as the controller.
    for (l <- 0 until (neurons)) {
      var activation = bias(l)
      for (x <- 0 until (inputs)) {
        activation = activation + weights(x * neurons + l) * data(x)
      }
      for (i <- 0 until (heads)) {
        for (k <- 0 until (width)) {
          activation = activation + keys((i * neurons + l) * width + k) * outReads(i * width + k)
        }
      }
      for (i <- 0 until (heads)) {
        for (t <- 0 until (width + 5)) {
          activation = activation + decoder((i * neurons + l) * (width + 5) + t) * rho(i * (width + 5) + t)
        }
      }
      for (s <- 0 until (3 * width + 3)) {
        activation = activation + projection(l * (3 * width + 3) + s) * xi(s)
      }
      for (t <- 0 until (neurons)) {
        activation = activation + recurrent(l * neurons + t) * previous(t)
      }
      val hiddenInput = activation
      val hiddenDecay = math.exp(-math.abs(hiddenInput))
      hidden(l) = 1.0 / (1.0 + hiddenDecay)
      if (hiddenInput < 0.0) {
        hidden(l) = hiddenDecay / (1.0 + hiddenDecay)
      }
    }
    for (y <- 0 until (outputs)) {
      var projected = 0.0
      for (i <- 0 until (heads)) {
        for (k <- 0 until (width)) {
          projected = projected + readout((i * outputs + y) * width + k) * outReads(i * width + k)
        }
      }
      for (l <- 0 until (neurons)) {
        projected = projected + direct(y * neurons + l) * hidden(l)
      }
      result(y) = projected
    }
    // Append the complete next state so independent instances never share storage.
    for (j <- 0 until (neurons)) {
      result(outputs + j) = hidden(j)
    }
    for (j <- 0 until (slots * width)) {
      result(outputs + neurons + j) = memory(j)
    }
    for (j <- 0 until (slots)) {
      result(outputs + neurons + slots * width + j) = usage(j)
    }
    for (j <- 0 until (slots)) {
      result(outputs + neurons + slots * width + slots + j) = writes(j)
    }
    for (j <- 0 until (slots)) {
      result(outputs + neurons + slots * width + slots + slots + j) = precedence(j)
    }
    for (j <- 0 until (slots * slots)) {
      result(outputs + neurons + slots * width + slots + slots + slots + j) = links(j)
    }
    for (j <- 0 until (heads * slots)) {
      result(outputs + neurons + slots * width + slots + slots + slots + slots * slots + j) = reads(j)
    }
    result
  }
}
