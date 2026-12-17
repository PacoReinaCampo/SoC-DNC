###################################################################################
##                                            __ _      _     _                  ##
##                                           / _(_)    | |   | |                 ##
##                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 ##
##               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 ##
##              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 ##
##               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 ##
##                  | |                                                          ##
##                  |_|                                                          ##
##                                                                               ##
##                                                                               ##
##              Peripheral-NTM for MPSoC                                         ##
##              Neural Turing Machine for MPSoC                                  ##
##                                                                               ##
###################################################################################

###################################################################################
##                                                                               ##
## Copyright (c) 2020-2021 by the author(s)                                      ##
##                                                                               ##
## Permission is hereby granted, free of charge, to any person obtaining a copy  ##
## of this software and associated documentation files (the "Software"), to deal ##
## in the Software without restriction, including without limitation the rights  ##
## to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     ##
## copies of the Software, and to permit persons to whom the Software is         ##
## furnished to do so, subject to the following conditions:                      ##
##                                                                               ##
## The above copyright notice and this permission notice shall be included in    ##
## all copies or substantial portions of the Software.                           ##
##                                                                               ##
## THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    ##
## IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      ##
## FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   ##
## AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        ##
## LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, ##
## OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     ##
## THE SOFTWARE.                                                                 ##
##                                                                               ##
## ============================================================================= ##
## Author(s):                                                                    ##
##   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           ##
##                                                                               ##
###################################################################################

../../../../../../../rtl/verilog/code/pkg/accelerator_arithmetic_verilog_pkg.sv
../../../../../../../rtl/verilog/code/pkg/accelerator_math_verilog_pkg.sv
../../../../../../../rtl/verilog/code/arithmetic/float/scalar/accelerator_scalar_float_adder.sv
../../../../../../../rtl/verilog/code/arithmetic/float/scalar/accelerator_scalar_float_multiplier.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_dot_product.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_transpose.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_convolution.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_differentiation.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_integration.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_inverse.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_multiplication.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_product.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_softmax.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_summation.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_vector_convolution.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_matrix_vector_product.sv
../../../../../../../rtl/verilog/code/pkg/accelerator_core_verilog_pkg.sv
../../../../../../../rtl/verilog/code/algebra/matrix/accelerator_transpose_vector_product.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_convolution.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_differentiation.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_integration.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_inverse.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_matrix_convolution.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_matrix_product.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_product.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_softmax.sv
../../../../../../../rtl/verilog/code/algebra/tensor/accelerator_tensor_transpose.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_convolution.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_cosine_similarity.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_differentiation.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_integration.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_module.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_multiplication.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_softmax.sv
../../../../../../../rtl/verilog/code/algebra/vector/accelerator_vector_summation.sv
../../../../../../../verification/tasks/verilog/library/dnc_accelerator_vectors.sv
../../../../../../../verification/tasks/verilog/application/algebra/dnc_accelerator_algebra_design.sv
../../../../../../../verification/tasks/verilog/library/algebra/dnc_accelerator_algebra_tasks_testbench.sv
