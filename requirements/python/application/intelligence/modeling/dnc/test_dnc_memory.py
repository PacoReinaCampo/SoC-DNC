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
##              PU-DNC                                                           ##
##              Numerical accelerator model                                      ##
##                                                                               ##
###################################################################################

###################################################################################
##                                                                               ##
## Copyright (c) 2022-2023 by the author(s)                                      ##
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

import importlib.util
from pathlib import Path

import numpy as np


LIBRARY = Path(__file__).resolve().parents[4] / "library"


def _load(path):
  spec = importlib.util.spec_from_file_location(path.stem, path)
  module = importlib.util.module_from_spec(spec)
  spec.loader.exec_module(module)
  return module


def test_dnc_modeling_dnc_memory_vector_content_based_addressing():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_vector_content_based_addressing.py")
  actual = model.accelerator_vector_content_based_addressing([0.375, 0.75], 0.5, [[0.625, 0.125], [0.5, 0.875]])
  expected = [0.4520825428585046, 0.5479174571414954]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_matrix_content_based_addressing():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_matrix_content_based_addressing.py")
  actual = model.accelerator_matrix_content_based_addressing([[0.5, 0.875], [0.375, 0.75]], [0.625, 0.125], [[0.75, 0.25], [0.625, 0.125]])
  expected = [[0.5138184440847081, 0.48618155591529183], [0.5029114098350633, 0.4970885901649367]]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_sort_vector():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_sort_vector.py")
  actual = model.accelerator_sort_vector([0.25, 0.625])
  expected = [0.0, 1.0]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_allocation_weighting():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_allocation_weighting.py")
  actual = model.accelerator_allocation_weighting([0.25, 0.625])
  expected = [0.75, 0.09375]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_addressing():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_addressing.py")
  actual = model.accelerator_addressing([0.375, 0.75], 0.5, [[0.625, 0.125], [0.5, 0.875]], [0.75, 0.25], 0.5, 0.5)
  expected = [0.12864563571462614, 0.32447936428537383]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_forward_weighting():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_forward_weighting.py")
  actual = model.accelerator_forward_weighting([[0.375, 0.75], [0.25, 0.625]], [[0.5, 0.875], [0.375, 0.75]])
  expected = [[0.84375, 0.671875], [0.703125, 0.5625]]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_backward_weighting():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_backward_weighting.py")
  actual = model.accelerator_backward_weighting([[0.375, 0.75], [0.25, 0.625]], [[0.5, 0.875], [0.375, 0.75]])
  expected = [[0.40625, 0.921875], [0.328125, 0.75]]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_memory_matrix():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_memory_matrix.py")
  actual = model.accelerator_memory_matrix([[0.375, 0.75], [0.25, 0.625]], [0.5, 0.875], [0.625, 0.125], [0.75, 0.25])
  expected = [[0.546875, 0.71875], [0.6328125, 0.59765625]]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_memory_retention_vector():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_memory_retention_vector.py")
  actual = model.accelerator_memory_retention_vector([[0.375, 0.75], [0.25, 0.625]], [0.5, 0.875])
  expected = [0.634765625, 0.283203125]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_precedence_weighting():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_precedence_weighting.py")
  actual = model.accelerator_precedence_weighting([0.25, 0.625], [0.375, 0.75])
  expected = [0.296875, 0.71875]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_temporal_link_matrix():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_temporal_link_matrix.py")
  actual = model.accelerator_temporal_link_matrix([[0.25, 0.625], [0.125, 0.5]], [0.375, 0.75], [0.5, 0.875])
  expected = [[0.0, 0.25], [0.359375, 0.0]]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_dnc_modeling_dnc_memory_usage_vector():
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_usage_vector.py")
  actual = model.accelerator_usage_vector([0.25, 0.625], [0.375, 0.75], [0.5, 0.875])
  expected = [0.265625, 0.79296875]
  assert np.shape(actual) == np.shape(expected)
  np.testing.assert_allclose(actual, expected, rtol=1e-10, atol=1e-12)


def test_addressing_frame_0():
  """PU-DNC first frame after reset."""
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_addressing.py")
  actual = model.accelerator_addressing_frame(
      2, 1, 1, [0.0], [0.125], [0.5], [0.39099131515943186, 0.304504342420284,
      0.304504342420284], [0.5], [0.5], [0.375], [-0.25], [0.125, 0.375], [0.0, 0.0,
      0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
  np.testing.assert_allclose(actual, [-0.004757880350316938, -0.021484375, -0.009765625, 0.0, 0.0, 0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0, 0.0, 0.152252171210142, 0.152252171210142], rtol=1e-10, atol=1e-12)


def test_addressing_frame_1():
  """PU-DNC next frame with retained state."""
  model = _load(LIBRARY / "intelligence/modeling/dnc/memory/accelerator_addressing.py")
  actual = model.accelerator_addressing_frame(
      2, 1, 1, [0.0], [0.125], [0.5], [0.39099131515943186, 0.304504342420284,
      0.304504342420284], [0.5], [0.5], [0.375], [-0.25], [0.125, 0.375], [-0.021484375,
      -0.009765625, 0.0, 0.0, 0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0,
      0.0, 0.152252171210142, 0.152252171210142])
  np.testing.assert_allclose(actual, [-0.009442774670934712, -0.03131207877052168, -0.03051856661753752, 0.07939541451831422, 0.036088824781051916, 0.04061985332397257, 0.0842458363383882, 0.11582670811861344, 0.11843077033595223, 0.0, 0.0015867130204676783, 0.0072398765603302355, 0.0, 0.15275671813690803, 0.15268227824395264], rtol=1e-10, atol=1e-12)


if __name__ == "__main__":
  test_dnc_modeling_dnc_memory_vector_content_based_addressing()
  test_dnc_modeling_dnc_memory_matrix_content_based_addressing()
  test_dnc_modeling_dnc_memory_sort_vector()
  test_dnc_modeling_dnc_memory_allocation_weighting()
  test_dnc_modeling_dnc_memory_addressing()
  test_dnc_modeling_dnc_memory_forward_weighting()
  test_dnc_modeling_dnc_memory_backward_weighting()
  test_dnc_modeling_dnc_memory_memory_matrix()
  test_dnc_modeling_dnc_memory_memory_retention_vector()
  test_dnc_modeling_dnc_memory_precedence_weighting()
  test_dnc_modeling_dnc_memory_temporal_link_matrix()
  test_dnc_modeling_dnc_memory_usage_vector()
  test_addressing_frame_0()
  test_addressing_frame_1()
