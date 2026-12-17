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

module accelerator_write_heads #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  XI_IN_ENABLE,
  output logic XI_OUT_ENABLE,
  output logic K_OUT_ENABLE,
  output logic E_OUT_ENABLE,
  output logic V_OUT_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_S_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_W_IN,
  input  wire  [DATA_SIZE-1:0] XI_IN,
  output logic [DATA_SIZE-1:0] K_OUT,
  output logic [DATA_SIZE-1:0] BETA_OUT,
  output logic [DATA_SIZE-1:0] E_OUT,
  output logic [DATA_SIZE-1:0] V_OUT,
  output logic [DATA_SIZE-1:0] GA_OUT,
  output logic [DATA_SIZE-1:0] GW_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // Decode 3*W+3 interface values. Scalar gates remain stable during vector output.
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [1:0] {
    STARTER_STATE,
    INPUT_STATE,
    WRITE_GATE_STATE,
    WRITE_KEY_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_s;
  logic [$clog2(MAX_DIM+1)-1:0] len_w;
  logic [$clog2(MAX_DIM+1)-1:0] idx_k;
  logic [$clog2(MAX_DIM+1)-1:0] count_xi;

  dnc_word xi_buf [0:MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      XI_OUT_ENABLE <= 1'b0;
      K_OUT_ENABLE <= 1'b0;
      E_OUT_ENABLE <= 1'b0;
      V_OUT_ENABLE <= 1'b0;
      K_OUT <= ZERO_DATA;
      BETA_OUT <= ZERO_DATA;
      E_OUT <= ZERO_DATA;
      V_OUT <= ZERO_DATA;
      GA_OUT <= ZERO_DATA;
      GW_OUT <= ZERO_DATA;
      idx_k <= 0;
      len_s <= 0;
      len_w <= 0;
      count_xi <= 0;
    end else begin
      READY <= 1'b0;
      XI_OUT_ENABLE <= 1'b0;
      K_OUT_ENABLE <= 1'b0;
      E_OUT_ENABLE <= 1'b0;
      V_OUT_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_s <= SIZE_S_IN;
            len_w <= SIZE_W_IN;
            idx_k <= 0;
            if (SIZE_S_IN == 0 || SIZE_W_IN == 0 || SIZE_S_IN < 3*SIZE_W_IN + 3) begin
              READY <= 1'b1;
            end else begin
              count_xi <= 0;
              XI_OUT_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_xi < len_s && XI_IN_ENABLE == 1'b1) begin
            xi_buf[count_xi] <= XI_IN;
            count_xi <= count_xi + 1;
            if (count_xi + 1 < len_s) begin
              XI_OUT_ENABLE <= 1'b1;
            end
          end
          if (count_xi == len_s) begin
            state <= WRITE_GATE_STATE;
          end
        end

        WRITE_GATE_STATE: begin
          // Xi layout: write gate, allocation gate, value, erase, strength, key.
          GW_OUT <= logistic(xi_buf[0]);
          GA_OUT <= logistic(xi_buf[1]);
          BETA_OUT <= oneplus(xi_buf[2 * int'(len_w) + 2]);
          state <= WRITE_KEY_STATE;
        end

        WRITE_KEY_STATE: begin
          V_OUT <= xi_buf[int'(idx_k) + 2];
          E_OUT <= logistic(xi_buf[int'(len_w) + int'(idx_k) + 2]);
          K_OUT <= xi_buf[2 * int'(len_w) + int'(idx_k) + 3];
          V_OUT_ENABLE <= 1'b1;
          E_OUT_ENABLE <= 1'b1;
          K_OUT_ENABLE <= 1'b1;
          if (idx_k + 1 == len_w) begin
            idx_k <= 0;
            state <= STARTER_STATE;
            READY <= 1'b1;
          end else begin
            idx_k <= idx_k + 1;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
