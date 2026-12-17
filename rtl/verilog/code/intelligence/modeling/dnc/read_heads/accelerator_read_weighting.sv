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

module accelerator_read_weighting #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  PI_IN_I_ENABLE,
  input  wire  PI_IN_P_ENABLE,
  output logic PI_OUT_I_ENABLE,
  output logic PI_OUT_P_ENABLE,
  input  wire  B_IN_I_ENABLE,
  input  wire  B_IN_J_ENABLE,
  output logic B_OUT_I_ENABLE,
  output logic B_OUT_J_ENABLE,
  input  wire  C_IN_I_ENABLE,
  input  wire  C_IN_J_ENABLE,
  output logic C_OUT_I_ENABLE,
  output logic C_OUT_J_ENABLE,
  input  wire  F_IN_I_ENABLE,
  input  wire  F_IN_J_ENABLE,
  output logic F_OUT_I_ENABLE,
  output logic F_OUT_J_ENABLE,
  output logic W_OUT_I_ENABLE,
  output logic W_OUT_J_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] PI_IN,
  input  wire  [DATA_SIZE-1:0] B_IN,
  input  wire  [DATA_SIZE-1:0] C_IN,
  input  wire  [DATA_SIZE-1:0] F_IN,
  output logic [DATA_SIZE-1:0] W_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // Read modes select backward, content and forward weights, respectively.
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
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM*3+1)-1:0] count_pi;
  logic [$clog2(3+1)-1:0] pos_pi_1;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_b;
  logic [$clog2(MAX_DIM+1)-1:0] pos_b_1;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_c;
  logic [$clog2(MAX_DIM+1)-1:0] pos_c_1;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_f;
  logic [$clog2(MAX_DIM+1)-1:0] pos_f_1;

  dnc_word pi_buf [0:MAX_DIM*3-1];
  dnc_word b_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word c_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word f_buf [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      PI_OUT_I_ENABLE <= 1'b0;
      PI_OUT_P_ENABLE <= 1'b0;
      B_OUT_I_ENABLE <= 1'b0;
      B_OUT_J_ENABLE <= 1'b0;
      C_OUT_I_ENABLE <= 1'b0;
      C_OUT_J_ENABLE <= 1'b0;
      F_OUT_I_ENABLE <= 1'b0;
      F_OUT_J_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
      W_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_j <= 0;
      len_r <= 0;
      len_n <= 0;
      count_pi <= 0;
      pos_pi_1 <= 0;
      count_b <= 0;
      pos_b_1 <= 0;
      count_c <= 0;
      pos_c_1 <= 0;
      count_f <= 0;
      pos_f_1 <= 0;
    end else begin
      READY <= 1'b0;
      PI_OUT_I_ENABLE <= 1'b0;
      PI_OUT_P_ENABLE <= 1'b0;
      B_OUT_I_ENABLE <= 1'b0;
      B_OUT_J_ENABLE <= 1'b0;
      C_OUT_I_ENABLE <= 1'b0;
      C_OUT_J_ENABLE <= 1'b0;
      F_OUT_I_ENABLE <= 1'b0;
      F_OUT_J_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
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
              count_pi <= 0;
              pos_pi_1 <= 0;
              PI_OUT_I_ENABLE <= 1'b1;
              PI_OUT_P_ENABLE <= 1'b1;
              count_b <= 0;
              pos_b_1 <= 0;
              B_OUT_I_ENABLE <= 1'b1;
              B_OUT_J_ENABLE <= 1'b1;
              count_c <= 0;
              pos_c_1 <= 0;
              C_OUT_I_ENABLE <= 1'b1;
              C_OUT_J_ENABLE <= 1'b1;
              count_f <= 0;
              pos_f_1 <= 0;
              F_OUT_I_ENABLE <= 1'b1;
              F_OUT_J_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_pi < len_r*3 && PI_IN_P_ENABLE == 1'b1 && (PI_IN_I_ENABLE == 1'b1 || pos_pi_1 != 0)) begin
            pi_buf[count_pi] <= PI_IN;
            count_pi <= count_pi + 1;
            if (count_pi + 1 < len_r*3) begin
              if (pos_pi_1 + 1 == 3) begin
                PI_OUT_I_ENABLE <= 1'b1;
              end
              PI_OUT_P_ENABLE <= 1'b1;
            end
            if (pos_pi_1 + 1 == 3) begin
              pos_pi_1 <= 0;
            end else begin
              pos_pi_1 <= pos_pi_1 + 1;
            end
          end
          if (count_b < len_r*len_n && B_IN_J_ENABLE == 1'b1 && (B_IN_I_ENABLE == 1'b1 || pos_b_1 != 0)) begin
            b_buf[count_b] <= B_IN;
            count_b <= count_b + 1;
            if (count_b + 1 < len_r*len_n) begin
              if (pos_b_1 + 1 == len_n) begin
                B_OUT_I_ENABLE <= 1'b1;
              end
              B_OUT_J_ENABLE <= 1'b1;
            end
            if (pos_b_1 + 1 == len_n) begin
              pos_b_1 <= 0;
            end else begin
              pos_b_1 <= pos_b_1 + 1;
            end
          end
          if (count_c < len_r*len_n && C_IN_J_ENABLE == 1'b1 && (C_IN_I_ENABLE == 1'b1 || pos_c_1 != 0)) begin
            c_buf[count_c] <= C_IN;
            count_c <= count_c + 1;
            if (count_c + 1 < len_r*len_n) begin
              if (pos_c_1 + 1 == len_n) begin
                C_OUT_I_ENABLE <= 1'b1;
              end
              C_OUT_J_ENABLE <= 1'b1;
            end
            if (pos_c_1 + 1 == len_n) begin
              pos_c_1 <= 0;
            end else begin
              pos_c_1 <= pos_c_1 + 1;
            end
          end
          if (count_f < len_r*len_n && F_IN_J_ENABLE == 1'b1 && (F_IN_I_ENABLE == 1'b1 || pos_f_1 != 0)) begin
            f_buf[count_f] <= F_IN;
            count_f <= count_f + 1;
            if (count_f + 1 < len_r*len_n) begin
              if (pos_f_1 + 1 == len_n) begin
                F_OUT_I_ENABLE <= 1'b1;
              end
              F_OUT_J_ENABLE <= 1'b1;
            end
            if (pos_f_1 + 1 == len_n) begin
              pos_f_1 <= 0;
            end else begin
              pos_f_1 <= pos_f_1 + 1;
            end
          end
          if (count_pi == len_r*3 && count_b == len_r*len_n && count_c == len_r*len_n && count_f == len_r*len_n) begin
            state <= OUTPUT_STATE;
          end
        end

        OUTPUT_STATE: begin
          W_OUT <= fp_add(fp_add(fp_mul(pi_buf[int'(idx_i)*3 + 0], b_buf[int'(idx_i)*int'(len_n) + int'(idx_j)]), fp_mul(pi_buf[int'(idx_i)*3 + 1], c_buf[int'(idx_i)*int'(len_n) + int'(idx_j)])), fp_mul(pi_buf[int'(idx_i)*3 + 2], f_buf[int'(idx_i)*int'(len_n) + int'(idx_j)]));
          if (idx_j == 0) begin
            W_OUT_I_ENABLE <= 1'b1;
          end
          W_OUT_J_ENABLE <= 1'b1;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= 1'b1;
            end else begin
              idx_i <= idx_i + 1;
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
