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

module accelerator_write_weighting #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  A_IN_ENABLE,
  input  wire  C_IN_ENABLE,
  output logic A_OUT_ENABLE,
  output logic C_OUT_ENABLE,
  output logic W_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] A_IN,
  input  wire  [DATA_SIZE-1:0] C_IN,
  input  wire  [DATA_SIZE-1:0] GA_IN,
  input  wire  [DATA_SIZE-1:0] GW_IN,
  output logic [DATA_SIZE-1:0] W_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // Interpolate allocation and content with the allocation and write gates.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [1:0] {
    STARTER_STATE,
    INPUT_STATE,
    OUTPUT_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] count_a;
  logic [$clog2(MAX_DIM+1)-1:0] count_c;

  dnc_word ga_buf;
  dnc_word gw_buf;
  dnc_word a_buf [0:MAX_DIM-1];
  dnc_word c_buf [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      A_OUT_ENABLE <= 1'b0;
      C_OUT_ENABLE <= 1'b0;
      W_OUT_ENABLE <= 1'b0;
      W_OUT <= ZERO_DATA;
      idx_j <= 0;
      len_n <= 0;
      count_a <= 0;
      count_c <= 0;
    end else begin
      READY <= 1'b0;
      A_OUT_ENABLE <= 1'b0;
      C_OUT_ENABLE <= 1'b0;
      W_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_n <= SIZE_N_IN;
            idx_j <= 0;
            if (SIZE_N_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_a <= 0;
              A_OUT_ENABLE <= 1'b1;
              count_c <= 0;
              C_OUT_ENABLE <= 1'b1;
              ga_buf <= GA_IN;
              gw_buf <= GW_IN;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_a < len_n && A_IN_ENABLE == 1'b1) begin
            a_buf[count_a] <= A_IN;
            count_a <= count_a + 1;
            if (count_a + 1 < len_n) begin
              A_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_c < len_n && C_IN_ENABLE == 1'b1) begin
            c_buf[count_c] <= C_IN;
            count_c <= count_c + 1;
            if (count_c + 1 < len_n) begin
              C_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_a == len_n && count_c == len_n) begin
            state <= OUTPUT_STATE;
          end
        end

        OUTPUT_STATE: begin
          W_OUT <= fp_mul(gw_buf, fp_add(fp_mul(ga_buf, a_buf[idx_j]), fp_mul(fp_sub(ONE_DATA, ga_buf), c_buf[idx_j])));
          W_OUT_ENABLE <= 1'b1;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= STARTER_STATE;
            READY <= 1'b1;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
