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

module accelerator_addressing #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  K_READ_IN_I_ENABLE,
  input  wire  K_READ_IN_K_ENABLE,
  output logic K_READ_OUT_I_ENABLE,
  output logic K_READ_OUT_K_ENABLE,
  input  wire  BETA_READ_IN_ENABLE,
  output logic BETA_READ_OUT_ENABLE,
  input  wire  F_READ_IN_ENABLE,
  output logic F_READ_OUT_ENABLE,
  input  wire  PI_READ_IN_I_ENABLE,
  input  wire  PI_READ_IN_P_ENABLE,
  output logic PI_READ_OUT_I_ENABLE,
  output logic PI_READ_OUT_P_ENABLE,
  input  wire  K_WRITE_IN_K_ENABLE,
  input  wire  E_WRITE_IN_K_ENABLE,
  input  wire  V_WRITE_IN_K_ENABLE,
  output logic K_WRITE_OUT_K_ENABLE,
  output logic E_WRITE_OUT_K_ENABLE,
  output logic V_WRITE_OUT_K_ENABLE,
  output logic R_OUT_I_ENABLE,
  output logic R_OUT_K_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  wire  [DATA_SIZE-1:0] K_READ_IN,
  input  wire  [DATA_SIZE-1:0] BETA_READ_IN,
  input  wire  [DATA_SIZE-1:0] F_READ_IN,
  input  wire  [DATA_SIZE-1:0] PI_READ_IN,
  input  wire  [DATA_SIZE-1:0] K_WRITE_IN,
  input  wire  [DATA_SIZE-1:0] BETA_WRITE_IN,
  input  wire  [DATA_SIZE-1:0] E_WRITE_IN,
  input  wire  [DATA_SIZE-1:0] V_WRITE_IN,
  input  wire  [DATA_SIZE-1:0] GA_WRITE_IN,
  input  wire  [DATA_SIZE-1:0] GW_WRITE_IN,
  output logic [DATA_SIZE-1:0] R_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // One recurrent memory step per START. Reset or a dimension change clears the history.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [5:0] {
    STARTER_STATE,
    INPUT_STATE,
    INIT_MEMORY_STATE,
    INIT_LINKS_STATE,
    INIT_USAGE_STATE,
    INIT_READ_STATE,
    USAGE_START_STATE,
    USAGE_RETAIN_STATE,
    USAGE_UPDATE_STATE,
    ALLOCATION_START_STATE,
    ALLOCATION_PRODUCT_STATE,
    ALLOCATION_STORE_STATE,
    WRITE_START_STATE,
    WRITE_COSINE_STATE,
    WRITE_STORE_STATE,
    WRITE_FIRST_STATE,
    WRITE_MAXIMUM_STATE,
    WRITE_EXPONENT_STATE,
    WRITE_SUM_STATE,
    WRITE_DIVIDE_STATE,
    WRITE_WEIGHT_STATE,
    WRITE_MEMORY_STATE,
    LINKS_STATE,
    CLEAR_STATE,
    SUM_STATE,
    PRECEDENCE_STATE,
    FORWARD_START_STATE,
    FORWARD_SUM_STATE,
    FORWARD_STORE_STATE,
    BACKWARD_START_STATE,
    BACKWARD_SUM_STATE,
    BACKWARD_STORE_STATE,
    READ_START_STATE,
    READ_COSINE_STATE,
    READ_STORE_STATE,
    READ_SOFTMAX_FIRST_STATE,
    READ_SOFTMAX_MAXIMUM_STATE,
    READ_SOFTMAX_EXPONENT_STATE,
    READ_SOFTMAX_SUM_STATE,
    READ_SOFTMAX_DIVIDE_STATE,
    READ_SOFTMAX_NEXT_STATE,
    READ_WEIGHT_STATE,
    COMMIT_STATE,
    READOUT_START_STATE,
    READOUT_SUM_STATE,
    READOUT_STORE_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] len_w;
  logic [$clog2(MAX_DIM+1)-1:0] idx_g;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_k_read;
  logic [$clog2(MAX_DIM+1)-1:0] pos_k_read_1;
  logic [$clog2(MAX_DIM+1)-1:0] count_beta_read;
  logic [$clog2(MAX_DIM+1)-1:0] count_f_read;
  logic [$clog2(MAX_DIM*3+1)-1:0] count_pi_read;
  logic [$clog2(3+1)-1:0] pos_pi_read_1;
  logic [$clog2(MAX_DIM+1)-1:0] count_k_write;
  logic [$clog2(MAX_DIM+1)-1:0] count_e_write;
  logic [$clog2(MAX_DIM+1)-1:0] count_v_write;

  dnc_word beta_write_buf;
  dnc_word ga_write_buf;
  dnc_word gw_write_buf;
  dnc_word retention;
  dnc_word product_int;
  dnc_word write_dot;
  dnc_word write_square;
  dnc_word write_norm;
  dnc_word write_max;
  dnc_word write_total;
  dnc_word acc_forward;
  dnc_word acc_backward;
  dnc_word read_dot;
  dnc_word read_square;
  dnc_word read_norm;
  dnc_word read_max;
  dnc_word read_total;
  dnc_word acc_readout;
  logic initialized;
  dnc_word k_read_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word beta_read_buf [0:MAX_DIM-1];
  dnc_word f_read_buf [0:MAX_DIM-1];
  dnc_word pi_read_buf [0:MAX_DIM*3-1];
  dnc_word k_write_buf [0:MAX_DIM-1];
  dnc_word e_write_buf [0:MAX_DIM-1];
  dnc_word v_write_buf [0:MAX_DIM-1];
  dnc_word memory_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word link_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word precedence_buf [0:MAX_DIM-1];
  dnc_word u_buf [0:MAX_DIM-1];
  dnc_word write_buf [0:MAX_DIM-1];
  dnc_word read_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word write_content_buf [0:MAX_DIM-1];
  dnc_word read_content_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word forward_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word backward_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word alloc_buf [0:MAX_DIM-1];
  dnc_word write_score [0:MAX_DIM-1];
  dnc_word read_score [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      K_READ_OUT_I_ENABLE <= 1'b0;
      K_READ_OUT_K_ENABLE <= 1'b0;
      BETA_READ_OUT_ENABLE <= 1'b0;
      F_READ_OUT_ENABLE <= 1'b0;
      PI_READ_OUT_I_ENABLE <= 1'b0;
      PI_READ_OUT_P_ENABLE <= 1'b0;
      K_WRITE_OUT_K_ENABLE <= 1'b0;
      E_WRITE_OUT_K_ENABLE <= 1'b0;
      V_WRITE_OUT_K_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      R_OUT <= ZERO_DATA;
      idx_g <= 0;
      idx_i <= 0;
      idx_j <= 0;
      idx_k <= 0;
      initialized <= 1'b0;
      len_r <= 0;
      len_n <= 0;
      len_w <= 0;
      count_k_read <= 0;
      pos_k_read_1 <= 0;
      count_beta_read <= 0;
      count_f_read <= 0;
      count_pi_read <= 0;
      pos_pi_read_1 <= 0;
      count_k_write <= 0;
      count_e_write <= 0;
      count_v_write <= 0;
    end else begin
      READY <= 1'b0;
      K_READ_OUT_I_ENABLE <= 1'b0;
      K_READ_OUT_K_ENABLE <= 1'b0;
      BETA_READ_OUT_ENABLE <= 1'b0;
      F_READ_OUT_ENABLE <= 1'b0;
      PI_READ_OUT_I_ENABLE <= 1'b0;
      PI_READ_OUT_P_ENABLE <= 1'b0;
      K_WRITE_OUT_K_ENABLE <= 1'b0;
      E_WRITE_OUT_K_ENABLE <= 1'b0;
      V_WRITE_OUT_K_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_r <= SIZE_R_IN;
            len_n <= SIZE_N_IN;
            len_w <= SIZE_W_IN;
            idx_g <= 0;
            idx_i <= 0;
            idx_j <= 0;
            idx_k <= 0;
            if (len_r != SIZE_R_IN || len_n != SIZE_N_IN || len_w != SIZE_W_IN) begin
              initialized <= 1'b0;
            end
            if (SIZE_R_IN == 0 || SIZE_N_IN == 0 || SIZE_W_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_k_read <= 0;
              pos_k_read_1 <= 0;
              K_READ_OUT_I_ENABLE <= 1'b1;
              K_READ_OUT_K_ENABLE <= 1'b1;
              count_beta_read <= 0;
              BETA_READ_OUT_ENABLE <= 1'b1;
              count_f_read <= 0;
              F_READ_OUT_ENABLE <= 1'b1;
              count_pi_read <= 0;
              pos_pi_read_1 <= 0;
              PI_READ_OUT_I_ENABLE <= 1'b1;
              PI_READ_OUT_P_ENABLE <= 1'b1;
              count_k_write <= 0;
              K_WRITE_OUT_K_ENABLE <= 1'b1;
              count_e_write <= 0;
              E_WRITE_OUT_K_ENABLE <= 1'b1;
              count_v_write <= 0;
              V_WRITE_OUT_K_ENABLE <= 1'b1;
              beta_write_buf <= BETA_WRITE_IN;
              ga_write_buf <= GA_WRITE_IN;
              gw_write_buf <= GW_WRITE_IN;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_k_read < len_r*len_w && K_READ_IN_K_ENABLE == 1'b1 && (K_READ_IN_I_ENABLE == 1'b1 || pos_k_read_1 != 0)) begin
            k_read_buf[count_k_read] <= K_READ_IN;
            count_k_read <= count_k_read + 1;
            if (count_k_read + 1 < len_r*len_w) begin
              if (pos_k_read_1 + 1 == len_w) begin
                K_READ_OUT_I_ENABLE <= 1'b1;
              end
              K_READ_OUT_K_ENABLE <= 1'b1;
            end
            if (pos_k_read_1 + 1 == len_w) begin
              pos_k_read_1 <= 0;
            end else begin
              pos_k_read_1 <= pos_k_read_1 + 1;
            end
          end
          if (count_beta_read < len_r && BETA_READ_IN_ENABLE == 1'b1) begin
            beta_read_buf[count_beta_read] <= BETA_READ_IN;
            count_beta_read <= count_beta_read + 1;
            if (count_beta_read + 1 < len_r) begin
              BETA_READ_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_f_read < len_r && F_READ_IN_ENABLE == 1'b1) begin
            f_read_buf[count_f_read] <= F_READ_IN;
            count_f_read <= count_f_read + 1;
            if (count_f_read + 1 < len_r) begin
              F_READ_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_pi_read < len_r*3 && PI_READ_IN_P_ENABLE == 1'b1 && (PI_READ_IN_I_ENABLE == 1'b1 || pos_pi_read_1 != 0)) begin
            pi_read_buf[count_pi_read] <= PI_READ_IN;
            count_pi_read <= count_pi_read + 1;
            if (count_pi_read + 1 < len_r*3) begin
              if (pos_pi_read_1 + 1 == 3) begin
                PI_READ_OUT_I_ENABLE <= 1'b1;
              end
              PI_READ_OUT_P_ENABLE <= 1'b1;
            end
            if (pos_pi_read_1 + 1 == 3) begin
              pos_pi_read_1 <= 0;
            end else begin
              pos_pi_read_1 <= pos_pi_read_1 + 1;
            end
          end
          if (count_k_write < len_w && K_WRITE_IN_K_ENABLE == 1'b1) begin
            k_write_buf[count_k_write] <= K_WRITE_IN;
            count_k_write <= count_k_write + 1;
            if (count_k_write + 1 < len_w) begin
              K_WRITE_OUT_K_ENABLE <= 1'b1;
            end
          end
          if (count_e_write < len_w && E_WRITE_IN_K_ENABLE == 1'b1) begin
            e_write_buf[count_e_write] <= E_WRITE_IN;
            count_e_write <= count_e_write + 1;
            if (count_e_write + 1 < len_w) begin
              E_WRITE_OUT_K_ENABLE <= 1'b1;
            end
          end
          if (count_v_write < len_w && V_WRITE_IN_K_ENABLE == 1'b1) begin
            v_write_buf[count_v_write] <= V_WRITE_IN;
            count_v_write <= count_v_write + 1;
            if (count_v_write + 1 < len_w) begin
              V_WRITE_OUT_K_ENABLE <= 1'b1;
            end
          end
          if (count_k_read == len_r*len_w && count_beta_read == len_r && count_f_read == len_r && count_pi_read == len_r*3 && count_k_write == len_w && count_e_write == len_w && count_v_write == len_w) begin
            state <= INIT_MEMORY_STATE;
          end
        end

        INIT_MEMORY_STATE: begin
          if (initialized == 1'b0) begin
            memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)] <= ZERO_DATA;
          end
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_j + 1 == len_n) begin
              idx_j <= 0;
              state <= INIT_LINKS_STATE;
            end else begin
              idx_j <= idx_j + 1;
            end
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        INIT_LINKS_STATE: begin
          if (initialized == 1'b0) begin
            link_buf[int'(idx_j)*int'(len_n) + int'(idx_g)] <= ZERO_DATA;
          end
          if (idx_g + 1 == len_n) begin
            idx_g <= 0;
            if (idx_j + 1 == len_n) begin
              idx_j <= 0;
              state <= INIT_USAGE_STATE;
            end else begin
              idx_j <= idx_j + 1;
            end
          end else begin
            idx_g <= idx_g + 1;
          end
        end

        INIT_USAGE_STATE: begin
          if (initialized == 1'b0) begin
            u_buf[idx_j] <= ZERO_DATA;
            write_buf[idx_j] <= ZERO_DATA;
            precedence_buf[idx_j] <= ZERO_DATA;
          end
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= INIT_READ_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        INIT_READ_STATE: begin
          if (initialized == 1'b0) begin
            read_buf[int'(idx_i)*int'(len_n) + int'(idx_j)] <= ZERO_DATA;
          end
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= USAGE_START_STATE;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        USAGE_START_STATE: begin
          // Retain usage according to the previous read and write weights.
          retention <= ONE_DATA;
          state <= USAGE_RETAIN_STATE;
        end

        USAGE_RETAIN_STATE: begin
          retention <= fp_mul(retention, fp_sub(ONE_DATA, fp_mul(f_read_buf[idx_i], read_buf[int'(idx_i)*int'(len_n) + int'(idx_j)])));
          if (idx_i + 1 == len_r) begin
            idx_i <= 0;
            state <= USAGE_UPDATE_STATE;
          end else begin
            idx_i <= idx_i + 1;
          end
        end

        USAGE_UPDATE_STATE: begin
          u_buf[idx_j] <= fp_mul(fp_sub(fp_add(u_buf[idx_j], write_buf[idx_j]), fp_mul(u_buf[idx_j], write_buf[idx_j])), retention);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= ALLOCATION_START_STATE;
          end else begin
            idx_j <= idx_j + 1;
            state <= USAGE_START_STATE;
          end
        end

        ALLOCATION_START_STATE: begin
          // Multiply preceding usages directly, with stable tie breaking.
          product_int <= ONE_DATA;
          state <= ALLOCATION_PRODUCT_STATE;
        end

        ALLOCATION_PRODUCT_STATE: begin
          if (fp_less(u_buf[idx_k], u_buf[idx_j]) || (u_buf[idx_k] == u_buf[idx_j] && idx_k < idx_j)) begin
            product_int <= fp_mul(product_int, u_buf[idx_k]);
          end
          if (idx_k + 1 == len_n) begin
            idx_k <= 0;
            state <= ALLOCATION_STORE_STATE;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        ALLOCATION_STORE_STATE: begin
          alloc_buf[idx_j] <= fp_mul(fp_sub(ONE_DATA, u_buf[idx_j]), product_int);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_START_STATE;
          end else begin
            idx_j <= idx_j + 1;
            state <= ALLOCATION_START_STATE;
          end
        end

        WRITE_START_STATE: begin
          // Content score = strength times cosine similarity.
          write_dot <= ZERO_DATA;
          write_square <= ZERO_DATA;
          write_norm <= ZERO_DATA;
          state <= WRITE_COSINE_STATE;
        end

        WRITE_COSINE_STATE: begin
          write_dot <= fp_add(write_dot, fp_mul(k_write_buf[idx_k], memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          write_square <= fp_add(write_square, fp_mul(k_write_buf[idx_k], k_write_buf[idx_k]));
          write_norm <= fp_add(write_norm, fp_mul(memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)], memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            state <= WRITE_STORE_STATE;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        WRITE_STORE_STATE: begin
          write_score[idx_j] <= fp_mul(beta_write_buf, fp_div(write_dot, fp_sqrt(fp_mul(write_square, write_norm))));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_FIRST_STATE;
          end else begin
            idx_j <= idx_j + 1;
            state <= WRITE_START_STATE;
          end
        end

        WRITE_FIRST_STATE: begin
          write_max <= write_score[0];
          write_total <= ZERO_DATA;
          state <= WRITE_MAXIMUM_STATE;
        end

        WRITE_MAXIMUM_STATE: begin
          if (fp_less(write_max, write_score[idx_j])) begin
            write_max <= write_score[idx_j];
          end
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_EXPONENT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        WRITE_EXPONENT_STATE: begin
          write_score[idx_j] <= exp_negative(fp_sub(write_max, write_score[idx_j]));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_SUM_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        WRITE_SUM_STATE: begin
          write_total <= fp_add(write_total, write_score[idx_j]);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_DIVIDE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        WRITE_DIVIDE_STATE: begin
          write_content_buf[idx_j] <= fp_div(write_score[idx_j], write_total);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_WEIGHT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        WRITE_WEIGHT_STATE: begin
          write_buf[idx_j] <= fp_mul(gw_write_buf, fp_add(fp_mul(ga_write_buf, alloc_buf[idx_j]), fp_mul(fp_sub(ONE_DATA, ga_write_buf), write_content_buf[idx_j])));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= WRITE_MEMORY_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        WRITE_MEMORY_STATE: begin
          memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)] <= fp_add(fp_mul(memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)], fp_sub(ONE_DATA, fp_mul(write_buf[idx_j], e_write_buf[idx_k]))), fp_mul(write_buf[idx_j], v_write_buf[idx_k]));
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_j + 1 == len_n) begin
              idx_j <= 0;
              state <= LINKS_STATE;
            end else begin
              idx_j <= idx_j + 1;
            end
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        LINKS_STATE: begin
          // Use the previous precedence vector, then advance it.
          if (idx_g == idx_j) begin
            link_buf[int'(idx_g)*int'(len_n) + int'(idx_j)] <= ZERO_DATA;
          end else begin
            link_buf[int'(idx_g)*int'(len_n) + int'(idx_j)] <= fp_add(fp_mul(fp_sub(fp_sub(ONE_DATA, write_buf[idx_g]), write_buf[idx_j]), link_buf[int'(idx_g)*int'(len_n) + int'(idx_j)]), fp_mul(write_buf[idx_g], precedence_buf[idx_j]));
          end
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_g + 1 == len_n) begin
              idx_g <= 0;
              state <= CLEAR_STATE;
            end else begin
              idx_g <= idx_g + 1;
            end
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        CLEAR_STATE: begin
          write_total <= ZERO_DATA;
          state <= SUM_STATE;
        end

        SUM_STATE: begin
          write_total <= fp_add(write_total, write_buf[idx_j]);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= PRECEDENCE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        PRECEDENCE_STATE: begin
          precedence_buf[idx_j] <= fp_add(fp_mul(fp_sub(ONE_DATA, write_total), precedence_buf[idx_j]), write_buf[idx_j]);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= FORWARD_START_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        FORWARD_START_STATE: begin
          acc_forward <= ZERO_DATA;
          state <= FORWARD_SUM_STATE;
        end

        FORWARD_SUM_STATE: begin
          acc_forward <= fp_add(acc_forward, fp_mul(link_buf[int'(idx_j)*int'(len_n) + int'(idx_g)], read_buf[int'(idx_i)*int'(len_n) + int'(idx_g)]));
          if (idx_g + 1 == len_n) begin
            idx_g <= 0;
            state <= FORWARD_STORE_STATE;
          end else begin
            idx_g <= idx_g + 1;
          end
        end

        FORWARD_STORE_STATE: begin
          forward_buf[int'(idx_i)*int'(len_n) + int'(idx_j)] <= acc_forward;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= BACKWARD_START_STATE;
            end else begin
              idx_i <= idx_i + 1;
              state <= FORWARD_START_STATE;
            end
          end else begin
            idx_j <= idx_j + 1;
            state <= FORWARD_START_STATE;
          end
        end

        BACKWARD_START_STATE: begin
          acc_backward <= ZERO_DATA;
          state <= BACKWARD_SUM_STATE;
        end

        BACKWARD_SUM_STATE: begin
          acc_backward <= fp_add(acc_backward, fp_mul(link_buf[int'(idx_g)*int'(len_n) + int'(idx_j)], read_buf[int'(idx_i)*int'(len_n) + int'(idx_g)]));
          if (idx_g + 1 == len_n) begin
            idx_g <= 0;
            state <= BACKWARD_STORE_STATE;
          end else begin
            idx_g <= idx_g + 1;
          end
        end

        BACKWARD_STORE_STATE: begin
          backward_buf[int'(idx_i)*int'(len_n) + int'(idx_j)] <= acc_backward;
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= READ_START_STATE;
            end else begin
              idx_i <= idx_i + 1;
              state <= BACKWARD_START_STATE;
            end
          end else begin
            idx_j <= idx_j + 1;
            state <= BACKWARD_START_STATE;
          end
        end

        READ_START_STATE: begin
          // Content score = strength times cosine similarity.
          read_dot <= ZERO_DATA;
          read_square <= ZERO_DATA;
          read_norm <= ZERO_DATA;
          state <= READ_COSINE_STATE;
        end

        READ_COSINE_STATE: begin
          read_dot <= fp_add(read_dot, fp_mul(k_read_buf[int'(idx_i)*int'(len_w) + int'(idx_k)], memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          read_square <= fp_add(read_square, fp_mul(k_read_buf[int'(idx_i)*int'(len_w) + int'(idx_k)], k_read_buf[int'(idx_i)*int'(len_w) + int'(idx_k)]));
          read_norm <= fp_add(read_norm, fp_mul(memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)], memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            state <= READ_STORE_STATE;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        READ_STORE_STATE: begin
          read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))] <= fp_mul(beta_read_buf[idx_i], fp_div(read_dot, fp_sqrt(fp_mul(read_square, read_norm))));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= READ_SOFTMAX_FIRST_STATE;
            end else begin
              idx_i <= idx_i + 1;
              state <= READ_START_STATE;
            end
          end else begin
            idx_j <= idx_j + 1;
            state <= READ_START_STATE;
          end
        end

        READ_SOFTMAX_FIRST_STATE: begin
          read_max <= read_score[(int'(idx_i)*int'(len_n) + 0)];
          read_total <= ZERO_DATA;
          state <= READ_SOFTMAX_MAXIMUM_STATE;
        end

        READ_SOFTMAX_MAXIMUM_STATE: begin
          if (fp_less(read_max, read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))])) begin
            read_max <= read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))];
          end
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READ_SOFTMAX_EXPONENT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READ_SOFTMAX_EXPONENT_STATE: begin
          read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))] <= exp_negative(fp_sub(read_max, read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))]));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READ_SOFTMAX_SUM_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READ_SOFTMAX_SUM_STATE: begin
          read_total <= fp_add(read_total, read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))]);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READ_SOFTMAX_DIVIDE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READ_SOFTMAX_DIVIDE_STATE: begin
          read_content_buf[int'(idx_i)*int'(len_n) + int'(idx_j)] <= fp_div(read_score[(int'(idx_i)*int'(len_n) + int'(idx_j))], read_total);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READ_SOFTMAX_NEXT_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READ_SOFTMAX_NEXT_STATE: begin
          if (idx_i + 1 == len_r) begin
            idx_i <= 0;
            state <= READ_WEIGHT_STATE;
          end else begin
            idx_i <= idx_i + 1;
            state <= READ_SOFTMAX_FIRST_STATE;
          end
        end

        READ_WEIGHT_STATE: begin
          read_buf[int'(idx_i)*int'(len_n) + int'(idx_j)] <= fp_add(fp_add(fp_mul(pi_read_buf[int'(idx_i)*3 + 0], backward_buf[int'(idx_i)*int'(len_n) + int'(idx_j)]), fp_mul(pi_read_buf[int'(idx_i)*3 + 1], read_content_buf[int'(idx_i)*int'(len_n) + int'(idx_j)])), fp_mul(pi_read_buf[int'(idx_i)*3 + 2], forward_buf[int'(idx_i)*int'(len_n) + int'(idx_j)]));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= COMMIT_STATE;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        COMMIT_STATE: begin
          initialized <= 1'b1;
          state <= READOUT_START_STATE;
        end

        READOUT_START_STATE: begin
          acc_readout <= ZERO_DATA;
          state <= READOUT_SUM_STATE;
        end

        READOUT_SUM_STATE: begin
          acc_readout <= fp_add(acc_readout, fp_mul(read_buf[int'(idx_i)*int'(len_n) + int'(idx_j)], memory_buf[int'(idx_j)*int'(len_w) + int'(idx_k)]));
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= READOUT_STORE_STATE;
          end else begin
            idx_j <= idx_j + 1;
          end
        end

        READOUT_STORE_STATE: begin
          R_OUT <= acc_readout;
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
              state <= READOUT_START_STATE;
            end
          end else begin
            idx_k <= idx_k + 1;
            state <= READOUT_START_STATE;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
