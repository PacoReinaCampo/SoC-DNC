////////////////////////////////////////////////////////////////////////////////
//                                            __ _      _     _               //
//                                           / _(_)    | |   | |              //
//                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |              //
//               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |              //
//              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |              //
//               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|              //
//                  | |                                                       //
//                  |_|                                                       //
//                                                                            //
//                                                                            //
//              Peripheral-DNC for MPSoC                                      //
//              Differentiable Neural Computer for MPSoC                      //
//                                                                            //
////////////////////////////////////////////////////////////////////////////////
// Copyright (c) 2020-2021 by the author(s)
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.
//
////////////////////////////////////////////////////////////////////////////////
// Author(s):
//   Paco Reina Campo <pacoreinacampo@queenfield.tech>

package model_dnc_core_verilog_pkg;

  import model_arithmetic_verilog_pkg::*;
  import model_math_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Behavioral arithmetic for the memory and interface streams
  //////////////////////////////////////////////////////////////////////////////

  // Each stream carries binary64 data. Use real values only inside the model.
  typedef logic [63:0] dnc_word;

  function automatic logic fp_less(input dnc_word a, b);
    return $bitstoreal(a) < $bitstoreal(b);
  endfunction

  function automatic dnc_word fp_add(input dnc_word a, b);
    return $realtobits($bitstoreal(a) + $bitstoreal(b));
  endfunction

  function automatic dnc_word fp_sub(input dnc_word a, b);
    return $realtobits($bitstoreal(a) - $bitstoreal(b));
  endfunction

  function automatic dnc_word fp_mul(input dnc_word a, b);
    return $realtobits($bitstoreal(a) * $bitstoreal(b));
  endfunction

  function automatic dnc_word fp_div(input dnc_word a, b);
    // A zero-norm key or memory row has zero cosine similarity.
    if (b[62:0] == 0) return ZERO_DATA;
    return $realtobits($bitstoreal(a) / $bitstoreal(b));
  endfunction

  function automatic dnc_word fp_sqrt(input dnc_word a);
    return $realtobits($sqrt($bitstoreal(a)));
  endfunction

  // Evaluate gates with a nonpositive exponent to avoid overflow.
  function automatic dnc_word exp_negative(input dnc_word a);
    real x;
    x = $bitstoreal(a);
    return $realtobits($exp(x > 0.0 ? -x : x));
  endfunction

  function automatic dnc_word logistic(input dnc_word a);
    return function_scalar_logistic(a);
  endfunction

  function automatic dnc_word oneplus(input dnc_word a);
    return function_scalar_oneplus(a);
  endfunction
endpackage
