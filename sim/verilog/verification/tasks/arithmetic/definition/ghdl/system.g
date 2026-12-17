set -eu
GHDL=${GHDL:-ghdl}
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/pkg/accelerator_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/arithmetic/integer/scalar/accelerator_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/arithmetic/integer/scalar/accelerator_scalar_integer_multiplier.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/tasks/vhdl/library/dnc_accelerator_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/tasks/vhdl/application/arithmetic/dnc_accelerator_arithmetic_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/tasks/vhdl/library/arithmetic/dnc_accelerator_arithmetic_tasks_testbench.vhd
