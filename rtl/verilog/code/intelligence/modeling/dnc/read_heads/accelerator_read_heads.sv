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

module accelerator_read_heads #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  RHO_IN_I_ENABLE,
  input  wire  RHO_IN_M_ENABLE,
  output logic RHO_OUT_I_ENABLE,
  output logic RHO_OUT_M_ENABLE,
  output logic K_OUT_I_ENABLE,
  output logic K_OUT_K_ENABLE,
  output logic BETA_OUT_ENABLE,
  output logic F_OUT_ENABLE,
  output logic PI_OUT_I_ENABLE,
  output logic PI_OUT_P_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_M_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  wire  [DATA_SIZE-1:0] RHO_IN,
  output logic [DATA_SIZE-1:0] K_OUT,
  output logic [DATA_SIZE-1:0] BETA_OUT,
  output logic [DATA_SIZE-1:0] F_OUT,
  output logic [DATA_SIZE-1:0] PI_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // Decode R rows of W+5 interface values. Softmax is normalized per row.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [3:0] {
    STARTER_STATE,
    INPUT_STATE,
    MODES_START_STATE,
    MODES_MAXIMUM_STATE,
    MODES_EXPONENT_STATE,
    MODES_SUM_STATE,
    MODES_NORMALIZE_STATE,
    MODES_NEXT_STATE,
    READ_KEY_STATE,
    GATES_STATE,
    MODES_STATE,
    KEYS_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_m;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_w;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM+1)-1:0] idx_p;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_rho;
  logic [$clog2(MAX_DIM+1)-1:0] pos_rho_1;

  dnc_word mode_max;
  dnc_word mode_total;
  dnc_word rho_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word pi_buf [0:MAX_DIM*3-1];
  dnc_word f_buf [0:MAX_DIM-1];
  dnc_word beta_read_buf [0:MAX_DIM-1];
  dnc_word k_read_buf [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      RHO_OUT_I_ENABLE <= 1'b0;
      RHO_OUT_M_ENABLE <= 1'b0;
      K_OUT_I_ENABLE <= 1'b0;
      K_OUT_K_ENABLE <= 1'b0;
      BETA_OUT_ENABLE <= 1'b0;
      F_OUT_ENABLE <= 1'b0;
      PI_OUT_I_ENABLE <= 1'b0;
      PI_OUT_P_ENABLE <= 1'b0;
      K_OUT <= ZERO_DATA;
      BETA_OUT <= ZERO_DATA;
      F_OUT <= ZERO_DATA;
      PI_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_k <= 0;
      idx_p <= 0;
      len_m <= 0;
      len_r <= 0;
      len_w <= 0;
      count_rho <= 0;
      pos_rho_1 <= 0;
    end else begin
      READY <= 1'b0;
      RHO_OUT_I_ENABLE <= 1'b0;
      RHO_OUT_M_ENABLE <= 1'b0;
      K_OUT_I_ENABLE <= 1'b0;
      K_OUT_K_ENABLE <= 1'b0;
      BETA_OUT_ENABLE <= 1'b0;
      F_OUT_ENABLE <= 1'b0;
      PI_OUT_I_ENABLE <= 1'b0;
      PI_OUT_P_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_m <= SIZE_M_IN;
            len_r <= SIZE_R_IN;
            len_w <= SIZE_W_IN;
            idx_i <= 0;
            idx_k <= 0;
            idx_p <= 0;
            if (SIZE_M_IN == 0 || SIZE_R_IN == 0 || SIZE_W_IN == 0 || SIZE_M_IN < SIZE_W_IN + 5) begin
              READY <= 1'b1;
            end else begin
              count_rho <= 0;
              pos_rho_1 <= 0;
              RHO_OUT_I_ENABLE <= 1'b1;
              RHO_OUT_M_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_rho < len_r*len_m && RHO_IN_M_ENABLE == 1'b1 && (RHO_IN_I_ENABLE == 1'b1 || pos_rho_1 != 0)) begin
            rho_buf[count_rho] <= RHO_IN;
            count_rho <= count_rho + 1;
            if (count_rho + 1 < len_r*len_m) begin
              if (pos_rho_1 + 1 == len_m) begin
                RHO_OUT_I_ENABLE <= 1'b1;
              end
              RHO_OUT_M_ENABLE <= 1'b1;
            end
            if (pos_rho_1 + 1 == len_m) begin
              pos_rho_1 <= 0;
            end else begin
              pos_rho_1 <= pos_rho_1 + 1;
            end
          end
          if (count_rho == len_r*len_m) begin
            state <= MODES_START_STATE;
          end
        end

        MODES_START_STATE: begin
          // Rho layout per head: three modes, free gate, strength, then key.
          mode_max <= rho_buf[int'(idx_i)*int'(len_m) + 0];
          mode_total <= ZERO_DATA;
          f_buf[idx_i] <= logistic(rho_buf[int'(idx_i)*int'(len_m) + 3]);
          beta_read_buf[idx_i] <= oneplus(rho_buf[int'(idx_i)*int'(len_m) + 4]);
          state <= MODES_MAXIMUM_STATE;
        end

        MODES_MAXIMUM_STATE: begin
          if (fp_less(mode_max, rho_buf[int'(idx_i)*int'(len_m) + int'(idx_p)])) begin
            mode_max <= rho_buf[int'(idx_i)*int'(len_m) + int'(idx_p)];
          end
          if (idx_p + 1 == 3) begin
            idx_p <= 0;
            state <= MODES_EXPONENT_STATE;
          end else begin
            idx_p <= idx_p + 1;
          end
        end

        MODES_EXPONENT_STATE: begin
          pi_buf[int'(idx_i)*3 + int'(idx_p)] <= exp_negative(fp_sub(mode_max, rho_buf[int'(idx_i)*int'(len_m) + int'(idx_p)]));
          if (idx_p + 1 == 3) begin
            idx_p <= 0;
            state <= MODES_SUM_STATE;
          end else begin
            idx_p <= idx_p + 1;
          end
        end

        MODES_SUM_STATE: begin
          mode_total <= fp_add(mode_total, pi_buf[int'(idx_i)*3 + int'(idx_p)]);
          if (idx_p + 1 == 3) begin
            idx_p <= 0;
            state <= MODES_NORMALIZE_STATE;
          end else begin
            idx_p <= idx_p + 1;
          end
        end

        MODES_NORMALIZE_STATE: begin
          pi_buf[int'(idx_i)*3 + int'(idx_p)] <= fp_div(pi_buf[int'(idx_i)*3 + int'(idx_p)], mode_total);
          if (idx_p + 1 == 3) begin
            idx_p <= 0;
            state <= MODES_NEXT_STATE;
          end else begin
            idx_p <= idx_p + 1;
          end
        end

        MODES_NEXT_STATE: begin
          if (idx_i + 1 == len_r) begin
            idx_i <= 0;
            state <= READ_KEY_STATE;
          end else begin
            idx_i <= idx_i + 1;
            state <= MODES_START_STATE;
          end
        end

        READ_KEY_STATE: begin
          k_read_buf[int'(idx_i)*int'(len_w) + int'(idx_k)] <= rho_buf[int'(idx_i)*int'(len_m) + int'(idx_k) + 5];
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= GATES_STATE;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        GATES_STATE: begin
          BETA_OUT <= beta_read_buf[idx_i];
          F_OUT <= f_buf[idx_i];
          BETA_OUT_ENABLE <= 1'b1;
          F_OUT_ENABLE <= 1'b1;
          if (idx_i + 1 == len_r) begin
            idx_i <= 0;
            state <= MODES_STATE;
          end else begin
            idx_i <= idx_i + 1;
          end
        end

        MODES_STATE: begin
          PI_OUT <= pi_buf[int'(idx_i)*3 + int'(idx_p)];
          if (idx_p == 0) begin
            PI_OUT_I_ENABLE <= 1'b1;
          end
          PI_OUT_P_ENABLE <= 1'b1;
          if (idx_p + 1 == 3) begin
            idx_p <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= KEYS_STATE;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_p <= idx_p + 1;
          end
        end

        KEYS_STATE: begin
          K_OUT <= k_read_buf[int'(idx_i)*int'(len_w) + int'(idx_k)];
          if (idx_k == 0) begin
            K_OUT_I_ENABLE <= 1'b1;
          end
          K_OUT_K_ENABLE <= 1'b1;
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= 1'b1;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
