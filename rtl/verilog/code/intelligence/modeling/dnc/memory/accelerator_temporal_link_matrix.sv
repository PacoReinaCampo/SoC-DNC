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

module accelerator_temporal_link_matrix #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  L_IN_G_ENABLE,
  input  wire  L_IN_J_ENABLE,
  input  wire  W_IN_ENABLE,
  input  wire  P_IN_ENABLE,
  output logic W_OUT_ENABLE,
  output logic P_OUT_ENABLE,
  output logic L_OUT_G_ENABLE,
  output logic L_OUT_J_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] L_IN,
  input  wire  [DATA_SIZE-1:0] W_IN,
  input  wire  [DATA_SIZE-1:0] P_IN,
  output logic [DATA_SIZE-1:0] L_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // Update temporal links with zero diagonal. L_OUT enables qualify results.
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
  logic [$clog2(MAX_DIM+1)-1:0] idx_g;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_l;
  logic [$clog2(MAX_DIM+1)-1:0] pos_l_1;
  logic [$clog2(MAX_DIM+1)-1:0] count_w;
  logic [$clog2(MAX_DIM+1)-1:0] count_p;

  dnc_word l_buf [0:MAX_DIM*MAX_DIM-1];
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
      L_OUT_G_ENABLE <= 1'b0;
      L_OUT_J_ENABLE <= 1'b0;
      L_OUT <= ZERO_DATA;
      idx_g <= 0;
      idx_j <= 0;
      len_n <= 0;
      count_l <= 0;
      pos_l_1 <= 0;
      count_w <= 0;
      count_p <= 0;
    end else begin
      READY <= 1'b0;
      W_OUT_ENABLE <= 1'b0;
      P_OUT_ENABLE <= 1'b0;
      L_OUT_G_ENABLE <= 1'b0;
      L_OUT_J_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_n <= SIZE_N_IN;
            idx_g <= 0;
            idx_j <= 0;
            if (SIZE_N_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_l <= 0;
              pos_l_1 <= 0;
              count_w <= 0;
              W_OUT_ENABLE <= 1'b1;
              count_p <= 0;
              P_OUT_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_l < len_n*len_n && L_IN_J_ENABLE == 1'b1 && (L_IN_G_ENABLE == 1'b1 || pos_l_1 != 0)) begin
            l_buf[count_l] <= L_IN;
            count_l <= count_l + 1;
            if (pos_l_1 + 1 == len_n) begin
              pos_l_1 <= 0;
            end else begin
              pos_l_1 <= pos_l_1 + 1;
            end
          end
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
            if (count_p + 1 < len_n) begin
              P_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_l == len_n*len_n && count_w == len_n && count_p == len_n) begin
            state <= OUTPUT_STATE;
          end
        end

        OUTPUT_STATE: begin
          if (idx_g == idx_j) begin
            L_OUT <= ZERO_DATA;
          end else begin
            L_OUT <= fp_add(fp_mul(fp_sub(fp_sub(ONE_DATA, w_buf[idx_g]), w_buf[idx_j]), l_buf[int'(idx_g)*int'(len_n) + int'(idx_j)]), fp_mul(w_buf[idx_g], p_buf[idx_j]));
          end
          if (idx_j == 0) begin
            L_OUT_G_ENABLE <= 1'b1;
          end
          L_OUT_J_ENABLE <= 1'b1;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_g + 1 == len_n) begin
              idx_g <= 0;
              state <= STARTER_STATE;
              READY <= 1'b1;
            end else begin
              idx_g <= idx_g + 1;
            end
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
