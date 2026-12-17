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

package top

import "math"

// Read external memory and project controller output.
// keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
func AcceleratorTop(h int, n int, m int, p int, d int, keys []float64, memory []float64, projection []float64, direct []float64, hidden []float64) []float64 {
	if h <= 0 || n <= 0 || m <= 0 || p <= 0 || d <= 0 || len(keys) != h*n || len(memory) != m*n || len(projection) != p*h*n || len(direct) != p*d || len(hidden) != d {
		panic("Invalid top dimensions")
	}
	reads := make([]float64, h*n)
	scores := make([]float64, m)
	result := make([]float64, p)
	var peak float64
	var total float64
	var dot float64
	for i := 0; i < h; i++ {
		for j := 0; j < m; j++ {
			dot = 0.0
			for k := 0; k < n; k++ {
				dot = dot + (keys[i*n+k] * memory[j*n+k])
			}
			scores[j] = (dot / math.Sqrt(float64(n)))
		}
		peak = scores[0]
		for j := 0; j < m; j++ {
			if scores[j] > peak {
				peak = scores[j]
			}
		}
		total = 0.0
		for j := 0; j < m; j++ {
			scores[j] = math.Exp((scores[j] - peak))
			total = total + scores[j]
		}
		for j := 0; j < m; j++ {
			for k := 0; k < n; k++ {
				reads[i*n+k] = reads[i*n+k] + ((scores[j] / total) * memory[j*n+k])
			}
		}
	}
	for i := 0; i < p; i++ {
		for j := 0; j < h; j++ {
			for k := 0; k < n; k++ {
				result[i] = result[i] + (projection[(i*h+j)*n+k] * reads[j*n+k])
			}
		}
		for j := 0; j < d; j++ {
			result[i] = result[i] + (direct[i*d+j] * hidden[j])
		}
	}
	return result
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
func AcceleratorTopFrame(inputs int, outputs int, slots int, width int, neurons int, heads int,
	weights []float64, keys []float64, recurrent []float64, projection []float64,
	decoder []float64, bias []float64, data []float64, readout []float64, direct []float64,
	previous []float64) []float64 {
	if inputs > 15 || inputs <= 0 || outputs > 15 || outputs <= 0 || slots > 15 || slots <= 0 ||
		width > 15 || width <= 0 || neurons > 15 || neurons <= 0 || heads > 15 || heads <= 0 ||
		len(weights) != inputs*neurons || len(keys) != heads*neurons*width ||
		len(recurrent) != neurons*neurons || len(projection) != neurons*(3*width+3) ||
		len(decoder) != heads*neurons*(width+5) || len(bias) != neurons || len(data) != inputs ||
		len(readout) != heads*outputs*width || len(direct) != outputs*neurons ||
		len(previous) != neurons+slots*width+slots+slots+slots+slots*slots+heads*slots {
		panic("Invalid frame dimensions")
	}
	scores := make([]float64, slots)
	outReads := make([]float64, heads*width)
	readKeys := make([]float64, heads*width)
	readStrength := make([]float64, heads)
	freeGate := make([]float64, heads)
	modes := make([]float64, heads*3)
	writeKey := make([]float64, width)
	writeStrength := make([]float64, 1)
	erase := make([]float64, width)
	value := make([]float64, width)
	gates := make([]float64, 2)
	xi := make([]float64, 3*width+3)
	rho := make([]float64, heads*(width+5))
	memory := make([]float64, slots*width)
	usage := make([]float64, slots)
	writes := make([]float64, slots)
	precedence := make([]float64, slots)
	links := make([]float64, slots*slots)
	reads := make([]float64, heads*slots)
	nextRead := make([]float64, slots)
	hidden := make([]float64, neurons)
	result := make([]float64, outputs+neurons+slots*width+slots+slots+slots+slots*slots+heads*slots)
	// Decode the previous hidden vector before modifying any recurrent state.
	for s := 0; s < 3*width+3; s++ {
		xiSum := 0.0
		for l := 0; l < neurons; l++ {
			xiSum = xiSum + projection[l*(3*width+3)+s]*previous[l]
		}
		xi[s] = xiSum
	}
	for i := 0; i < heads; i++ {
		for t := 0; t < width+5; t++ {
			rhoSum := 0.0
			for l := 0; l < neurons; l++ {
				rhoSum = rhoSum + decoder[(i*neurons+l)*(width+5)+t]*previous[l]
			}
			rho[i*(width+5)+t] = rhoSum
		}
		modePeak := rho[i*(width+5)]
		for t := 0; t < 3; t++ {
			if modePeak < rho[i*(width+5)+t] {
				modePeak = rho[i*(width+5)+t]
			}
		}
		modeSum := 0.0
		for t := 0; t < 3; t++ {
			modes[i*3+t] = math.Exp(rho[i*(width+5)+t] - modePeak)
			modeSum = modeSum + modes[i*3+t]
		}
		for t := 0; t < 3; t++ {
			modes[i*3+t] = modes[i*3+t] / modeSum
		}
		freeInput := rho[i*(width+5)+3]
		freeDecay := math.Exp(-math.Abs(freeInput))
		freeGate[i] = 1.0 / (1.0 + freeDecay)
		if freeInput < 0.0 {
			freeGate[i] = freeDecay / (1.0 + freeDecay)
		}
		rawRead := rho[i*(width+5)+4]
		readStrength[i] = 1.0 + math.Log(1.0+math.Exp(-math.Abs(rawRead)))
		if rawRead > 0.0 {
			readStrength[i] = readStrength[i] + rawRead
		}
		for k := 0; k < width; k++ {
			readKeys[i*width+k] = rho[i*(width+5)+k+5]
		}
	}
	for t := 0; t < 2; t++ {
		gateInput := xi[t]
		decay := math.Exp(-math.Abs(gateInput))
		gates[t] = 1.0 / (1.0 + decay)
		if gateInput < 0.0 {
			gates[t] = decay / (1.0 + decay)
		}
	}
	rawStrength := xi[2*width+2]
	writeStrength[0] = 1.0 + math.Log(1.0+math.Exp(-math.Abs(rawStrength)))
	if rawStrength > 0.0 {
		writeStrength[0] = writeStrength[0] + rawStrength
	}
	for k := 0; k < width; k++ {
		value[k] = xi[2+k]
		writeKey[k] = xi[2*width+3+k]
		eraseInput := xi[width+2+k]
		eraseDecay := math.Exp(-math.Abs(eraseInput))
		erase[k] = 1.0 / (1.0 + eraseDecay)
		if eraseInput < 0.0 {
			erase[k] = eraseDecay / (1.0 + eraseDecay)
		}
	}
	for j := 0; j < slots*width; j++ {
		memory[j] = previous[neurons+j]
	}
	for j := 0; j < slots; j++ {
		usage[j] = previous[neurons+slots*width+j]
	}
	for j := 0; j < slots; j++ {
		writes[j] = previous[neurons+slots*width+slots+j]
	}
	for j := 0; j < slots; j++ {
		precedence[j] = previous[neurons+slots*width+slots+slots+j]
	}
	for j := 0; j < slots*slots; j++ {
		links[j] = previous[neurons+slots*width+slots+slots+slots+j]
	}
	for j := 0; j < heads*slots; j++ {
		reads[j] = previous[neurons+slots*width+slots+slots+slots+slots*slots+j]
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
	// Evaluate W, K, D, V and U in the same order as the controller.
	for l := 0; l < neurons; l++ {
		activation := bias[l]
		for x := 0; x < inputs; x++ {
			activation = activation + weights[x*neurons+l]*data[x]
		}
		for i := 0; i < heads; i++ {
			for k := 0; k < width; k++ {
				activation = activation + keys[(i*neurons+l)*width+k]*outReads[i*width+k]
			}
		}
		for i := 0; i < heads; i++ {
			for t := 0; t < width+5; t++ {
				activation = activation + decoder[(i*neurons+l)*(width+5)+t]*rho[i*(width+5)+t]
			}
		}
		for s := 0; s < 3*width+3; s++ {
			activation = activation + projection[l*(3*width+3)+s]*xi[s]
		}
		for t := 0; t < neurons; t++ {
			activation = activation + recurrent[l*neurons+t]*previous[t]
		}
		hiddenInput := activation
		hiddenDecay := math.Exp(-math.Abs(hiddenInput))
		hidden[l] = 1.0 / (1.0 + hiddenDecay)
		if hiddenInput < 0.0 {
			hidden[l] = hiddenDecay / (1.0 + hiddenDecay)
		}
	}
	for y := 0; y < outputs; y++ {
		projected := 0.0
		for i := 0; i < heads; i++ {
			for k := 0; k < width; k++ {
				projected = projected + readout[(i*outputs+y)*width+k]*outReads[i*width+k]
			}
		}
		for l := 0; l < neurons; l++ {
			projected = projected + direct[y*neurons+l]*hidden[l]
		}
		result[y] = projected
	}
	// Append the complete next state so independent instances never share storage.
	for j := 0; j < neurons; j++ {
		result[outputs+j] = hidden[j]
	}
	for j := 0; j < slots*width; j++ {
		result[outputs+neurons+j] = memory[j]
	}
	for j := 0; j < slots; j++ {
		result[outputs+neurons+slots*width+j] = usage[j]
	}
	for j := 0; j < slots; j++ {
		result[outputs+neurons+slots*width+slots+j] = writes[j]
	}
	for j := 0; j < slots; j++ {
		result[outputs+neurons+slots*width+slots+slots+j] = precedence[j]
	}
	for j := 0; j < slots*slots; j++ {
		result[outputs+neurons+slots*width+slots+slots+slots+j] = links[j]
	}
	for j := 0; j < heads*slots; j++ {
		result[outputs+neurons+slots*width+slots+slots+slots+slots*slots+j] = reads[j]
	}
	return result
}
