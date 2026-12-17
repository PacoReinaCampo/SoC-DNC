`timescale 1ns/1ps

// Compile the DUT, tasks/verilog/library/dnc_accelerator_vectors.sv, tasks/verilog/application/intelligence/dnc_accelerator_intelligence_design.sv,
// classes/library/dnc_accelerator_classes_pkg.sv and classes/application/intelligence/dnc_accelerator_intelligence_classes_design.sv first.
module dnc_accelerator_intelligence_classes_testbench;
  import dnc_accelerator_vectors::*;
  import dnc_accelerator_intelligence_data::*;
  import dnc_accelerator_classes_pkg::*;

  bit clk = 0;
  bit finished = 0;
  initial while (!finished) #5 clk = ~clk;

  dnc_accelerator_if vif (clk);
  dnc_accelerator_intelligence_classes_design binding_i (vif);

  initial begin
    dnc_driver driver;
    dnc_monitor monitor;
    dnc_scoreboard scoreboard;
    vector_t v;
    driver = new(vif);
    monitor = new(vif);
    scoreboard = new();
    vif.reset_dut();
    for (int i = 0; i < COUNT; i++) begin
      v = get_vector(i);
      driver.drive(v);
      scoreboard.compare(v, monitor.observe(v), TOLERANCE);
      vif.retire();
    end
    if (scoreboard.checked != COUNT) $fatal(1, "Incomplete scoreboard");
    $display("PASS dnc_accelerator_intelligence_classes %0d vectors", COUNT);
    finished = 1;
  end
endmodule
