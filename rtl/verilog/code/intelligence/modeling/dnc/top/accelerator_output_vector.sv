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

module accelerator_output_vector #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  P_IN_I_ENABLE,
  input  wire  P_IN_Y_ENABLE,
  input  wire  P_IN_K_ENABLE,
  output logic P_OUT_I_ENABLE,
  output logic P_OUT_Y_ENABLE,
  output logic P_OUT_K_ENABLE,
  input  wire  R_IN_I_ENABLE,
  input  wire  R_IN_K_ENABLE,
  output logic R_OUT_I_ENABLE,
  output logic R_OUT_K_ENABLE,
  input  wire  Q_IN_Y_ENABLE,
  input  wire  Q_IN_L_ENABLE,
  output logic Q_OUT_Y_ENABLE,
  output logic Q_OUT_L_ENABLE,
  input  wire  H_IN_ENABLE,
  output logic H_OUT_ENABLE,
  output logic Y_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_Y_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_L_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [DATA_SIZE-1:0] P_IN,
  input  wire  [DATA_SIZE-1:0] R_IN,
  input  wire  [DATA_SIZE-1:0] Q_IN,
  input  wire  [DATA_SIZE-1:0] H_IN,
  output logic [DATA_SIZE-1:0] Y_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // y = P*r + Q*h.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    OUTPUT_START_STATE,
    OUTPUT_READ_STATE,
    OUTPUT_HIDDEN_STATE,
    OUTPUT_VALID_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_y;
  logic [$clog2(MAX_DIM+1)-1:0] len_l;
  logic [$clog2(MAX_DIM+1)-1:0] len_w;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM+1)-1:0] idx_l;
  logic [$clog2(MAX_DIM+1)-1:0] idx_y;
  logic [$clog2(MAX_DIM*MAX_DIM*MAX_DIM+1)-1:0] count_p;
  logic [$clog2(MAX_DIM+1)-1:0] pos_p_1;
  logic [$clog2(MAX_DIM+1)-1:0] pos_p_2;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_r;
  logic [$clog2(MAX_DIM+1)-1:0] pos_r_1;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_q;
  logic [$clog2(MAX_DIM+1)-1:0] pos_q_1;
  logic [$clog2(MAX_DIM+1)-1:0] count_h;

  dnc_word projection;
  dnc_word p_buf [0:MAX_DIM*MAX_DIM*MAX_DIM-1];
  dnc_word r_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word q_buf [0:MAX_DIM*MAX_DIM-1];
  dnc_word h_buf [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      P_OUT_I_ENABLE <= 1'b0;
      P_OUT_Y_ENABLE <= 1'b0;
      P_OUT_K_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      Q_OUT_Y_ENABLE <= 1'b0;
      Q_OUT_L_ENABLE <= 1'b0;
      H_OUT_ENABLE <= 1'b0;
      Y_OUT_ENABLE <= 1'b0;
      Y_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_k <= 0;
      idx_l <= 0;
      idx_y <= 0;
      len_y <= 0;
      len_l <= 0;
      len_w <= 0;
      len_r <= 0;
      count_p <= 0;
      pos_p_1 <= 0;
      pos_p_2 <= 0;
      count_r <= 0;
      pos_r_1 <= 0;
      count_q <= 0;
      pos_q_1 <= 0;
      count_h <= 0;
    end else begin
      READY <= 1'b0;
      P_OUT_I_ENABLE <= 1'b0;
      P_OUT_Y_ENABLE <= 1'b0;
      P_OUT_K_ENABLE <= 1'b0;
      R_OUT_I_ENABLE <= 1'b0;
      R_OUT_K_ENABLE <= 1'b0;
      Q_OUT_Y_ENABLE <= 1'b0;
      Q_OUT_L_ENABLE <= 1'b0;
      H_OUT_ENABLE <= 1'b0;
      Y_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_y <= SIZE_Y_IN;
            len_l <= SIZE_L_IN;
            len_w <= SIZE_W_IN;
            len_r <= SIZE_R_IN;
            idx_i <= 0;
            idx_k <= 0;
            idx_l <= 0;
            idx_y <= 0;
            if (SIZE_Y_IN == 0 || SIZE_L_IN == 0 || SIZE_W_IN == 0 || SIZE_R_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_p <= 0;
              pos_p_1 <= 0;
              pos_p_2 <= 0;
              P_OUT_I_ENABLE <= 1'b1;
              P_OUT_Y_ENABLE <= 1'b1;
              P_OUT_K_ENABLE <= 1'b1;
              count_r <= 0;
              pos_r_1 <= 0;
              R_OUT_I_ENABLE <= 1'b1;
              R_OUT_K_ENABLE <= 1'b1;
              count_q <= 0;
              pos_q_1 <= 0;
              Q_OUT_Y_ENABLE <= 1'b1;
              Q_OUT_L_ENABLE <= 1'b1;
              count_h <= 0;
              H_OUT_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_p < len_r*len_y*len_w && P_IN_K_ENABLE == 1'b1 && (P_IN_I_ENABLE == 1'b1 || pos_p_1 != 0 || pos_p_2 != 0) && (P_IN_Y_ENABLE == 1'b1 || pos_p_2 != 0)) begin
            p_buf[count_p] <= P_IN;
            count_p <= count_p + 1;
            if (count_p + 1 < len_r*len_y*len_w) begin
              if (pos_p_1 + 1 == len_y && pos_p_2 + 1 == len_w) begin
                P_OUT_I_ENABLE <= 1'b1;
              end
              if (pos_p_2 + 1 == len_w) begin
                P_OUT_Y_ENABLE <= 1'b1;
              end
              P_OUT_K_ENABLE <= 1'b1;
            end
            if (pos_p_2 + 1 == len_w) begin
              pos_p_2 <= 0;
              if (pos_p_1 + 1 == len_y) begin
                pos_p_1 <= 0;
              end else begin
                pos_p_1 <= pos_p_1 + 1;
              end
            end else begin
              pos_p_2 <= pos_p_2 + 1;
            end
          end
          if (count_r < len_r*len_w && R_IN_K_ENABLE == 1'b1 && (R_IN_I_ENABLE == 1'b1 || pos_r_1 != 0)) begin
            r_buf[count_r] <= R_IN;
            count_r <= count_r + 1;
            if (count_r + 1 < len_r*len_w) begin
              if (pos_r_1 + 1 == len_w) begin
                R_OUT_I_ENABLE <= 1'b1;
              end
              R_OUT_K_ENABLE <= 1'b1;
            end
            if (pos_r_1 + 1 == len_w) begin
              pos_r_1 <= 0;
            end else begin
              pos_r_1 <= pos_r_1 + 1;
            end
          end
          if (count_q < len_y*len_l && Q_IN_L_ENABLE == 1'b1 && (Q_IN_Y_ENABLE == 1'b1 || pos_q_1 != 0)) begin
            q_buf[count_q] <= Q_IN;
            count_q <= count_q + 1;
            if (count_q + 1 < len_y*len_l) begin
              if (pos_q_1 + 1 == len_l) begin
                Q_OUT_Y_ENABLE <= 1'b1;
              end
              Q_OUT_L_ENABLE <= 1'b1;
            end
            if (pos_q_1 + 1 == len_l) begin
              pos_q_1 <= 0;
            end else begin
              pos_q_1 <= pos_q_1 + 1;
            end
          end
          if (count_h < len_l && H_IN_ENABLE == 1'b1) begin
            h_buf[count_h] <= H_IN;
            count_h <= count_h + 1;
            if (count_h + 1 < len_l) begin
              H_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_p == len_r*len_y*len_w && count_r == len_r*len_w && count_q == len_y*len_l && count_h == len_l) begin
            state <= OUTPUT_START_STATE;
          end
        end

        OUTPUT_START_STATE: begin
          // Project the read vectors and hidden state.
          projection <= ZERO_DATA;
          state <= OUTPUT_READ_STATE;
        end

        OUTPUT_READ_STATE: begin
          projection <= fp_add(projection, fp_mul(p_buf[(int'(idx_i)*int'(len_y) + int'(idx_y))*int'(len_w) + int'(idx_k)], r_buf[int'(idx_i)*int'(len_w) + int'(idx_k)]));
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= OUTPUT_HIDDEN_STATE;
            end else begin
              idx_i <= idx_i + 1;
            end
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        OUTPUT_HIDDEN_STATE: begin
          projection <= fp_add(projection, fp_mul(q_buf[int'(idx_y)*int'(len_l) + int'(idx_l)], h_buf[idx_l]));
          if (idx_l + 1 == len_l) begin
            idx_l <= 0;
            state <= OUTPUT_VALID_STATE;
          end else begin
            idx_l <= idx_l + 1;
          end
        end

        OUTPUT_VALID_STATE: begin
          Y_OUT <= projection;
          Y_OUT_ENABLE <= 1'b1;
          if (idx_y + 1 == len_y) begin
            idx_y <= 0;
            state <= STARTER_STATE;
            READY <= 1'b1;
          end else begin
            idx_y <= idx_y + 1;
            state <= OUTPUT_START_STATE;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
