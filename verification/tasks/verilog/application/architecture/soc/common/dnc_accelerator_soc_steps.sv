`timescale 1ns/1ps

package dnc_accelerator_soc_steps;
  import dnc_accelerator_vectors::*;
  localparam int ARCH_COUNT = 35;

  function automatic vector_t arch_step(input int index, input bit halfword);
    case (index)
      // The second DNC lane completed the same frame with zero projection weights.
      0: return read_reg(64'h10c, 64'h0, 1'b0);
      1: return read_reg(64'h124, 64'h201, 1'b0);
      2: return read_reg(64'h128, 64'h0, 1'b0);
      3: return read_reg(64'h12c, 64'h0, 1'b0);
      // Distinct operands in banks 0 and 1.
      4: return write_reg(64'h0, 64'h25, 1'b0);
      5: return write_reg(64'h4, 64'h5, 1'b0);
      6: return write_reg(64'h100, 64'h13, 1'b0);
      7: return write_reg(64'h104, 64'h7, 1'b0);
      8: return read_reg(64'h0, 64'h25, 1'b0);
      9: return read_reg(64'h100, 64'h13, 1'b0);
      10: return read_reg(64'h200, 64'h0, !halfword);
      // SIMD: issue once, retire both lanes. Either alias selects the common command.
      11: return write_reg(64'h8, 64'h1, 1'b0);
      12: return read_reg(64'hc, 64'h1, 1'b0);
      13: return read_reg(64'h10c, 64'h1, 1'b0);
      14: return read_reg(64'h10, 64'h2a, 1'b0);
      15: return read_reg(64'h110, 64'h1a, 1'b0);
      16: return write_reg(64'h108, 64'h3, 1'b0);
      17: return read_reg(64'h10, 64'h20, 1'b0);
      18: return read_reg(64'h110, 64'hc, 1'b0);
      19: return write_reg(64'h8, 64'h8, 1'b0);
      20: return read_reg(64'h10c, 64'h0, 1'b0);
      // Check common shape and abort with independent DNC samples.
      21: return write_reg(64'h14, 64'h111121, 1'b0);
      22: return read_reg(64'h114, halfword ? 64'h1121 : 64'h111121, 1'b0);
      23: return write_reg(64'h30, 64'h7, 1'b0);
      24: return write_reg(64'h130, 64'h8, 1'b0);
      25: return read_reg(64'h30, 64'h7, 1'b0);
      26: return read_reg(64'h130, 64'h8, 1'b0);
      27: return write_reg(64'h8, 64'h5, 1'b0);
      28: return read_reg(64'h10c, 64'h2, 1'b0);
      29: return read_reg(64'h11c, 64'h1ff, 1'b0);
      30: return write_reg(64'h18, 64'h7, 1'b0);
      31: return read_reg(64'h11c, 64'h1f8, 1'b0);
      32: return write_reg(64'h108, 64'h10, 1'b0);
      33: return read_reg(64'hc, 64'h0, 1'b0);
      34: return read_reg(64'h10c, 64'h0, 1'b0);
      default: $fatal(1, "Invalid architecture vector %0d", index);
    endcase
  endfunction
endpackage
