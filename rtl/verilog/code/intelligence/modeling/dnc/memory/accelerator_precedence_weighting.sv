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

module accelerator_precedence_weighting #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  W_IN_ENABLE,
  input  wire  P_IN_ENABLE,
  output logic W_OUT_ENABLE,
  output logic P_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] W_IN,
  input  wire  [DATA_SIZE-1:0] P_IN,
  output logic [DATA_SIZE-1:0] P_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // p[j] = (1-sum(w))*p[j]+w[j]. P_OUT_ENABLE qualifies results.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    CLEAR_STATE,
    SUM_STATE,
    OUTPUT_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] count_w;
  logic [$clog2(MAX_DIM+1)-1:0] count_p;

  dnc_word total;
  dnc_word w_buf [0:MAX_DIM-1];
  dnc_word p_buf [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      W_OUT_ENABLE <= 1'b0;
      P_OUT_ENABLE <= 1'b0;
      P_OUT <= ZERO_DATA;
      idx_j <= 0;
      len_n <= 0;
      count_w <= 0;
      count_p <= 0;
    end else begin
      READY <= 1'b0;
      W_OUT_ENABLE <= 1'b0;
      P_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_n <= SIZE_N_IN;
            idx_j <= 0;
            if (SIZE_N_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_w <= 0;
              W_OUT_ENABLE <= 1'b1;
              count_p <= 0;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_w < len_n && W_IN_ENABLE == 1'b1) begin
            w_buf[count_w] <= W_IN;
            count_w <= count_w + 1;
            if (count_w + 1 < len_n) begin
              W_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_p < len_n && P_IN_ENABLE == 1'b1) begin
            p_buf[count_p] <= P_IN;
            count_p <= count_p + 1;
          end
          if (count_w == len_n && count_p == len_n) begin
            state <= CLEAR_STATE;
          end
        end

        CLEAR_STATE: begin
          total <= ZERO_DATA;
          state <= SUM_STATE;
        end

        SUM_STATE: begin
          total <= fp_add(total, w_buf[idx_j]);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= OUTPUT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        OUTPUT_STATE: begin
          P_OUT <= fp_add(fp_mul(fp_sub(ONE_DATA, total), p_buf[idx_j]), w_buf[idx_j]);
          P_OUT_ENABLE <= 1'b1;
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
