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

#pragma once

#include <stdbool.h>
#include <stddef.h>

// Row-major arrays. Provide disjoint output storage. False indicates an invalid input.

// Combine content addressing with usage-based write allocation.
// keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
bool dnc_modeling_dnc_memory_addressing(size_t n, size_t m, const double *keys, double strength,
                                       const double *memory, const double *usage, double allocation_gate,
                                       double write_gate, double *result);

// PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
// Gates are write then allocation. Modes are backward, content, forward.
// Return the head read vectors followed by the next state.
// State order: memory, usage, write weights, precedence, links, read weights.
// Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
// readKeys[heads * width], readStrength[heads], freeGate[heads], modes[heads * 3],
// writeKey[width], writeStrength[1], erase[width], value[width], gates[2], previous[slots *
// width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
// slots * width + slots + slots + slots + slots * slots + heads * slots].
bool accelerator_addressing_frame(size_t slots, size_t width, size_t heads, const double *readKeys,
    const double *readStrength, const double *freeGate, const double *modes,
    const double *writeKey, const double *writeStrength, const double *erase, const double *value,
    const double *gates, const double *previous, double *result);
