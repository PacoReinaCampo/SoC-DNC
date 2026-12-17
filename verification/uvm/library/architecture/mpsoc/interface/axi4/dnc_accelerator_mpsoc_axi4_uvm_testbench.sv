`timescale 1ns/1ps

module dnc_accelerator_mpsoc_axi4_uvm_testbench;
  import dnc_accelerator_vectors::*;
  import dnc_accelerator_mpsoc_axi4_data::*;
  import uvm_pkg::*;
  import dnc_accelerator_uvm_pkg::*;

  wire clk;
  dnc_accelerator_mpsoc_uvm_clock clock_i (1'b0, clk);
  dnc_accelerator_if vif (clk);
  dnc_accelerator_mpsoc_axi4_uvm_design binding_i (vif);

  initial begin
    dnc_sequence seq;
    seq = new("seq");
    seq.tolerance = TOLERANCE;
    for (int i = 0; i < COUNT; i++) seq.vectors.push_back(get_vector(i));
    uvm_config_db#(virtual dnc_accelerator_if)::set(null, "uvm_test_top", "vif", vif);
    uvm_config_db#(dnc_sequence)::set(null, "uvm_test_top", "seq", seq);
    run_test("dnc_accelerator_test");
  end
endmodule
