set -eu
GHDL=${GHDL:-ghdl}
OSVVM=${OSVVM:-../../../../../../../../../../../../Peripheral/MPSoC-NoC/verification/osvvm/src}
for unit in OsvvmScriptSettingsPkg TextUtilPkg ResolutionPkg NamePkg OsvvmGlobalPkg VendorCovApiPkg TranscriptPkg AlertLogPkg NameStorePkg MessageListPkg SortListPkg_int RandomBasePkg RandomPkg RandomProcedurePkg CoveragePkg OsvvmScriptSettingsPkg_default; do
  "$GHDL" -a --std=08 -frelaxed --work=osvvm "$OSVVM/$unit.vhd"
done
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_arithmetic_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_math_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/pkg/accelerator_core_vhdl_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/arithmetic/integer/scalar/accelerator_scalar_integer_adder.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/memory/accelerator_addressing.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/intelligence/modeling/dnc/top/accelerator_top.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/pu/common/accelerator_pu.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/soc/common/accelerator_soc.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../rtl/vhdl/code/architecture/soc/interface/ahb4/accelerator_soc_ahb4.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/library/dnc_accelerator_vectors.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/application/architecture/soc/common/dnc_accelerator_soc_steps.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/procedures/vhdl/application/architecture/soc/interface/ahb4/dnc_accelerator_soc_ahb4_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/osvvm/library/dnc_accelerator_coverage_pkg.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/osvvm/application/architecture/soc/common/dnc_accelerator_soc_osvvm_monitor.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/osvvm/application/architecture/soc/interface/ahb4/dnc_accelerator_soc_ahb4_osvvm_design.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/osvvm/library/architecture/soc/common/dnc_accelerator_soc_osvvm_clock.vhd
"$GHDL" -a --std=08 -frelaxed ../../../../../../../../../verification/osvvm/library/architecture/soc/interface/ahb4/dnc_accelerator_soc_ahb4_osvvm_testbench.vhd
