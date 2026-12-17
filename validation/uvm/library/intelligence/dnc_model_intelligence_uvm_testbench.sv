`timescale 1ns/1ps

// Compile the DUT, tasks/verilog/library/dnc_model_vectors.sv, tasks/verilog/application/intelligence/dnc_model_intelligence_design.sv,
// uvm/library/dnc_model_uvm_pkg.sv and uvm/application/intelligence/dnc_model_intelligence_uvm_design.sv first.
module dnc_model_intelligence_uvm_testbench;
  import dnc_model_vectors::*;
  import dnc_model_intelligence_data::*;
  import uvm_pkg::*;
  import dnc_model_uvm_pkg::*;

  bit clk = 0;
  always #5 clk = ~clk;
  dnc_model_if vif (clk);
  dnc_model_intelligence_uvm_design binding_i (vif);

  initial begin
    dnc_sequence seq;
    seq = new("seq");
    seq.tolerance = TOLERANCE;
    for (int i = 0; i < COUNT; i++) seq.vectors.push_back(get_vector(i));
    uvm_config_db#(virtual dnc_model_if)::set(null, "uvm_test_top", "vif", vif);
    uvm_config_db#(dnc_sequence)::set(null, "uvm_test_top", "seq", seq);
    run_test("dnc_model_test");
  end
endmodule
