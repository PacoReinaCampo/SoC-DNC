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

module accelerator_write_content_weighting #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  input  CLK,
  input  RST,
  input  START,
  output READY,
  input  K_IN_ENABLE,
  output K_OUT_ENABLE,
  input  M_IN_J_ENABLE,
  input  M_IN_K_ENABLE,
  output M_OUT_J_ENABLE,
  output M_OUT_K_ENABLE,
  output C_OUT_ENABLE,
  input  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  [DATA_SIZE-1:0] K_IN,
  input  [DATA_SIZE-1:0] M_IN,
  input  [DATA_SIZE-1:0] BETA_IN,
  output [DATA_SIZE-1:0] C_OUT
);

  accelerator_content_based_addressing #(
    .DATA_SIZE(DATA_SIZE), .CONTROL_SIZE(CONTROL_SIZE)
  ) content (
    .CLK(CLK),
    .RST(RST),
    .START(START),
    .READY(READY),
    .K_IN_ENABLE(K_IN_ENABLE),
    .K_OUT_ENABLE(K_OUT_ENABLE),
    .M_IN_I_ENABLE(M_IN_J_ENABLE),
    .M_IN_J_ENABLE(M_IN_K_ENABLE),
    .M_OUT_I_ENABLE(M_OUT_J_ENABLE),
    .M_OUT_J_ENABLE(M_OUT_K_ENABLE),
    .C_OUT_ENABLE(C_OUT_ENABLE),
    .SIZE_I_IN(SIZE_N_IN),
    .SIZE_J_IN(SIZE_W_IN),
    .K_IN(K_IN),
    .M_IN(M_IN),
    .BETA_IN(BETA_IN),
    .C_OUT(C_OUT)
  );

endmodule
