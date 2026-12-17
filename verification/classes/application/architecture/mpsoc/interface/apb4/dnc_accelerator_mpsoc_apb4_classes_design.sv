// Bind the shared tasks/verilog/application/architecture/mpsoc/interface/apb4 fixture to the classes virtual interface.
module dnc_accelerator_mpsoc_apb4_classes_design (dnc_accelerator_if vif);
  dnc_accelerator_mpsoc_classes_monitor monitor_i (vif.clk, vif.rst_n, vif.start, vif.ready);
  dnc_accelerator_mpsoc_apb4_design fixture (
    .clk(vif.clk), .rst_n(vif.rst_n), .start(vif.start), .op(vif.op),
    .a(vif.a), .b(vif.b), .ready(vif.ready), .result(vif.result), .flag(vif.flag)
  );
endmodule
