`timescale 1ns/1ps

// Shared request and scoreboard for the tasks, classes and UVM suites.
package dnc_accelerator_vectors;
  typedef struct packed {
    logic op;
    logic [63:0] a, b, expected;
    logic flag;
  } vector_t;

  typedef struct packed {
    logic [63:0] result;
    logic flag;
  } sample_t;

  function automatic void check_sample(input int index, input vector_t v,
                                       input sample_t s, input int tolerance);
    logic [63:0] delta;
    delta = (s.result >= v.expected) ? s.result - v.expected : v.expected - s.result;
    if ($isunknown(s) || s.flag !== v.flag || delta > tolerance)
      $fatal(1, "%m vector %0d got %h/%b, expected %h/%b", index, s.result, s.flag, v.expected, v.flag);
  endfunction

  // One DNC frame. X=N=W=L=R=1, Y=2. All inputs are zero except Q=[1,-1].
  // Thus H=sigmoid(0)=0.5 and the two indexed outputs must be +0.5 and -0.5.
  // Initialize the nine binary64 registers before pushing W/K/U, then the rest.
  localparam int DNC_STEPS = 18 + 33;
  localparam int BB_STEPS = 36 + 38;

  function automatic vector_t write_reg(input logic [63:0] addr, data, input logic error);
    return {1'b1, addr, data, 64'b0, error};
  endfunction

  function automatic vector_t read_reg(input logic [63:0] addr, data, input logic error);
    return {1'b0, addr, 64'b0, data, error};
  endfunction

  function automatic vector_t dnc_step(input int index, input bit halfword);
    int words;
    logic [63:0] address, data;
    words = halfword ? 36 : 18;
    if (index < words) begin
      address = 64'h30 + index * (halfword ? 2 : 4);
      data = 0;
      if (index == words - 1) data = halfword ? 64'h3ff0 : 64'h3ff00000;
      return {1'b1, address, data, 64'b0, 1'b0};
    end
    if (!halfword) begin
      case (index - words)
        // Reject a zero dimension and verify the engine stayed idle.
        0: return write_reg(64'h14, 64'h0, 1'b0);
        1: return write_reg(64'h08, 64'h5, 1'b1);
        2: return read_reg(64'h0c, 64'h0, 1'b0);
        3: return write_reg(64'h14, 64'h111121, 1'b0);
        4: return write_reg(64'h08, 64'h5, 1'b0);
        // Split the pending requests and send six V and D samples.
        5: return read_reg(64'h1c, 64'h1ff, 1'b0);
        6: return write_reg(64'h18, 64'h7, 1'b0);
        7: return read_reg(64'h1c, 64'h1f8, 1'b0);
        8: return write_reg(64'h18, 64'h1f8, 1'b0);
        9: return read_reg(64'h1c, 64'h198, 1'b0);
        10: return write_reg(64'h74, 64'hbff00000, 1'b0);
        11: return write_reg(64'h18, 64'h198, 1'b0);
        12: return read_reg(64'h1c, 64'h18, 1'b0);
        13: return write_reg(64'h18, 64'h18, 1'b0);
        14: return read_reg(64'h1c, 64'h18, 1'b0);
        15: return write_reg(64'h18, 64'h18, 1'b0);
        16: return read_reg(64'h1c, 64'h18, 1'b0);
        17: return write_reg(64'h18, 64'h18, 1'b0);
        18: return read_reg(64'h1c, 64'h18, 1'b0);
        19: return write_reg(64'h18, 64'h18, 1'b0);
        20: return read_reg(64'h1c, 64'h0, 1'b0);
        // Bit 63 defers status sampling until IRQ. Check the last result first.
        21: return read_reg(64'h800000000000000c, 64'h5, 1'b0);
        22: return read_reg(64'h24, 64'h201, 1'b0);
        23: return read_reg(64'h28, 64'h0, 1'b0);
        24: return read_reg(64'h2c, 64'hbfe00000, 1'b0);
        // An out-of-range index must leave the previous selection unchanged.
        25: return write_reg(64'h24, 64'h2, 1'b1);
        26: return read_reg(64'h24, 64'h201, 1'b0);
        27: return write_reg(64'h24, 64'h0, 1'b0);
        28: return read_reg(64'h24, 64'h200, 1'b0);
        29: return read_reg(64'h28, 64'h0, 1'b0);
        30: return read_reg(64'h2c, 64'h3fe00000, 1'b0);
        31: return write_reg(64'h08, 64'h8, 1'b0);
        32: return read_reg(64'h0c, 64'h0, 1'b0);
        default: $fatal(1, "Invalid DNC step %0d", index);
      endcase
    end else begin
      case (index - words)
        // Reject a zero dimension and verify the engine stayed idle.
        0: return write_reg(64'h14, 64'h0, 1'b0);
        1: return write_reg(64'h08, 64'h5, 1'b0);
        2: return read_reg(64'h0c, 64'h0, 1'b0);
        3: return write_reg(64'h14, 64'h1121, 1'b0);
        4: return write_reg(64'h16, 64'h11, 1'b0);
        // Split the pending requests and send six V and D samples.
        5: return write_reg(64'h08, 64'h5, 1'b0);
        6: return read_reg(64'h1c, 64'h1ff, 1'b0);
        7: return write_reg(64'h18, 64'h7, 1'b0);
        8: return read_reg(64'h1c, 64'h1f8, 1'b0);
        9: return write_reg(64'h18, 64'h1f8, 1'b0);
        10: return read_reg(64'h1c, 64'h198, 1'b0);
        11: return write_reg(64'h76, 64'hbff0, 1'b0);
        12: return write_reg(64'h18, 64'h198, 1'b0);
        13: return read_reg(64'h1c, 64'h18, 1'b0);
        14: return write_reg(64'h18, 64'h18, 1'b0);
        15: return read_reg(64'h1c, 64'h18, 1'b0);
        16: return write_reg(64'h18, 64'h18, 1'b0);
        17: return read_reg(64'h1c, 64'h18, 1'b0);
        18: return write_reg(64'h18, 64'h18, 1'b0);
        19: return read_reg(64'h1c, 64'h18, 1'b0);
        20: return write_reg(64'h18, 64'h18, 1'b0);
        21: return read_reg(64'h1c, 64'h0, 1'b0);
        // Bit 63 defers status sampling until IRQ. Check the last result first.
        22: return read_reg(64'h800000000000000c, 64'h5, 1'b0);
        23: return read_reg(64'h24, 64'h201, 1'b0);
        24: return read_reg(64'h28, 64'h0, 1'b0);
        25: return read_reg(64'h2a, 64'h0, 1'b0);
        26: return read_reg(64'h2c, 64'h0, 1'b0);
        27: return read_reg(64'h2e, 64'hbfe0, 1'b0);
        // An out-of-range index must leave the previous selection unchanged.
        28: return write_reg(64'h24, 64'h2, 1'b0);
        29: return read_reg(64'h24, 64'h201, 1'b0);
        30: return write_reg(64'h24, 64'h0, 1'b0);
        31: return read_reg(64'h24, 64'h200, 1'b0);
        32: return read_reg(64'h28, 64'h0, 1'b0);
        33: return read_reg(64'h2a, 64'h0, 1'b0);
        34: return read_reg(64'h2c, 64'h0, 1'b0);
        35: return read_reg(64'h2e, 64'h3fe0, 1'b0);
        36: return write_reg(64'h08, 64'h8, 1'b0);
        37: return read_reg(64'h0c, 64'h0, 1'b0);
        default: $fatal(1, "Invalid DNC step %0d", index);
      endcase
    end
  endfunction
endpackage

interface dnc_accelerator_if (input logic clk);
  import dnc_accelerator_vectors::*;
  logic rst_n = 0, start = 0, op = 0;
  logic [63:0] a = 0, b = 0;
  wire ready, flag;
  wire [63:0] result;
  wire sample_t sampled = {result, flag};

  task automatic reset_dut();
    repeat (3) @(negedge clk);
    if (ready !== 0) $fatal(1, "%m READY during reset");
    rst_n = 1;
    @(negedge clk);
  endtask

  task automatic present(input vector_t v);
    if (ready !== 0) $fatal(1, "%m Unexpected READY before START");
    op = v.op;
    a = v.a;
    b = v.b;
    start = 1;
    @(negedge clk);
    start = 0;
    for (int cycle = 0; cycle < 1024 && ready === 0; cycle++)
      @(negedge clk);
    if ($isunknown(ready)) $fatal(1, "%m Unknown READY");
    if (ready !== 1) $fatal(1, "%m timeout for op=%b a=%h b=%h", op, a, b);
  endtask

  function automatic sample_t snapshot();
    return sampled;
  endfunction

  task automatic retire();
    repeat (4) begin
      @(negedge clk);
      if (ready !== 0) $fatal(1, "%m Unexpected or extended READY");
    end
  endtask
endinterface

// Wait for the interrupt before starting a marked transfer. The driver bounds the wait.
module dnc_accelerator_launch (
  input logic clk, rst_n, start, wait_irq, irq,
  output wire launch
);
  logic pending;
  assign launch = (start && !wait_irq) || ((pending || start) && irq);

  always @(posedge clk) begin
    if (!rst_n || launch) pending <= 0;
    else if (start && wait_irq) pending <= 1;
  end
endmodule
