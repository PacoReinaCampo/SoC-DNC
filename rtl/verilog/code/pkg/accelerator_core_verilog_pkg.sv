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
//              Peripheral-NTM for MPSoC                                      //
//              Neural Turing Machine for MPSoC                               //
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

package accelerator_core_verilog_pkg;

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_math_verilog_pkg::*;

  // Binary64 datapath for finite, normal operands. Flush subnormals to zero
  // and saturate overflow. Gate functions use 54 fractional guard bits.
  typedef logic [63:0] dnc_word;
  localparam dnc_word UNIT_Q = 64'h0040000000000000;

  function automatic logic fp_less(input dnc_word a, b);
    if (a[63] != b[63]) return a[63];
    return a[63] ? a > b : a < b;
  endfunction

  function automatic int exponent(input dnc_word a);
    return {21'b0, a[62:52]};
  endfunction

  // Normalize bit 55 and round to nearest, ties to even.
  function automatic dnc_word pack_word(input logic sign_bit, input int power, input dnc_word value);
    dnc_word mantissa;
    int e;
    mantissa = value;
    e = power;
    if (value == 0) return ZERO_DATA;
    if (mantissa[56]) begin
      mantissa[1] |= mantissa[0];
      mantissa >>= 1;
      e++;
    end
    for (int i = 0; i < 55; i++) begin
      if (!mantissa[55]) begin
        mantissa <<= 1;
        e--;
      end
    end
    if (mantissa[2] && (mantissa[3] || |mantissa[1:0])) begin
      mantissa += 8;
      if (mantissa[56]) e++;
    end
    if (e < 1) return ZERO_DATA;
    if (e > 2046) return {sign_bit, 63'h7fefffffffffffff};
    return {sign_bit, e[10:0], mantissa[54:3]};
  endfunction

  function automatic logic [52:0] fraction(input dnc_word a);
    return {1'b1, a[51:0]};
  endfunction

  function automatic dnc_word fp_add(input dnc_word a, b);
    dnc_word hi, lo, x, y;
    int distance;
    hi = a[62:0] >= b[62:0] ? a : b;
    lo = a[62:0] >= b[62:0] ? b : a;
    if (exponent(hi) == 0) return ZERO_DATA;
    distance = exponent(hi) - exponent(lo);
    if (exponent(lo) == 0 || distance > 55) return hi;
    x = {8'b0, fraction(hi), 3'b0};
    y = {8'b0, fraction(lo), 3'b0};
    if (((y >> distance) << distance) != y) y = (y >> distance) | 1;
    else y >>= distance;
    return pack_word(hi[63], exponent(hi), hi[63] == lo[63] ? x + y : x - y);
  endfunction

  function automatic dnc_word fp_sub(input dnc_word a, b);
    return fp_add(a, {~b[63], b[62:0]});
  endfunction

  function automatic dnc_word fp_mul(input dnc_word a, b);
    logic [105:0] product;
    dnc_word m;
    if (exponent(a) == 0 || exponent(b) == 0) return ZERO_DATA;
    product = fraction(a) * fraction(b);
    m = {7'b0, product[105:49]};
    if (|product[48:0]) m[0] = 1;
    return pack_word(a[63] ^ b[63], exponent(a) + exponent(b) - 1023, m);
  endfunction

  // A zero norm contributes zero similarity.
  function automatic dnc_word fp_div(input dnc_word a, b);
    dnc_word rem_q, divisor, quotient;
    if (exponent(a) == 0 || exponent(b) == 0) return ZERO_DATA;
    rem_q = {11'b0, fraction(a)};
    divisor = {11'b0, fraction(b)};
    quotient = 0;
    for (int i = 55; i >= 0; i--) begin
      if (rem_q >= divisor) begin
        quotient[i] = 1;
        rem_q -= divisor;
      end
      rem_q <<= 1;
    end
    if (rem_q != 0) quotient[0] = 1;
    return pack_word(a[63] ^ b[63], exponent(a) - exponent(b) + 1023, quotient);
  endfunction

  function automatic dnc_word fp_sqrt(input dnc_word a);
    logic [111:0] radicand;
    dnc_word rem_q, root, trial;
    if (exponent(a) == 0 || a[63]) return ZERO_DATA;
    radicand = {1'b0, fraction(a), 58'b0};
    if (!a[52]) radicand <<= 1;
    root = 0;
    rem_q = 0;
    for (int i = 55; i >= 0; i--) begin
      rem_q = {rem_q[61:0], radicand[2*i+:2]};
      trial = (root << 2) + 1;
      root <<= 1;
      if (rem_q >= trial) begin
        rem_q -= trial;
        root[0] = 1;
      end
    end
    if (rem_q != 0) root[0] = 1;
    return pack_word(0, (exponent(a)+1023)/2, root);
  endfunction

  // -ln(1 - 2**(-i)) in Q10.54. Each rotation uses one shift and subtraction.
  function automatic dnc_word step_q(input int i);
    case (i)
       1: return 64'h002c5c85fdf473de;
       2: return 64'h001269621134db92;
       3: return 64'h00088bc74113f23e;
       4: return 64'h000421662d678e82;
       5: return 64'h0002082bb13ce888;
       6: return 64'h0001020565893584;
       7: return 64'h00008080abac46f4;
       8: return 64'h000040201565622d;
       9: return 64'h0000200802abab11;
      10: return 64'h0000100200556559;
      11: return 64'h00000800800aabab;
      12: return 64'h0000040020015565;
      13: return 64'h0000020008002aac;
      14: return 64'h0000010002000555;
      15: return 64'h00000080008000ab;
      16: return 64'h0000004000200015;
      17: return 64'h0000002000080003;
      18: return 64'h0000001000020000;
      19: return 64'h0000000800008000;
      20: return 64'h0000000400002000;
      21: return 64'h0000000200000800;
      22: return 64'h0000000100000200;
      23: return 64'h0000000080000080;
      24: return 64'h0000000040000020;
      25: return 64'h0000000020000008;
      26: return 64'h0000000010000002;
      27: return 64'h0000000008000000;
      28: return 64'h0000000004000000;
      29: return 64'h0000000002000000;
      30: return 64'h0000000001000000;
      31: return 64'h0000000000800000;
      32: return 64'h0000000000400000;
      33: return 64'h0000000000200000;
      34: return 64'h0000000000100000;
      35: return 64'h0000000000080000;
      36: return 64'h0000000000040000;
      37: return 64'h0000000000020000;
      38: return 64'h0000000000010000;
      39: return 64'h0000000000008000;
      40: return 64'h0000000000004000;
      41: return 64'h0000000000002000;
      42: return 64'h0000000000001000;
      43: return 64'h0000000000000800;
      44: return 64'h0000000000000400;
      45: return 64'h0000000000000200;
      46: return 64'h0000000000000100;
      47: return 64'h0000000000000080;
      48: return 64'h0000000000000040;
      49: return 64'h0000000000000020;
      50: return 64'h0000000000000010;
      51: return 64'h0000000000000008;
      52: return 64'h0000000000000004;
      53: return 64'h0000000000000002;
      54: return 64'h0000000000000001;
      default: return 0;
    endcase
  endfunction

  function automatic dnc_word decay_q(input dnc_word a);
    dnc_word residual, result;
    if (exponent(a) >= 1029) begin
      residual = 0;
      result = 0;
    end else begin
      residual = {4'b0, fraction(a), 7'b0} >> (1028 - exponent(a));
      result = UNIT_Q;
    end
    for (int i = 6; i >= 0; i--) begin
      if (residual >= (step_q(1) << i)) begin
        residual -= step_q(1) << i;
        result >>= (1 << i);
      end
    end
    for (int i = 2; i <= 54; i++) begin
      for (int j = 0; j < 2; j++) begin
        if (residual >= step_q(i)) begin
          residual -= step_q(i);
          result -= result >> i;
        end
      end
    end
    return result;
  endfunction

  function automatic dnc_word exp_negative(input dnc_word a);
    return pack_word(0, 1024, decay_q(a));
  endfunction

  function automatic dnc_word logistic(input dnc_word a);
    dnc_word decay;
    decay = exp_negative(a);
    return fp_div(a[63] ? decay : ONE_DATA, fp_add(ONE_DATA, decay));
  endfunction

  function automatic dnc_word fp_tanh(input dnc_word a);
    return fp_sub(fp_mul(TWO_DATA, logistic(fp_add(a, a))), ONE_DATA);
  endfunction

  function automatic dnc_word oneplus(input dnc_word a);
    dnc_word residual, result, trial, base;
    base = a[63] ? ONE_DATA : fp_add(ONE_DATA, a);
    residual = UNIT_Q + decay_q(a);
    result = 0;
    for (int i = 1; i <= 54; i++) begin
      for (int j = 0; j < 2; j++) begin
        trial = residual - (residual >> i);
        if (trial >= UNIT_Q) begin
          residual = trial;
          result += step_q(i);
        end
      end
    end
    return fp_add(base, pack_word(0, 1024, result));
  endfunction

endpackage
