///////////////////////////////////////////////////////////////////////////////////
//                                            __ _      _     _                  //
//                                           / _(_)    | |   | |                 //
//                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 //
//               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 //
//              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 //
//               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 //
//                  | |                                                          //
//                  |_|                                                          //
//                                                                               //
//                                                                               //
//              PU-DNC                                                           //
//              Numerical accelerator model                                      //
//                                                                               //
///////////////////////////////////////////////////////////////////////////////////

///////////////////////////////////////////////////////////////////////////////////
//                                                                               //
// Copyright (c) 2020-2024 by the author(s)                                      //
//                                                                               //
// Permission is hereby granted, free of charge, to any person obtaining a copy  //
// of this software and associated documentation files (the "Software"), to deal //
// in the Software without restriction, including without limitation the rights  //
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     //
// copies of the Software, and to permit persons to whom the Software is         //
// furnished to do so, subject to the following conditions:                      //
//                                                                               //
// The above copyright notice and this permission notice shall be included in    //
// all copies or substantial portions of the Software.                           //
//                                                                               //
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    //
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      //
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   //
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        //
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, //
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     //
// THE SOFTWARE.                                                                 //
//                                                                               //
// ============================================================================= //
// Author(s):                                                                    //
//   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           //
//                                                                               //
///////////////////////////////////////////////////////////////////////////////////

#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_vector_content_based_addressing.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_matrix_content_based_addressing.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_sort_vector.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_allocation_weighting.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_addressing.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_forward_weighting.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_backward_weighting.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_memory_matrix.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_memory_retention_vector.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_precedence_weighting.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_temporal_link_matrix.h"
#include "../../../../../library/intelligence/modeling/dnc/memory/accelerator_usage_vector.h"
#include <math.h>

int main(void) {
  {
    double actual[2];
    const double expected[] = {0.4520825428585046, 0.5479174571414954};
    if (!dnc_modeling_dnc_memory_vector_content_based_addressing(2, 2, (double[]){0.375, 0.75}, 0.5,
                                                                (double[]){0.625, 0.125, 0.5, 0.875}, actual))
      return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[4];
    const double expected[] = {0.5138184440847081, 0.48618155591529183, 0.5029114098350633,
                               0.4970885901649367};
    if (!dnc_modeling_dnc_memory_matrix_content_based_addressing(2, 2, 2, (double[]){0.5, 0.875, 0.375, 0.75},
                                                                (double[]){0.625, 0.125},
                                                                (double[]){0.75, 0.25, 0.625, 0.125}, actual))
      return 1;
    for (size_t i = 0; i < 4; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.0, 1.0};
    if (!dnc_modeling_dnc_memory_sort_vector(2, (double[]){0.25, 0.625}, actual)) return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.75, 0.09375};
    if (!dnc_modeling_dnc_memory_allocation_weighting(2, (double[]){0.25, 0.625}, actual)) return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.12864563571462614, 0.32447936428537383};
    if (!dnc_modeling_dnc_memory_addressing(2, 2, (double[]){0.375, 0.75}, 0.5,
                                           (double[]){0.625, 0.125, 0.5, 0.875}, (double[]){0.75, 0.25}, 0.5,
                                           0.5, actual))
      return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[4];
    const double expected[] = {0.84375, 0.671875, 0.703125, 0.5625};
    if (!dnc_modeling_dnc_memory_forward_weighting(2, 2, (double[]){0.375, 0.75, 0.25, 0.625},
                                                  (double[]){0.5, 0.875, 0.375, 0.75}, actual))
      return 1;
    for (size_t i = 0; i < 4; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[4];
    const double expected[] = {0.40625, 0.921875, 0.328125, 0.75};
    if (!dnc_modeling_dnc_memory_backward_weighting(2, 2, (double[]){0.375, 0.75, 0.25, 0.625},
                                                   (double[]){0.5, 0.875, 0.375, 0.75}, actual))
      return 1;
    for (size_t i = 0; i < 4; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[4];
    const double expected[] = {0.546875, 0.71875, 0.6328125, 0.59765625};
    if (!dnc_modeling_dnc_memory_memory_matrix(2, 2, (double[]){0.375, 0.75, 0.25, 0.625},
                                              (double[]){0.5, 0.875}, (double[]){0.625, 0.125},
                                              (double[]){0.75, 0.25}, actual))
      return 1;
    for (size_t i = 0; i < 4; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.634765625, 0.283203125};
    if (!dnc_modeling_dnc_memory_memory_retention_vector(2, 2, (double[]){0.375, 0.75, 0.25, 0.625},
                                                        (double[]){0.5, 0.875}, actual))
      return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.296875, 0.71875};
    if (!dnc_modeling_dnc_memory_precedence_weighting(2, (double[]){0.25, 0.625}, (double[]){0.375, 0.75},
                                                     actual))
      return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[4];
    const double expected[] = {0.0, 0.25, 0.359375, 0.0};
    if (!dnc_modeling_dnc_memory_temporal_link_matrix(2, (double[]){0.25, 0.625, 0.125, 0.5},
                                                     (double[]){0.375, 0.75}, (double[]){0.5, 0.875}, actual))
      return 1;
    for (size_t i = 0; i < 4; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  {
    double actual[2];
    const double expected[] = {0.265625, 0.79296875};
    if (!dnc_modeling_dnc_memory_usage_vector(2, (double[]){0.25, 0.625}, (double[]){0.375, 0.75},
                                             (double[]){0.5, 0.875}, actual))
      return 1;
    for (size_t i = 0; i < 2; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }

  // PU-DNC first frame after reset.
  {
    double actual[15];
    if (!accelerator_addressing_frame(
            2, 1, 1, (double[]){0.0}, (double[]){0.125}, (double[]){0.5},
            (double[]){0.39099131515943186, 0.304504342420284, 0.304504342420284},
            (double[]){0.5}, (double[]){0.5}, (double[]){0.375}, (double[]){-0.25},
            (double[]){0.125, 0.375}, (double[]){0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
            0.0, 0.0, 0.0, 0.0, 0.0, 0.0}, actual)) return 1;
    const double expected[] = {-0.004757880350316938, -0.021484375, -0.009765625, 0.0, 0.0, 0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0, 0.0, 0.152252171210142, 0.152252171210142};
    for (int i = 0; i < 15; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }

  // PU-DNC next frame with retained state.
  {
    double actual[15];
    if (!accelerator_addressing_frame(
            2, 1, 1, (double[]){0.0}, (double[]){0.125}, (double[]){0.5},
            (double[]){0.39099131515943186, 0.304504342420284, 0.304504342420284},
            (double[]){0.5}, (double[]){0.5}, (double[]){0.375}, (double[]){-0.25},
            (double[]){0.125, 0.375}, (double[]){-0.021484375, -0.009765625, 0.0, 0.0,
            0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0, 0.0,
            0.152252171210142, 0.152252171210142}, actual)) return 1;
    const double expected[] = {-0.009442774670934712, -0.03131207877052168, -0.03051856661753752, 0.07939541451831422, 0.036088824781051916, 0.04061985332397257, 0.0842458363383882, 0.11582670811861344, 0.11843077033595223, 0.0, 0.0015867130204676783, 0.0072398765603302355, 0.0, 0.15275671813690803, 0.15268227824395264};
    for (int i = 0; i < 15; ++i)
      if (!(fabs(actual[i] - expected[i]) < 1e-10)) return 1;
  }
  return 0;
}
