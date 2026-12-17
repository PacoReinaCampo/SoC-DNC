set -eu
GHDL=${GHDL:-ghdl}
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_core_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/arithmetic/integer/scalar/accelerator_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/memory/accelerator_addressing.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/top/accelerator_top.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/pu/common/accelerator_pu.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/soc/common/accelerator_soc.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/soc/interface/apb4/accelerator_soc_apb4.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/library/dnc_accelerator_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/application/architecture/soc/common/dnc_accelerator_soc_steps.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/application/architecture/soc/interface/apb4/dnc_accelerator_soc_apb4_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/types/application/architecture/soc/common/dnc_accelerator_soc_types_monitor.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/types/application/architecture/soc/interface/apb4/dnc_accelerator_soc_apb4_types_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/types/library/architecture/soc/common/dnc_accelerator_soc_types_clock.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/types/library/architecture/soc/interface/apb4/dnc_accelerator_soc_apb4_types_testbench.vhd
