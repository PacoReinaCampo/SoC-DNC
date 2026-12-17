set -eu
GHDL=${GHDL:-ghdl}
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/pkg/model_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/pkg/model_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/pkg/model_dnc_core_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/arithmetic/integer/scalar/model_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/modeling/dnc/memory/model_addressing.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/modeling/dnc/top/model_top.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/pkg/model_lstm_controller_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/training/lstm/model_activation_trainer.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/training/lstm/model_forget_trainer.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/training/lstm/model_input_trainer.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../model/vhdl/code/intelligence/training/lstm/model_output_trainer.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../validation/procedures/vhdl/library/dnc_model_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../validation/procedures/vhdl/application/intelligence/dnc_model_intelligence_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../validation/procedures/vhdl/library/intelligence/dnc_model_intelligence_procedures_testbench.vhd
