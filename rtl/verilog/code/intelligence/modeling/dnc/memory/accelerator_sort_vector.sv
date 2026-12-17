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

module accelerator_sort_vector #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  U_IN_ENABLE,
  output logic U_OUT_ENABLE,
  output logic PHI_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_N_IN,
  input  wire  [DATA_SIZE-1:0] U_IN,
  output logic [DATA_SIZE-1:0] PHI_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // PHI_OUT = argsort(U_IN). Indices are unsigned integers.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    SORT_START_STATE,
    SORT_RANK_STATE,
    SORT_STORE_STATE,
    OUTPUT_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_n;
  logic [$clog2(MAX_DIM+1)-1:0] idx_j;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM+1)-1:0] count_u;

  logic [$clog2(MAX_DIM+1)-1:0] rank_int;
  dnc_word u_buf [0:MAX_DIM-1];
  dnc_word order_buf [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      U_OUT_ENABLE <= 1'b0;
      PHI_OUT_ENABLE <= 1'b0;
      PHI_OUT <= ZERO_DATA;
      idx_j <= 0;
      idx_k <= 0;
      len_n <= 0;
      count_u <= 0;
    end else begin
      READY <= 1'b0;
      U_OUT_ENABLE <= 1'b0;
      PHI_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_n <= SIZE_N_IN;
            idx_j <= 0;
            idx_k <= 0;
            if (SIZE_N_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_u <= 0;
              U_OUT_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_u < len_n && U_IN_ENABLE == 1'b1) begin
            u_buf[count_u] <= U_IN;
            count_u <= count_u + 1;
            if (count_u + 1 < len_n) begin
              U_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_u == len_n) begin
            state <= SORT_START_STATE;
          end
        end

        SORT_START_STATE: begin
          // Stable ascending permutation. Equal usages retain input order.
          rank_int <= 0;
          state <= SORT_RANK_STATE;
        end

        SORT_RANK_STATE: begin
          if (fp_less(u_buf[idx_k], u_buf[idx_j]) || (u_buf[idx_k] == u_buf[idx_j] && idx_k < idx_j)) begin
            rank_int <= rank_int + 1;
          end
          if (idx_k + 1 == len_n) begin
            idx_k <= 0;
            state <= SORT_STORE_STATE;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        SORT_STORE_STATE: begin
          order_buf[rank_int] <= 64'(idx_j);
          if (idx_j + 1 == len_n) begin
            idx_j <= 0;
            state <= OUTPUT_STATE;
          end else begin
            idx_j <= idx_j + 1;
            state <= SORT_START_STATE;
          end
        end

        OUTPUT_STATE: begin
          PHI_OUT <= order_buf[idx_j];
          PHI_OUT_ENABLE <= 1'b1;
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
