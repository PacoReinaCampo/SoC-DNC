set -eu
GHDL=${GHDL:-ghdl}
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/pkg/model_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/pkg/model_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/pkg/model_dnc_core_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/arithmetic/integer/scalar/model_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/intelligence/modeling/dnc/memory/model_addressing.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/intelligence/modeling/dnc/top/model_top.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/architecture/pu/common/model_pu.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/architecture/soc/common/model_soc.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../model/vhdl/code/architecture/soc/interface/apb4/model_soc_apb4.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/procedures/vhdl/library/dnc_model_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/procedures/vhdl/application/architecture/soc/common/dnc_model_soc_steps.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/procedures/vhdl/application/architecture/soc/interface/apb4/dnc_model_soc_apb4_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/types/application/architecture/soc/common/dnc_model_soc_types_monitor.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/types/application/architecture/soc/interface/apb4/dnc_model_soc_apb4_types_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/types/library/architecture/soc/common/dnc_model_soc_types_clock.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/types/library/architecture/soc/interface/apb4/dnc_model_soc_apb4_types_testbench.vhd
