set -eu
GHDL=${GHDL:-ghdl}
OSVVM=${OSVVM:-../../../../../../../../../../../../Peripheral/MPSoC-NoC/verification/osvvm/src}
for unit in OsvvmScriptSettingsPkg TextUtilPkg ResolutionPkg NamePkg OsvvmGlobalPkg VendorCovApiPkg TranscriptPkg AlertLogPkg NameStorePkg MessageListPkg SortListPkg_int RandomBasePkg RandomPkg RandomProcedurePkg CoveragePkg OsvvmScriptSettingsPkg_default; do
  "$GHDL" -a --std=08 -frelaxed --work=osvvm "$OSVVM/$unit.vhd"
done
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
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/osvvm/library/dnc_model_coverage_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/osvvm/application/architecture/soc/common/dnc_model_soc_osvvm_monitor.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/osvvm/application/architecture/soc/interface/apb4/dnc_model_soc_apb4_osvvm_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/osvvm/library/architecture/soc/common/dnc_model_soc_osvvm_clock.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../validation/osvvm/library/architecture/soc/interface/apb4/dnc_model_soc_apb4_osvvm_testbench.vhd
