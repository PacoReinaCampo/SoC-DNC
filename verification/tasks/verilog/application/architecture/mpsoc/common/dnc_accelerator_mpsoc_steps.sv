`timescale 1ns/1ps

package dnc_accelerator_mpsoc_steps;
  import dnc_accelerator_vectors::*;
  localparam int ARCH_COUNT = 38;

  function automatic vector_t arch_step(input int index, input bit halfword);
    case (index)
      // Distinct operands in banks 0 and 1.
      0: return write_reg(64'h0, 64'h25, 1'b0);
      1: return write_reg(64'h4, 64'h5, 1'b0);
      2: return write_reg(64'h100, 64'h13, 1'b0);
      3: return write_reg(64'h104, 64'h7, 1'b0);
      4: return read_reg(64'h0, 64'h25, 1'b0);
      5: return read_reg(64'h100, 64'h13, 1'b0);
      6: return read_reg(64'h200, 64'h0, !halfword);
      // Keep CPU 0 waiting for DNC samples while CPU 1 subtracts.
      // Bit 62 marks CPU 0 status reads with an interrupt pending on CPU 1.
      7: return write_reg(64'h8, 64'h5, 1'b0);
      8: return read_reg(64'hc, 64'h2, 1'b0);
      9: return read_reg(64'h1c, 64'h1ff, 1'b0);
      10: return read_reg(64'h10c, 64'h0, 1'b0);
      11: return read_reg(64'h11c, 64'h0, 1'b0);
      12: return write_reg(64'h108, 64'h3, 1'b0);
      13: return read_reg(64'h10c, 64'h1, 1'b0);
      14: return read_reg(64'h110, 64'hc, 1'b0);
      15: return read_reg(64'h400000000000000c, 64'h2, 1'b0);
      16: return write_reg(64'h8, 64'h10, 1'b0);
      17: return read_reg(64'h10c, 64'h1, 1'b0);
      // CPU 0 completes an addition without disturbing CPU 1 or its interrupt.
      18: return write_reg(64'h8, 64'h1, 1'b0);
      19: return read_reg(64'h400000000000000c, 64'h1, 1'b0);
      20: return read_reg(64'h10, 64'h2a, 1'b0);
      21: return read_reg(64'h110, 64'hc, 1'b0);
      22: return write_reg(64'h8, 64'h8, 1'b0);
      23: return read_reg(64'h400000000000000c, 64'h0, 1'b0);
      24: return read_reg(64'h10c, 64'h1, 1'b0);
      25: return write_reg(64'h108, 64'h8, 1'b0);
      26: return read_reg(64'hc, 64'h0, 1'b0);
      // Run a DNC request on CPU 1 while CPU 0 continues to retire instructions.
      27: return write_reg(64'h108, 64'h5, 1'b0);
      28: return read_reg(64'h10c, 64'h2, 1'b0);
      29: return read_reg(64'h11c, 64'h1ff, 1'b0);
      30: return write_reg(64'h8, 64'h3, 1'b0);
      31: return read_reg(64'hc, 64'h1, 1'b0);
      32: return read_reg(64'h10, 64'h20, 1'b0);
      33: return read_reg(64'h10c, 64'h2, 1'b0);
      34: return write_reg(64'h8, 64'h8, 1'b0);
      35: return read_reg(64'hc, 64'h0, 1'b0);
      36: return write_reg(64'h108, 64'h10, 1'b0);
      37: return read_reg(64'h10c, 64'h0, 1'b0);
      default: $fatal(1, "Invalid architecture vector %0d", index);
    endcase
  endfunction
endpackage
