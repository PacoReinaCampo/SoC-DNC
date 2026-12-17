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

#include "accelerator_addressing_design.cpp"
#include <cmath>

int sc_main(int, char**) {
  using namespace sc_core;
  sc_clock clk("clk", 10, SC_NS);
  sc_signal<bool> rst_n, start, ready, error;
  dnc_modeling_dnc_memory_addressing_design dut("dut");
  dut.clk(clk);
  dut.rst_n(rst_n);
  dut.start(start);
  dut.ready(ready);
  dut.error(error);
  sc_start(5, SC_NS);
  if (ready.read() || error.read()) return 1;
  dut.n = 3;
  dut.m = 2;
  dut.keys = std::vector<double>{0.75, 0.25, 0.625};
  dut.strength = 0.5;
  dut.memory = std::vector<double>{0.125, 0.5, 0.875, 0.375, 0.75, 0.25};
  dut.usage = std::vector<double>{0.25, 0.625};
  dut.allocation_gate = 0.5;
  dut.write_gate = 0.5;
  rst_n.write(true);
  start.write(true);
  sc_start(10, SC_NS);
  if (!ready.read() || error.read()) return 1;
  const auto actual = dut.result;
  const auto expected = std::vector<double>{0.31372944436355416, 0.14720805563644584};
  if (actual.size() != expected.size()) return 1;
  for (std::size_t i = 0; i < expected.size(); ++i)
    if (!(std::abs(actual[i] - expected[i]) < 1e-10)) return 1;
  start.write(false);
  sc_start(10, SC_NS);
  if (ready.read() || error.read()) return 1;
  // An invalid dimension must complete with an error and clear the previous result.
  dut.n = 0;
  start.write(true);
  sc_start(10, SC_NS);
  if (!ready.read() || !error.read() || !dut.result.empty()) return 1;
  start.write(false);
  sc_start(10, SC_NS);
  if (ready.read() || error.read()) return 1;
  dut.use_frame = true;
  dut.frame.slots = 2;
  dut.frame.width = 1;
  dut.frame.heads = 1;
  dut.frame.readKeys = {0.0};
  dut.frame.readStrength = {0.125};
  dut.frame.freeGate = {0.5};
  dut.frame.modes = {0.39099131515943186, 0.304504342420284, 0.304504342420284};
  dut.frame.writeKey = {0.5};
  dut.frame.writeStrength = {0.5};
  dut.frame.erase = {0.375};
  dut.frame.value = {-0.25};
  dut.frame.gates = {0.125, 0.375};
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {-0.004757880350316938};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {-0.009442774670934712};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {-0.014039006404484123};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {-0.018595008778785612};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  dut.frame.slots = 3;
  dut.frame.width = 2;
  dut.frame.heads = 2;
  dut.frame.readKeys = {-0.375, 0.375, 0.25, 0.125};
  dut.frame.readStrength = {0.25, 0.5};
  dut.frame.freeGate = {0.0, 0.125};
  dut.frame.modes = {0.34341257999613345, 0.3891374337863064, 0.2674499862175602, 0.2674499862175602, 0.34341257999613345, 0.3891374337863064};
  dut.frame.writeKey = {0.125, 0.375};
  dut.frame.writeStrength = {0.125};
  dut.frame.erase = {0.5, 0.5};
  dut.frame.value = {0.25, -0.125};
  dut.frame.gates = {0.125, 0.375};
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {0.004053514935274023, -0.0020267574676370117, 0.0035772143749597234, -0.0017886071874798617};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {0.008053585316115407, -0.004026792658057703, 0.007108494348765066, -0.003554247174382533};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  rst_n.write(false);
  sc_start(10, SC_NS);
  rst_n.write(true);
  {
    start.write(true);
    sc_start(10, SC_NS);
    const std::vector<double> expected = {0.004053514935274023, -0.0020267574676370117, 0.0035772143749597234, -0.0017886071874798617};
    if (!ready.read() || error.read() || dut.result.size() != expected.size()) return 1;
    for (std::size_t i = 0; i < expected.size(); ++i)
      if (!(std::abs(dut.result[i] - expected[i]) < 1e-10)) return 1;
    start.write(false);
    sc_start(10, SC_NS);
    if (ready.read() || error.read()) return 1;
  }
  return 0;
}
