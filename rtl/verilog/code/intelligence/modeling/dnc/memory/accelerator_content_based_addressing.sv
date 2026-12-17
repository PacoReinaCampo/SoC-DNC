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

module accelerator_content_based_addressing #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  K_IN_ENABLE,
  output logic K_OUT_ENABLE,
  input  wire  M_IN_I_ENABLE,
  input  wire  M_IN_J_ENABLE,
  output logic M_OUT_I_ENABLE,
  output logic M_OUT_J_ENABLE,
  output logic C_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_I_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_J_IN,
  input  wire  [DATA_SIZE-1:0] K_IN,
  input  wire  [DATA_SIZE-1:0] BETA_IN,
  input  wire  [DATA_SIZE-1:0] M_IN,
  output logic [DATA_SIZE-1:0] C_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // C = softmax(beta*cosine(k, M)).
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [3:0] {
    STARTER_STATE,
    INPUT_STATE,
    CONTENT_START_STATE,
    CONTENT_COSINE_STATE,
    CONTENT_STORE_STATE,
    CONTENT_FIRST_STATE,
    CONTENT_MAXIMUM_STATE,
    CONTENT_EXPONENT_STATE,
    CONTENT_SUM_STATE,
    CONTENT_DIVIDE_STATE,
    OUTPUT_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_i;
  logic [$clog2(MAX_DIM+1)-1:0] len_j;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM+1)-1:0] count_k;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_m;
  logic [$clog2(MAX_DIM+1)-1:0] pos_m_1;

  dnc_word beta_buf;
  dnc_word content_dot;
  dnc_word content_square;
  dnc_word content_norm;
  dnc_word content_max;
  dnc_word content_total;
  dnc_word k_buf [0:MAX_DIM-1];
  dnc_word m_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word result_buf [0:MAX_DIM-1];
  dnc_word content_score [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      K_OUT_ENABLE <= 1'b0;
      M_OUT_I_ENABLE <= 1'b0;
      M_OUT_J_ENABLE <= 1'b0;
      C_OUT_ENABLE <= 1'b0;
      C_OUT <= ZERO_DATA;
      idx_j <= 0;
      idx_k <= 0;
      len_i <= 0;
      len_j <= 0;
      count_k <= 0;
      count_m <= 0;
      pos_m_1 <= 0;
    end else begin
      READY <= 1'b0;
      K_OUT_ENABLE <= 1'b0;
      M_OUT_I_ENABLE <= 1'b0;
      M_OUT_J_ENABLE <= 1'b0;
      C_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_i <= SIZE_I_IN;
            len_j <= SIZE_J_IN;
            idx_j <= 0;
            idx_k <= 0;
            if (SIZE_I_IN == 0 || SIZE_J_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_k <= 0;
              K_OUT_ENABLE <= 1'b1;
              count_m <= 0;
              pos_m_1 <= 0;
              M_OUT_I_ENABLE <= 1'b1;
              M_OUT_J_ENABLE <= 1'b1;
              beta_buf <= BETA_IN;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_k < len_j && K_IN_ENABLE == 1'b1) begin
            k_buf[count_k] <= K_IN;
            count_k <= count_k + 1;
            if (count_k + 1 < len_j) begin
              K_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_m < len_i*len_j && M_IN_J_ENABLE == 1'b1 && (M_IN_I_ENABLE == 1'b1 || pos_m_1 != 0)) begin
            m_buf[count_m] <= M_IN;
            count_m <= count_m + 1;
            if (count_m + 1 < len_i*len_j) begin
              if (pos_m_1 + 1 == len_j) begin
                M_OUT_I_ENABLE <= 1'b1;
              end
              M_OUT_J_ENABLE <= 1'b1;
            end
            if (pos_m_1 + 1 == len_j) begin
              pos_m_1 <= 0;
            end else begin
              pos_m_1 <= pos_m_1 + 1;
            end
          end
          if (count_k == len_j && count_m == len_i*len_j) begin
            state <= CONTENT_START_STATE;
          end
        end

        CONTENT_START_STATE: begin
          // Content score = strength times cosine similarity.
          content_dot <= ZERO_DATA;
          content_square <= ZERO_DATA;
          content_norm <= ZERO_DATA;
          state <= CONTENT_COSINE_STATE;
        end

        CONTENT_COSINE_STATE: begin
          content_dot <= fp_add(content_dot, fp_mul(k_buf[idx_k], m_buf[int'(idx_j)*int'(len_j) + int'(idx_k)]));
          content_square <= fp_add(content_square, fp_mul(k_buf[idx_k], k_buf[idx_k]));
          content_norm <= fp_add(content_norm, fp_mul(m_buf[int'(idx_j)*int'(len_j) + int'(idx_k)], m_buf[int'(idx_j)*int'(len_j) + int'(idx_k)]));
          if (idx_k + 1 == len_j) begin
            idx_k <= 0;
            state <= CONTENT_STORE_STATE;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        CONTENT_STORE_STATE: begin
          content_score[idx_j] <= fp_mul(beta_buf, fp_div(content_dot, fp_sqrt(fp_mul(content_square, content_norm))));
          if (idx_j + 1 == len_i) begin
            idx_j <= 0;
            state <= CONTENT_FIRST_STATE;
          end else begin
            idx_j <= idx_j + 1;
            state <= CONTENT_START_STATE;
          end
        end

        CONTENT_FIRST_STATE: begin
          content_max <= content_score[0];
          content_total <= ZERO_DATA;
          state <= CONTENT_MAXIMUM_STATE;
        end

        CONTENT_MAXIMUM_STATE: begin
          if (fp_less(content_max, content_score[idx_j])) begin
            content_max <= content_score[idx_j];
          end
          if (idx_j + 1 == len_i) begin
            idx_j <= 0;
            state <= CONTENT_EXPONENT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        CONTENT_EXPONENT_STATE: begin
          content_score[idx_j] <= exp_negative(fp_sub(content_max, content_score[idx_j]));
          if (idx_j + 1 == len_i) begin
            idx_j <= 0;
            state <= CONTENT_SUM_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        CONTENT_SUM_STATE: begin
          content_total <= fp_add(content_total, content_score[idx_j]);
          if (idx_j + 1 == len_i) begin
            idx_j <= 0;
            state <= CONTENT_DIVIDE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        CONTENT_DIVIDE_STATE: begin
          result_buf[idx_j] <= fp_div(content_score[idx_j], content_total);
          if (idx_j + 1 == len_i) begin
            idx_j <= 0;
            state <= OUTPUT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        OUTPUT_STATE: begin
          C_OUT <= result_buf[idx_j];
          C_OUT_ENABLE <= 1'b1;
          if (idx_j + 1 == len_i) begin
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
