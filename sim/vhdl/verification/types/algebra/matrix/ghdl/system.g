set -eu
GHDL=${GHDL:-ghdl}
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/pkg/accelerator_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/pkg/accelerator_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/arithmetic/float/scalar/accelerator_scalar_float_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/arithmetic/float/scalar/accelerator_scalar_float_multiplier.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/algebra/vector/accelerator_dot_product.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../rtl/vhdl/code/algebra/matrix/accelerator_matrix_transpose.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/procedures/vhdl/library/dnc_accelerator_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/procedures/vhdl/application/algebra/dnc_accelerator_algebra_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/types/application/algebra/dnc_accelerator_algebra_types_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../verification/types/library/algebra/dnc_accelerator_algebra_types_testbench.vhd
