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

module accelerator_interface_matrix #(
  parameter DATA_SIZE    = 64,
  parameter CONTROL_SIZE = 4
) (
  // GLOBAL
  input  wire  CLK,
  input  wire  RST,

  // CONTROL
  input  wire  START,
  output logic READY,
  input  wire  U_IN_I_ENABLE,
  input  wire  U_IN_M_ENABLE,
  input  wire  U_IN_L_ENABLE,
  output logic U_OUT_I_ENABLE,
  output logic U_OUT_M_ENABLE,
  output logic U_OUT_L_ENABLE,
  input  wire  H_IN_I_ENABLE,
  input  wire  H_IN_L_ENABLE,
  output logic H_OUT_I_ENABLE,
  output logic H_OUT_L_ENABLE,
  output logic RHO_OUT_I_ENABLE,
  output logic RHO_OUT_M_ENABLE,

  // DATA
  input  wire  [CONTROL_SIZE-1:0] SIZE_M_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_R_IN,
  input  wire  [CONTROL_SIZE-1:0] SIZE_L_IN,
  input  wire  [DATA_SIZE-1:0] U_IN,
  input  wire  [DATA_SIZE-1:0] H_IN,
  output logic [DATA_SIZE-1:0] RHO_OUT
);

  import accelerator_arithmetic_verilog_pkg::*;
  import accelerator_core_verilog_pkg::*;

  //////////////////////////////////////////////////////////////////////////////
  // Functionality
  //////////////////////////////////////////////////////////////////////////////

  // rho[i,m] = sum over l of U[i,m,l]*h[i,l].
  // Dimensions and scalar inputs are latched on START. Each request accepts one sample.

  //////////////////////////////////////////////////////////////////////////////
  // Types
  //////////////////////////////////////////////////////////////////////////////

  localparam integer MAX_DIM = 2**CONTROL_SIZE-1;
  typedef enum logic [2:0] {
    STARTER_STATE,
    INPUT_STATE,
    INTERFACE_START_STATE,
    INTERFACE_SUM_STATE,
    INTERFACE_STORE_STATE
  } controller_fsm;

  //////////////////////////////////////////////////////////////////////////////
  // Signals
  //////////////////////////////////////////////////////////////////////////////

  controller_fsm state;
  logic [$clog2(MAX_DIM+1)-1:0] len_m;
  logic [$clog2(MAX_DIM+1)-1:0] len_r;
  logic [$clog2(MAX_DIM+1)-1:0] len_l;
  logic [$clog2(MAX_DIM+1)-1:0] idx_i;
  logic [$clog2(MAX_DIM+1)-1:0] idx_l;
  logic [$clog2(MAX_DIM+1)-1:0] idx_m;
  logic [$clog2(MAX_DIM*MAX_DIM*MAX_DIM+1)-1:0] count_u;
  logic [$clog2(MAX_DIM+1)-1:0] pos_u_1;
  logic [$clog2(MAX_DIM+1)-1:0] pos_u_2;
  logic [$clog2(MAX_DIM*MAX_DIM+1)-1:0] count_h;
  logic [$clog2(MAX_DIM+1)-1:0] pos_h_1;

  dnc_word acc_interface;
  dnc_word u_buf [0:MAX_DIM*MAX_DIM*MAX_DIM-1];
  dnc_word h_buf [0:MAX_DIM*MAX_DIM-1];

  //////////////////////////////////////////////////////////////////////////////
  // Body
  //////////////////////////////////////////////////////////////////////////////

  always @(posedge CLK or negedge RST) begin : ctrl_fsm
    if (RST == 1'b0) begin
      state <= STARTER_STATE;
      READY <= 1'b0;
      U_OUT_I_ENABLE <= 1'b0;
      U_OUT_M_ENABLE <= 1'b0;
      U_OUT_L_ENABLE <= 1'b0;
      H_OUT_I_ENABLE <= 1'b0;
      H_OUT_L_ENABLE <= 1'b0;
      RHO_OUT_I_ENABLE <= 1'b0;
      RHO_OUT_M_ENABLE <= 1'b0;
      RHO_OUT <= ZERO_DATA;
      idx_i <= 0;
      idx_l <= 0;
      idx_m <= 0;
      len_m <= 0;
      len_r <= 0;
      len_l <= 0;
      count_u <= 0;
      pos_u_1 <= 0;
      pos_u_2 <= 0;
      count_h <= 0;
      pos_h_1 <= 0;
    end else begin
      READY <= 1'b0;
      U_OUT_I_ENABLE <= 1'b0;
      U_OUT_M_ENABLE <= 1'b0;
      U_OUT_L_ENABLE <= 1'b0;
      H_OUT_I_ENABLE <= 1'b0;
      H_OUT_L_ENABLE <= 1'b0;
      RHO_OUT_I_ENABLE <= 1'b0;
      RHO_OUT_M_ENABLE <= 1'b0;
      case (state)

        STARTER_STATE: begin
          if (START == 1'b1) begin
            len_m <= SIZE_M_IN;
            len_r <= SIZE_R_IN;
            len_l <= SIZE_L_IN;
            idx_i <= 0;
            idx_l <= 0;
            idx_m <= 0;
            if (SIZE_M_IN == 0 || SIZE_R_IN == 0 || SIZE_L_IN == 0) begin
              READY <= 1'b1;
            end else begin
              count_u <= 0;
              pos_u_1 <= 0;
              pos_u_2 <= 0;
              U_OUT_I_ENABLE <= 1'b1;
              U_OUT_M_ENABLE <= 1'b1;
              U_OUT_L_ENABLE <= 1'b1;
              count_h <= 0;
              pos_h_1 <= 0;
              H_OUT_I_ENABLE <= 1'b1;
              H_OUT_L_ENABLE <= 1'b1;
              state <= INPUT_STATE;
            end
          end
        end

        INPUT_STATE: begin
          if (count_u < len_r*len_m*len_l && U_IN_L_ENABLE == 1'b1 && (U_IN_I_ENABLE == 1'b1 || pos_u_1 != 0 || pos_u_2 != 0) && (U_IN_M_ENABLE == 1'b1 || pos_u_2 != 0)) begin
            u_buf[count_u] <= U_IN;
            count_u <= count_u + 1;
            if (count_u + 1 < len_r*len_m*len_l) begin
              if (pos_u_1 + 1 == len_m && pos_u_2 + 1 == len_l) begin
                U_OUT_I_ENABLE <= 1'b1;
              end
              if (pos_u_2 + 1 == len_l) begin
                U_OUT_M_ENABLE <= 1'b1;
              end
              U_OUT_L_ENABLE <= 1'b1;
            end
            if (pos_u_2 + 1 == len_l) begin
              pos_u_2 <= 0;
              if (pos_u_1 + 1 == len_m) begin
                pos_u_1 <= 0;
              end else begin
                pos_u_1 <= pos_u_1 + 1;
              end
            end else begin
              pos_u_2 <= pos_u_2 + 1;
            end
          end
          if (count_h < len_r*len_l && H_IN_L_ENABLE == 1'b1 && (H_IN_I_ENABLE == 1'b1 || pos_h_1 != 0)) begin
            h_buf[count_h] <= H_IN;
            count_h <= count_h + 1;
            if (count_h + 1 < len_r*len_l) begin
              if (pos_h_1 + 1 == len_l) begin
                H_OUT_I_ENABLE <= 1'b1;
              end
              H_OUT_L_ENABLE <= 1'b1;
            end
            if (pos_h_1 + 1 == len_l) begin
              pos_h_1 <= 0;
            end else begin
              pos_h_1 <= pos_h_1 + 1;
            end
          end
          if (count_u == len_r*len_m*len_l && count_h == len_r*len_l) begin
            state <= INTERFACE_START_STATE;
          end
        end

        INTERFACE_START_STATE: begin
          acc_interface <= ZERO_DATA;
          state <= INTERFACE_SUM_STATE;
        end

        INTERFACE_SUM_STATE: begin
          acc_interface <= fp_add(acc_interface, fp_mul(u_buf[(int'(idx_i)*int'(len_m) + int'(idx_m))*int'(len_l) + int'(idx_l)], h_buf[int'(idx_i)*int'(len_l) + int'(idx_l)]));
          if (idx_l + 1 == len_l) begin
            idx_l <= 0;
            state <= INTERFACE_STORE_STATE;
          end else begin
            idx_l <= idx_l + 1;
          end
        end

        INTERFACE_STORE_STATE: begin
          RHO_OUT <= acc_interface;
          if (idx_m == 0) begin
            RHO_OUT_I_ENABLE <= 1'b1;
          end
          RHO_OUT_M_ENABLE <= 1'b1;
          if (idx_m + 1 == len_m) begin
            idx_m <= 0;
            if (idx_i + 1 == len_r) begin
              idx_i <= 0;
              state <= STARTER_STATE;
              READY <= 1'b1;
            end else begin
              idx_i <= idx_i + 1;
              state <= INTERFACE_START_STATE;
            end
          end else begin
            idx_m <= idx_m + 1;
            state <= INTERFACE_START_STATE;
          end
        end

        default: state <= STARTER_STATE;
      endcase
    end
  end

endmodule
