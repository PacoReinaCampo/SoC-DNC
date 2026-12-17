// Bind the shared tasks/verilog/application/algebra fixture to the uvm virtual interface.
module dnc_accelerator_algebra_uvm_design (dnc_accelerator_if vif);
  dnc_accelerator_algebra_design fixture (
    .clk(vif.clk), .rst_n(vif.rst_n), .start(vif.start), .op(vif.op),
    .a(vif.a), .b(vif.b), .ready(vif.ready), .result(vif.result), .flag(vif.flag)
  );
endmodule
