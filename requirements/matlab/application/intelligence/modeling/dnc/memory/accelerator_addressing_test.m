%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%                                            __ _      _     _                  %%
%%                                           / _(_)    | |   | |                 %%
%%                __ _ _   _  ___  ___ _ __ | |_ _  ___| | __| |                 %%
%%               / _` | | | |/ _ \/ _ \ '_ \|  _| |/ _ \ |/ _` |                 %%
%%              | (_| | |_| |  __/  __/ | | | | | |  __/ | (_| |                 %%
%%               \__, |\__,_|\___|\___|_| |_|_| |_|\___|_|\__,_|                 %%
%%                  | |                                                          %%
%%                  |_|                                                          %%
%%                                                                               %%
%%                                                                               %%
%%              PU-DNC                                                           %%
%%              Numerical accelerator model                                      %%
%%                                                                               %%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
%%                                                                               %%
%% Copyright (c) 2020-2024 by the author(s)                                      %%
%%                                                                               %%
%% Permission is hereby granted, free of charge, to any person obtaining a copy  %%
%% of this software and associated documentation files (the "Software"), to deal %%
%% in the Software without restriction, including without limitation the rights  %%
%% to use, copy, modify, merge, publish, distribute, sublicense, and/or sell     %%
%% copies of the Software, and to permit persons to whom the Software is         %%
%% furnished to do so, subject to the following conditions:                      %%
%%                                                                               %%
%% The above copyright notice and this permission notice shall be included in    %%
%% all copies or substantial portions of the Software.                           %%
%%                                                                               %%
%% THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR    %%
%% IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,      %%
%% FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE   %%
%% AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER        %%
%% LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, %%
%% OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN     %%
%% THE SOFTWARE.                                                                 %%
%%                                                                               %%
%% ============================================================================= %%
%% Author(s):                                                                    %%
%%   Paco Reina Campo <pacoreinacampo@queenfield.tech>                           %%
%%                                                                               %%
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

function accelerator_addressing_test()
  addpath(fullfile(fileparts(mfilename('fullpath')), '../../../../../library/intelligence/modeling/dnc/memory'), '-begin');
  actual = accelerator_addressing(permute(reshape([0.375, 0.75], [1 2]), [2 1]), 0.5, permute(reshape([0.625, 0.125, 0.5, 0.875], [2 2]), [2 1]), permute(reshape([0.75, 0.25], [1 2]), [2 1]), 0.5, 0.5);
  expected = permute(reshape([0.12864563571462614, 0.32447936428537383], [1 2]), [2 1]);
  assert(isequal(size(actual), size(expected)));
  assert(all(abs(actual(:) - expected(:)) < 1e-10));

  % PU-DNC first frame after reset.
  frame.slots = 2;
  frame.width = 1;
  frame.heads = 1;
  frame.readKeys = [0.0];
  frame.readStrength = [0.125];
  frame.freeGate = [0.5];
  frame.modes = [0.39099131515943186, 0.304504342420284, 0.304504342420284];
  frame.writeKey = [0.5];
  frame.writeStrength = [0.5];
  frame.erase = [0.375];
  frame.value = [-0.25];
  frame.gates = [0.125, 0.375];
  frame.previous = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
  actual = accelerator_addressing(frame);
  expected = [-0.004757880350316938, -0.021484375, -0.009765625, 0.0, 0.0, 0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0, 0.0, 0.152252171210142, 0.152252171210142];
  assert(isequal(size(actual), size(expected)));
  assert(all(abs(actual - expected) < 1e-10));

  % PU-DNC next frame with retained state.
  frame.slots = 2;
  frame.width = 1;
  frame.heads = 1;
  frame.readKeys = [0.0];
  frame.readStrength = [0.125];
  frame.freeGate = [0.5];
  frame.modes = [0.39099131515943186, 0.304504342420284, 0.304504342420284];
  frame.writeKey = [0.5];
  frame.writeStrength = [0.5];
  frame.erase = [0.375];
  frame.value = [-0.25];
  frame.gates = [0.125, 0.375];
  frame.previous = [-0.021484375, -0.009765625, 0.0, 0.0, 0.0859375, 0.0390625, 0.0859375, 0.0390625, 0.0, 0.0, 0.0, 0.0, 0.152252171210142, 0.152252171210142];
  actual = accelerator_addressing(frame);
  expected = [-0.009442774670934712, -0.03131207877052168, -0.03051856661753752, 0.07939541451831422, 0.036088824781051916, 0.04061985332397257, 0.0842458363383882, 0.11582670811861344, 0.11843077033595223, 0.0, 0.0015867130204676783, 0.0072398765603302355, 0.0, 0.15275671813690803, 0.15268227824395264];
  assert(isequal(size(actual), size(expected)));
  assert(all(abs(actual - expected) < 1e-10));
end
