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

module accelerator_read_vectors #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  M_IN_J_ENABLE,
  input  wire  M_IN_K_ENABLE,
  output logic M_OUT_J_ENABLE,
  output logic M_OUT_K_ENABLE,
  input  wire  W_IN_I_ENABLE,
  input  wire  W_IN_J_ENABLE,
  output logic W_OUT_I_ENABLE,
  output logic W_OUT_J_ENABLE,
  output logic R_OUT_I_ENABLE,
  output logic R_OUT_K_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  wire  [DATA_SIZE-1:0] M_IN,
  input  wire  [DATA_SIZE-1:0] W_IN,
  output logic [DATA_SIZE-1:0] R_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // r[i,k] = sum over j of w[i,j]*M[j,k].
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    READ_START_STATE,
    READ_SUM_STATE,
    READ_STORE_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] len_w;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_m;
  logic [$clog2(MAX_DIM+1)-1:0] pos_m_1;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_w;
  logic [$clog2(MAX_DIM+1)-1:0] pos_w_1;

  dnc_word acc_read;
  dnc_word m_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word w_buf [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      M_OUT_J_ENABLE <= 1'b0;
      M_OUT_K_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      R_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_j <= 0;
      idx_k <= 0;
      len_r <= 0;
      len_n <= 0;
      len_w <= 0;
      count_m <= 0;
      pos_m_1 <= 0;
      count_w <= 0;
      pos_w_1 <= 0;
    end else begin
      READY <= 1'b0;
      M_OUT_J_ENABLE <= 1'b0;
      M_OUT_K_ENABLE <= 1'b0;
      W_OUT_I_ENABLE <= 1'b0;
      W_OUT_J_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_r <= SIZE_R_IN;
            len_n <= SIZE_N_IN;
            len_w <= SIZE_W_IN;
            idx_i <= 0;
            idx_j <= 0;
            idx_k <= 0;
            if (SIZE_R_IN == 0 || SIZE_N_IN == 0 || SIZE_W_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_m <= 0;
              pos_m_1 <= 0;
              M_OUT_J_ENABLE <= 1'b1;
              M_OUT_K_ENABLE <= 1'b1;
              count_w <= 0;
              pos_w_1 <= 0;
              W_OUT_I_ENABLE <= 1'b1;
              W_OUT_J_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_m < len_n*len_w && M_IN_K_ENABLE == 1'b1 && (M_IN_J_ENABLE == 1'b1 || pos_m_1 != 0)) begin
            m_buf[count_m] <= M_IN;
            count_m <= count_m + 1;
            if (count_m + 1 < len_n*len_w) begin
              if (pos_m_1 + 1 == len_w) begin
                M_OUT_J_ENABLE <= 1'b1;
              end
              M_OUT_K_ENABLE <= 1'b1;
            end
            if (pos_m_1 + 1 == len_w) begin
              pos_m_1 <= 0;
            end else begin
              pos_m_1 <= pos_m_1 + 1;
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
          if (count_m == len_n*len_w && count_w == len_r*len_n) begin
            state <= READ_START_STATE;
          end
        end

        READ_START_STATE: begin
          acc_read <= ZERO_DATA;
          state <= READ_SUM_STATE;
        end

        READ_SUM_STATE: begin
          acc_read <= fp_add(acc_read, fp_mul(w_buf[int'(idx_i)*int'(len_n) + int'(idx_j)], m_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READ_STORE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READ_STORE_STATE: begin
          R_OUT <= acc_read;
          if (idx_k == 0) begin
            R_OUT_I_ENABLE <= 1'b1;
          end
          R_OUT_K_ENABLE <= 1'b1;
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= 1'b1;
            end else begin
              idx_i <= idx_i + 1;
              state <= READ_START_STATE;
            end
          end else begin
            idx_k <= idx_k + 1;
            state <= READ_START_STATE;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
