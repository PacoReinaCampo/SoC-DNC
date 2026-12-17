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

module accelerator_memory_retention_vector #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  F_IN_ENABLE,
  output logic F_OUT_ENABLE,
  input  wire  W_IN_I_ENABLE,
  input  wire  W_IN_J_ENABLE,
  output logic W_OUT_I_ENABLE,
  output logic W_OUT_J_ENABLE,
  output logic PSI_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] F_IN,
  input  wire  [DATA_SIZE-1:0] W_IN,
  output logic [DATA_SIZE-1:0] PSI_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // psi[j] = product over i of (1-f[i]*w[i,j]).
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    RETENTION_START_STATE,
    RETENTION_PRODUCT_STATE,
    RETENTION_OUTPUT_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] count_f;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_w;
  logic [$clog2(MAX_DIM+1)-1:0] pos_w_1;

  dnc_word retention;
  dnc_word f_buf [0:MAX_DIM-1];
  dnc_word w_buf [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      F_OUT_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
      PSI_OUT_ENABLE <= 1'b0;
      PSI_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_j <= 0;
      len_r <= 0;
      len_n <= 0;
      count_f <= 0;
      count_w <= 0;
      pos_w_1 <= 0;
    end else begin
      READY <= 1'b0;
      F_OUT_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
      PSI_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_r <= SIZE_R_IN;
            len_n <= SIZE_N_IN;
            idx_i <= 0;
            idx_j <= 0;
            if (SIZE_R_IN == 0 || SIZE_N_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_f <= 0;
              F_OUT_ENABLE <= 1'b1;
              count_w <= 0;
              pos_w_1 <= 0;
              W_OUT_I_ENABLE <= 1'b1;
              W_OUT_J_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_f < len_r && F_IN_ENABLE == 1'b1) begin
            f_buf[count_f] <= F_IN;
            count_f <= count_f + 1;
            if (count_f + 1 < len_r) begin
              F_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_w < len_r*len_n && W_IN_J_ENABLE == 1'b1 && (W_IN_I_ENABLE == 1'b1 || pos_w_1 != 0)) begin
            w_buf[count_w] <= W_IN;
            count_w <= count_w + 1;
            if (count_w + 1 < len_r*len_n) begin
              if (pos_w_1 + 1 == len_n) begin
                W_OUT_I_ENABLE <= 1'b1;
              end
              W_OUT_J_ENABLE <= 1'b1;
            end
            if (pos_w_1 + 1 == len_n) begin
              pos_w_1 <= 0;
            end else begin
              pos_w_1 <= pos_w_1 + 1;
            end
          end
          if (count_f == len_r && count_w == len_r*len_n) begin
            state <= RETENTION_START_STATE;
          end
        end

        RETENTION_START_STATE: begin
          retention <= ONE_DATA;
          state <= RETENTION_PRODUCT_STATE;
        end

        RETENTION_PRODUCT_STATE: begin
          retention <= fp_mul(retention, fp_sub(ONE_DATA, fp_mul(f_buf[idx_i], w_buf[int'(idx_i)*int'(len_n) + int'(idx_j)])));
          if (idx_i + 1 == len_r) begin
            idx_i <= 0;
            state <= RETENTION_OUTPUT_STATE;
          end else begin
            idx_i <= idx_i + 1;
          end
        end

        RETENTION_OUTPUT_STATE: begin
          PSI_OUT <= retention;
          PSI_OUT_ENABLE <= 1'b1;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= STARTER_STATE;
            READY <= 1'b1;
          end else begin
            idx_j <= idx_j + 1;
            state <= RETENTION_START_STATE;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
