`timescale 1ns/1ps

module dnc_accelerator_mpsoc_apb4_classes_testbench;
  import dnc_accelerator_vectors::*;
  import dnc_accelerator_mpsoc_apb4_data::*;
  import dnc_accelerator_classes_pkg::*;

  wire clk;
  bit finished = 0;
  dnc_accelerator_mpsoc_classes_clock clock_i (finished, clk);

  dnc_accelerator_if vif (clk);
  dnc_accelerator_mpsoc_apb4_classes_design binding_i (vif);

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
    $display("PASS dnc_accelerator_mpsoc_apb4_classes %0d vectors", COUNT);
    finished = 1;
  end
endmodule
