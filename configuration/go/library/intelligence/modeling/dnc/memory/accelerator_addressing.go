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

package memory

import "math"

// Combine content addressing with usage-based write allocation.
// keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
func AcceleratorAddressing(n int, m int, keys []float64, strength float64, memory []float64, usage []float64, allocation_gate float64, write_gate float64) []float64 {
	if n <= 0 || m <= 0 || len(keys) != n || len(memory) != m*n || len(usage) != m {
		panic("Invalid addressing dimensions")
	}
	scores := make([]float64, m)
	lookup := make([]float64, m)
	order := make([]int, m)
	result := make([]float64, m)
	var peak float64
	var total float64
	var prefix float64
	var dot float64
	var aa float64
	var bb float64
	var position int
	var slot int
	for i := 0; i < m; i++ {
		dot = 0.0
		aa = 0.0
		bb = 0.0
		for j := 0; j < n; j++ {
			dot = dot + (keys[j] * memory[i*n+j])
			aa = aa + (keys[j] * keys[j])
			bb = bb + (memory[i*n+j] * memory[i*n+j])
		}
		scores[i] = 0.0
		if aa*bb > 0 {
			scores[i] = strength * (dot / math.Sqrt(aa*bb))
		}
	}
	peak = scores[0]
	for i := 0; i < m; i++ {
		if scores[i] > peak {
			peak = scores[i]
		}
	}
	total = 0.0
	for i := 0; i < m; i++ {
		scores[i] = math.Exp((scores[i] - peak))
		total = total + scores[i]
	}
	for i := 0; i < m; i++ {
		lookup[i] = (scores[i] / total)
	}
	for i := 0; i < m; i++ {
		position = 0
		for j := 0; j < m; j++ {
			if usage[j] < usage[i] || (usage[j] == usage[i] && j < i) {
				position = position + 1
			}
		}
		order[position] = i
	}
	prefix = 1.0
	for i := 0; i < m; i++ {
		slot = order[i]
		result[slot] = ((1.0 - usage[slot]) * prefix)
		prefix = prefix * usage[slot]
	}
	for i := 0; i < m; i++ {
		result[i] = (write_gate * ((allocation_gate * result[i]) + ((1.0 - allocation_gate) * lookup[i])))
	}
	return result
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
func AcceleratorAddressingFrame(slots int, width int, heads int, readKeys []float64,
	readStrength []float64, freeGate []float64, modes []float64, writeKey []float64,
	writeStrength []float64, erase []float64, value []float64, gates []float64, previous []float64) []float64 {
	if slots > 15 || slots <= 0 || width > 15 || width <= 0 || heads > 15 || heads <= 0 ||
		len(readKeys) != heads*width || len(readStrength) != heads || len(freeGate) != heads ||
		len(modes) != heads*3 || len(writeKey) != width || len(writeStrength) != 1 ||
		len(erase) != width || len(value) != width || len(gates) != 2 ||
		len(previous) != slots*width+slots+slots+slots+slots*slots+heads*slots {
		panic("Invalid frame dimensions")
	}
	scores := make([]float64, slots)
	outReads := make([]float64, heads*width)
	memory := make([]float64, slots*width)
	usage := make([]float64, slots)
	writes := make([]float64, slots)
	precedence := make([]float64, slots)
	links := make([]float64, slots*slots)
	reads := make([]float64, heads*slots)
	nextRead := make([]float64, slots)
	result := make([]float64, heads*width+slots*width+slots+slots+slots+slots*slots+heads*slots)
	for j := 0; j < slots*width; j++ {
		memory[j] = previous[j]
	}
	for j := 0; j < slots; j++ {
		usage[j] = previous[slots*width+j]
	}
	for j := 0; j < slots; j++ {
		writes[j] = previous[slots*width+slots+j]
	}
	for j := 0; j < slots; j++ {
		precedence[j] = previous[slots*width+slots+slots+j]
	}
	for j := 0; j < slots*slots; j++ {
		links[j] = previous[slots*width+slots+slots+slots+j]
	}
	for j := 0; j < heads*slots; j++ {
		reads[j] = previous[slots*width+slots+slots+slots+slots*slots+j]
	}
	// Retention uses the old reads and write weights. Preserve order on equal usages.
	for j := 0; j < slots; j++ {
		retention := 1.0
		for i := 0; i < heads; i++ {
			retention = retention * (1.0 - freeGate[i]*reads[i*slots+j])
		}
		usage[j] = (usage[j] + writes[j] - usage[j]*writes[j]) * retention
	}
	// Normalize cosine scores with a zero score for a zero-norm key or row.
	for j := 0; j < slots; j++ {
		dot := 0.0
		keyNorm := 0.0
		rowNorm := 0.0
		for k := 0; k < width; k++ {
			keyValue := writeKey[k]
			cellValue := memory[j*width+k]
			dot = dot + keyValue*cellValue
			keyNorm = keyNorm + keyValue*keyValue
			rowNorm = rowNorm + cellValue*cellValue
		}
		norm := math.Sqrt(keyNorm * rowNorm)
		scores[j] = 0.0
		if norm > 0.0 {
			scores[j] = writeStrength[0] * (dot / norm)
		}
	}
	peak := scores[0]
	for j := 0; j < slots; j++ {
		if scores[j] > peak {
			peak = scores[j]
		}
	}
	total := 0.0
	for j := 0; j < slots; j++ {
		scores[j] = math.Exp(scores[j] - peak)
		total = total + scores[j]
	}
	writeTotal := 0.0
	for j := 0; j < slots; j++ {
		prefix := 1.0
		for g := 0; g < slots; g++ {
			if usage[g] < usage[j] || (usage[g] == usage[j] && g < j) {
				prefix = prefix * usage[g]
			}
		}
		allocation := (1.0 - usage[j]) * prefix
		writes[j] = gates[0] * (gates[1]*allocation + (1.0-gates[1])*(scores[j]/total))
		writeTotal = writeTotal + writes[j]
		for k := 0; k < width; k++ {
			memory[j*width+k] = memory[j*width+k]*(1.0-writes[j]*erase[k]) + writes[j]*value[k]
		}
	}
	// Advance temporal links before committing the new precedence vector.
	for j := 0; j < slots; j++ {
		for g := 0; g < slots; g++ {
			if j == g {
				links[j*slots+g] = 0.0
			}
			if j != g {
				links[j*slots+g] = (1.0-writes[j]-writes[g])*links[j*slots+g] + writes[j]*precedence[g]
			}
		}
	}
	for j := 0; j < slots; j++ {
		precedence[j] = (1.0-writeTotal)*precedence[j] + writes[j]
	}
	// Traverse both link directions with the old head weights.
	for i := 0; i < heads; i++ {
		for j := 0; j < slots; j++ {
			readDot := 0.0
			readKeyNorm := 0.0
			readRowNorm := 0.0
			for k := 0; k < width; k++ {
				readKeyValue := readKeys[i*width+k]
				readCellValue := memory[j*width+k]
				readDot = readDot + readKeyValue*readCellValue
				readKeyNorm = readKeyNorm + readKeyValue*readKeyValue
				readRowNorm = readRowNorm + readCellValue*readCellValue
			}
			readNorm := math.Sqrt(readKeyNorm * readRowNorm)
			scores[j] = 0.0
			if readNorm > 0.0 {
				scores[j] = readStrength[i] * (readDot / readNorm)
			}
		}
		readPeak := scores[0]
		for j := 0; j < slots; j++ {
			if scores[j] > readPeak {
				readPeak = scores[j]
			}
		}
		readTotal := 0.0
		for j := 0; j < slots; j++ {
			scores[j] = math.Exp(scores[j] - readPeak)
			readTotal = readTotal + scores[j]
		}
		for j := 0; j < slots; j++ {
			forward := 0.0
			backward := 0.0
			for g := 0; g < slots; g++ {
				forward = forward + links[j*slots+g]*reads[i*slots+g]
				backward = backward + links[g*slots+j]*reads[i*slots+g]
			}
			nextRead[j] = modes[i*3]*backward + modes[i*3+1]*(scores[j]/readTotal) + modes[i*3+2]*forward
		}
		for j := 0; j < slots; j++ {
			reads[i*slots+j] = nextRead[j]
		}
		for k := 0; k < width; k++ {
			readSum := 0.0
			for j := 0; j < slots; j++ {
				readSum = readSum + nextRead[j]*memory[j*width+k]
			}
			outReads[i*width+k] = readSum
		}
	}
	for j := 0; j < heads*width; j++ {
		result[j] = outReads[j]
	}
	// Append the complete next state so independent instances never share storage.
	for j := 0; j < slots*width; j++ {
		result[heads*width+j] = memory[j]
	}
	for j := 0; j < slots; j++ {
		result[heads*width+slots*width+j] = usage[j]
	}
	for j := 0; j < slots; j++ {
		result[heads*width+slots*width+slots+j] = writes[j]
	}
	for j := 0; j < slots; j++ {
		result[heads*width+slots*width+slots+slots+j] = precedence[j]
	}
	for j := 0; j < slots*slots; j++ {
		result[heads*width+slots*width+slots+slots+slots+j] = links[j]
	}
	for j := 0; j < heads*slots; j++ {
		result[heads*width+slots*width+slots+slots+slots+slots*slots+j] = reads[j]
	}
	return result
}
