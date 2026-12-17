// Bind the shared tasks/verilog/application/arithmetic fixture to the classes virtual interface.
module dnc_model_arithmetic_classes_design (dnc_model_if vif);
  dnc_model_arithmetic_design fixture (
    .clk(vif.clk), .rst_n(vif.rst_n), .start(vif.start), .op(vif.op),
    .a(vif.a), .b(vif.b), .ready(vif.ready), .result(vif.result), .flag(vif.flag)
  );
endmodule
