set -eu
GHDL=${GHDL:-ghdl}
OSVVM=${OSVVM:-../../../../../../../../../../../../../Peripheral/MPSoC-NoC/verification/osvvm/src}
for unit in OsvvmScriptSettingsPkg TextUtilPkg ResolutionPkg NamePkg OsvvmGlobalPkg VendorCovApiPkg TranscriptPkg AlertLogPkg NameStorePkg MessageListPkg SortListPkg_int RandomBasePkg RandomPkg RandomProcedurePkg CoveragePkg OsvvmScriptSettingsPkg_default; do
  "$GHDL" -a --std=08 -frelaxed --work=osvvm "$OSVVM/$unit.vhd"
done
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/pkg/accelerator_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/pkg/accelerator_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/pkg/accelerator_core_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/arithmetic/integer/scalar/accelerator_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/memory/accelerator_addressing.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/top/accelerator_top.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../verification/procedures/vhdl/library/dnc_accelerator_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../verification/procedures/vhdl/application/intelligence/dnc_accelerator_intelligence_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../verification/osvvm/library/dnc_accelerator_coverage_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../verification/osvvm/application/intelligence/dnc_accelerator_intelligence_osvvm_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../../verification/osvvm/library/intelligence/dnc_accelerator_intelligence_osvvm_testbench.vhd
