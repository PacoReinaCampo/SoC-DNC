`timescale 1ns/1ps

// Compile the DUT, procedures/verilog/library/dnc_accelerator_vectors.sv, procedures/verilog/application/intelligence/dnc_accelerator_intelligence_design.sv first.
module dnc_accelerator_intelligence_procedures_testbench;
`ifdef DNC_DUMP
  initial begin
    $dumpfile("system.vcd");
    $dumpvars(0, dnc_accelerator_intelligence_procedures_testbench);
  end
`endif
  import dnc_accelerator_vectors::*;
  import dnc_accelerator_intelligence_data::*;

  bit clk = 0;
  bit finished = 0;
  initial while (!finished) #5 clk = ~clk;

  dnc_accelerator_if vif (clk);
  dnc_accelerator_intelligence_design fixture (
    .clk(clk), .rst_n(vif.rst_n), .start(vif.start), .op(vif.op),
    .a(vif.a), .b(vif.b), .ready(vif.ready), .result(vif.result), .flag(vif.flag)
  );

  task automatic run_vectors();
    vector_t v;
    vif.reset_dut();
    for (int i = 0; i < COUNT; i++) begin
      v = get_vector(i);
      vif.present(v);
      check_sample(i, v, vif.snapshot(), TOLERANCE);
      vif.retire();
    end
  endtask

  initial begin
    run_vectors();
    $display("PASS dnc_accelerator_intelligence_procedures %0d vectors", COUNT);
    finished = 1;
  end
endmodule
