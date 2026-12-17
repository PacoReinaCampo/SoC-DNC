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

function result = accelerator_top(keys, memory, projection, direct, hidden)
  if nargin == 1 && isstruct(keys)
    frame = keys;
    result = accelerator_top_frame( ...
        frame.inputs, ...
        frame.outputs, ...
        frame.slots, ...
        frame.width, ...
        frame.neurons, ...
        frame.heads, ...
        frame.weights, ...
        frame.keys, ...
        frame.recurrent, ...
        frame.projection, ...
        frame.decoder, ...
        frame.bias, ...
        frame.data, ...
        frame.readout, ...
        frame.direct, ...
        frame.previous);
    return;
  end
% Read external memory and project controller output.
% keys[h,n], memory[m,n], projection[p,h,n], direct[p,d], hidden[d] -> result[p].
  assert(ndims(keys) <= 2 && ~isempty(keys));
  h = size(keys, 1);
  n = size(keys, 2);
  assert(ndims(memory) <= 2 && ~isempty(memory));
  m = size(memory, 1);
  assert(size(memory, 2) == n);
  assert(ndims(projection) <= 3 && ~isempty(projection));
  p = size(projection, 1);
  assert(size(projection, 2) == h);
  assert(size(projection, 3) == n);
  assert(ndims(direct) <= 2 && ~isempty(direct));
  assert(size(direct, 1) == p);
  d = size(direct, 2);
  assert(isvector(hidden) && ~isempty(hidden));
  hidden = hidden(:);
  assert(size(hidden, 1) == d);
  reads = zeros(h, n);
  scores = zeros(m, 1);
  result = zeros(p, 1);
  for i = 0:(h - 1)
    for j = 0:(m - 1)
      dot = 0.0;
      for k = 0:(n - 1)
        dot = dot + (keys(i + 1, k + 1) * memory(j + 1, k + 1));
      end
      scores(j + 1) = (dot / sqrt(double(n)));
    end
    peak = scores(0 + 1);
    for j = 0:(m - 1)
      if scores(j + 1) > peak
        peak = scores(j + 1);
      end
    end
    total = 0.0;
    for j = 0:(m - 1)
      scores(j + 1) = exp((scores(j + 1) - peak));
      total = total + scores(j + 1);
    end
    for j = 0:(m - 1)
      for k = 0:(n - 1)
        reads(i + 1, k + 1) = reads(i + 1, k + 1) + ((scores(j + 1) / total) * memory(j + 1, k + 1));
      end
    end
  end
  for i = 0:(p - 1)
    for j = 0:(h - 1)
      for k = 0:(n - 1)
        result(i + 1) = result(i + 1) + (projection(i + 1, j + 1, k + 1) * reads(j + 1, k + 1));
      end
    end
    for j = 0:(d - 1)
      result(i + 1) = result(i + 1) + (direct(i + 1, j + 1) * hidden(j + 1));
    end
  end
end

% Pass one structure with the fields in the frame signature and flat row-major vectors.
% PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
% Inputs follow W, K, U, V, D, B, X, P, Q. Return Y followed by the next state.
% State order: hidden, memory, usage, write weights, precedence, links, read weights.
% Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
% weights[inputs * neurons], keys[heads * neurons * width], recurrent[neurons * neurons],
% projection[neurons * (3 * width + 3)], decoder[heads * neurons * (width + 5)],
% bias[neurons], data[inputs], readout[heads * outputs * width], direct[outputs * neurons],
% previous[neurons + slots * width + slots + slots + slots + slots * slots + heads * slots] ->
% result[outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads *
% slots].
function result = accelerator_top_frame(inputs, outputs, slots, width, neurons, heads, weights, ...
    keys, recurrent, projection, decoder, bias, data, readout, direct, previous)
  assert(~(inputs > 15 || inputs <= 0 || inputs ~= fix(inputs) || outputs > 15 || outputs <= 0 || ...
      outputs ~= fix(outputs) || slots > 15 || slots <= 0 || slots ~= fix(slots) || width > 15 || ...
      width <= 0 || width ~= fix(width) || neurons > 15 || neurons <= 0 || neurons ~= fix(neurons) || ...
      heads > 15 || heads <= 0 || heads ~= fix(heads) || numel(weights) ~= inputs * neurons || ...
      numel(keys) ~= heads * neurons * width || numel(recurrent) ~= neurons * neurons || ...
      numel(projection) ~= neurons * (3 * width + 3) || ...
      numel(decoder) ~= heads * neurons * (width + 5) || numel(bias) ~= neurons || ...
      numel(data) ~= inputs || numel(readout) ~= heads * outputs * width || ...
      numel(direct) ~= outputs * neurons || ...
      numel(previous) ~= neurons + slots * width + slots + slots + slots + slots * slots + heads * slots));
  scores = zeros(1, slots);
  outReads = zeros(1, heads * width);
  readKeys = zeros(1, heads * width);
  readStrength = zeros(1, heads);
  freeGate = zeros(1, heads);
  modes = zeros(1, heads * 3);
  writeKey = zeros(1, width);
  writeStrength = zeros(1, 1);
  erase = zeros(1, width);
  value = zeros(1, width);
  gates = zeros(1, 2);
  xi = zeros(1, 3 * width + 3);
  rho = zeros(1, heads * (width + 5));
  memory = zeros(1, slots * width);
  usage = zeros(1, slots);
  writes = zeros(1, slots);
  precedence = zeros(1, slots);
  links = zeros(1, slots * slots);
  reads = zeros(1, heads * slots);
  nextRead = zeros(1, slots);
  hidden = zeros(1, neurons);
  result = zeros(1, outputs + neurons + slots * width + slots + slots + slots + slots * slots + heads * slots);
  % Decode the previous hidden vector before modifying any recurrent state.
  for s = 0:(3 * width + 3 - 1)
    xiSum = 0.0;
    for l = 0:(neurons - 1)
      xiSum = xiSum + projection(l * (3 * width + 3) + s + 1) * previous(l + 1);
    end
    xi(s + 1) = xiSum;
  end
  for i = 0:(heads - 1)
    for t = 0:(width + 5 - 1)
      rhoSum = 0.0;
      for l = 0:(neurons - 1)
        rhoSum = rhoSum + decoder((i * neurons + l) * (width + 5) + t + 1) * previous(l + 1);
      end
      rho(i * (width + 5) + t + 1) = rhoSum;
    end
    modePeak = rho(i * (width + 5) + 1);
    for t = 0:(3 - 1)
      if modePeak < rho(i * (width + 5) + t + 1)
        modePeak = rho(i * (width + 5) + t + 1);
      end
    end
    modeSum = 0.0;
    for t = 0:(3 - 1)
      modes(i * 3 + t + 1) = exp(rho(i * (width + 5) + t + 1) - modePeak);
      modeSum = modeSum + modes(i * 3 + t + 1);
    end
    for t = 0:(3 - 1)
      modes(i * 3 + t + 1) = modes(i * 3 + t + 1) / modeSum;
    end
    freeInput = rho(i * (width + 5) + 3 + 1);
    freeDecay = exp(-abs(freeInput));
    freeGate(i + 1) = 1.0 / (1.0 + freeDecay);
    if freeInput < 0.0
      freeGate(i + 1) = freeDecay / (1.0 + freeDecay);
    end
    rawRead = rho(i * (width + 5) + 4 + 1);
    readStrength(i + 1) = 1.0 + log(1.0 + exp(-abs(rawRead)));
    if rawRead > 0.0
      readStrength(i + 1) = readStrength(i + 1) + rawRead;
    end
    for k = 0:(width - 1)
      readKeys(i * width + k + 1) = rho(i * (width + 5) + k + 5 + 1);
    end
  end
  for t = 0:(2 - 1)
    gateInput = xi(t + 1);
    decay = exp(-abs(gateInput));
    gates(t + 1) = 1.0 / (1.0 + decay);
    if gateInput < 0.0
      gates(t + 1) = decay / (1.0 + decay);
    end
  end
  rawStrength = xi(2 * width + 2 + 1);
  writeStrength(0 + 1) = 1.0 + log(1.0 + exp(-abs(rawStrength)));
  if rawStrength > 0.0
    writeStrength(0 + 1) = writeStrength(0 + 1) + rawStrength;
  end
  for k = 0:(width - 1)
    value(k + 1) = xi(2 + k + 1);
    writeKey(k + 1) = xi(2 * width + 3 + k + 1);
    eraseInput = xi(width + 2 + k + 1);
    eraseDecay = exp(-abs(eraseInput));
    erase(k + 1) = 1.0 / (1.0 + eraseDecay);
    if eraseInput < 0.0
      erase(k + 1) = eraseDecay / (1.0 + eraseDecay);
    end
  end
  for j = 0:(slots * width - 1)
    memory(j + 1) = previous(neurons + j + 1);
  end
  for j = 0:(slots - 1)
    usage(j + 1) = previous(neurons + slots * width + j + 1);
  end
  for j = 0:(slots - 1)
    writes(j + 1) = previous(neurons + slots * width + slots + j + 1);
  end
  for j = 0:(slots - 1)
    precedence(j + 1) = previous(neurons + slots * width + slots + slots + j + 1);
  end
  for j = 0:(slots * slots - 1)
    links(j + 1) = previous(neurons + slots * width + slots + slots + slots + j + 1);
  end
  for j = 0:(heads * slots - 1)
    reads(j + 1) = previous(neurons + slots * width + slots + slots + slots + slots * slots + j + 1);
  end
  % Retention uses the old reads and write weights. Preserve order on equal usages.
  for j = 0:(slots - 1)
    retention = 1.0;
    for i = 0:(heads - 1)
      retention = retention * (1.0 - freeGate(i + 1) * reads(i * slots + j + 1));
    end
    usage(j + 1) = (usage(j + 1) + writes(j + 1) - usage(j + 1) * writes(j + 1)) * retention;
  end
  % Normalize cosine scores with a zero score for a zero-norm key or row.
  for j = 0:(slots - 1)
    dot = 0.0;
    keyNorm = 0.0;
    rowNorm = 0.0;
    for k = 0:(width - 1)
      keyValue = writeKey(k + 1);
      cellValue = memory(j * width + k + 1);
      dot = dot + keyValue * cellValue;
      keyNorm = keyNorm + keyValue * keyValue;
      rowNorm = rowNorm + cellValue * cellValue;
    end
    norm = sqrt(keyNorm * rowNorm);
    scores(j + 1) = 0.0;
    if norm > 0.0
      scores(j + 1) = writeStrength(0 + 1) * (dot / norm);
    end
  end
  peak = scores(0 + 1);
  for j = 0:(slots - 1)
    if scores(j + 1) > peak
      peak = scores(j + 1);
    end
  end
  total = 0.0;
  for j = 0:(slots - 1)
    scores(j + 1) = exp(scores(j + 1) - peak);
    total = total + scores(j + 1);
  end
  writeTotal = 0.0;
  for j = 0:(slots - 1)
    prefix = 1.0;
    for g = 0:(slots - 1)
      if usage(g + 1) < usage(j + 1) || (usage(g + 1) == usage(j + 1) && g < j)
        prefix = prefix * usage(g + 1);
      end
    end
    allocation = (1.0 - usage(j + 1)) * prefix;
    writes(j + 1) = gates(0 + 1) * (gates(1 + 1) * allocation + (1.0 - gates(1 + 1)) * (scores(j + 1) / total));
    writeTotal = writeTotal + writes(j + 1);
    for k = 0:(width - 1)
      memory(j * width + k + 1) = memory(j * width + k + 1) * (1.0 - writes(j + 1) * erase(k + 1)) + writes(j + 1) * value(k + 1);
    end
  end
  % Advance temporal links before committing the new precedence vector.
  for j = 0:(slots - 1)
    for g = 0:(slots - 1)
      if j == g
        links(j * slots + g + 1) = 0.0;
      end
      if j ~= g
        links(j * slots + g + 1) = (1.0 - writes(j + 1) - writes(g + 1)) * links(j * slots + g + 1) + writes(j + 1) * precedence(g + 1);
      end
    end
  end
  for j = 0:(slots - 1)
    precedence(j + 1) = (1.0 - writeTotal) * precedence(j + 1) + writes(j + 1);
  end
  % Traverse both link directions with the old head weights.
  for i = 0:(heads - 1)
    for j = 0:(slots - 1)
      readDot = 0.0;
      readKeyNorm = 0.0;
      readRowNorm = 0.0;
      for k = 0:(width - 1)
        readKeyValue = readKeys(i * width + k + 1);
        readCellValue = memory(j * width + k + 1);
        readDot = readDot + readKeyValue * readCellValue;
        readKeyNorm = readKeyNorm + readKeyValue * readKeyValue;
        readRowNorm = readRowNorm + readCellValue * readCellValue;
      end
      readNorm = sqrt(readKeyNorm * readRowNorm);
      scores(j + 1) = 0.0;
      if readNorm > 0.0
        scores(j + 1) = readStrength(i + 1) * (readDot / readNorm);
      end
    end
    readPeak = scores(0 + 1);
    for j = 0:(slots - 1)
      if scores(j + 1) > readPeak
        readPeak = scores(j + 1);
      end
    end
    readTotal = 0.0;
    for j = 0:(slots - 1)
      scores(j + 1) = exp(scores(j + 1) - readPeak);
      readTotal = readTotal + scores(j + 1);
    end
    for j = 0:(slots - 1)
      forward = 0.0;
      backward = 0.0;
      for g = 0:(slots - 1)
        forward = forward + links(j * slots + g + 1) * reads(i * slots + g + 1);
        backward = backward + links(g * slots + j + 1) * reads(i * slots + g + 1);
      end
      nextRead(j + 1) = modes(i * 3 + 1) * backward + modes(i * 3 + 1 + 1) * (scores(j + 1) / readTotal) + modes(i * 3 + 2 + 1) * forward;
    end
    for j = 0:(slots - 1)
      reads(i * slots + j + 1) = nextRead(j + 1);
    end
    for k = 0:(width - 1)
      readSum = 0.0;
      for j = 0:(slots - 1)
        readSum = readSum + nextRead(j + 1) * memory(j * width + k + 1);
      end
      outReads(i * width + k + 1) = readSum;
    end
  end
  % Evaluate W, K, D, V and U in the same order as the controller.
  for l = 0:(neurons - 1)
    activation = bias(l + 1);
    for x = 0:(inputs - 1)
      activation = activation + weights(x * neurons + l + 1) * data(x + 1);
    end
    for i = 0:(heads - 1)
      for k = 0:(width - 1)
        activation = activation + keys((i * neurons + l) * width + k + 1) * outReads(i * width + k + 1);
      end
    end
    for i = 0:(heads - 1)
      for t = 0:(width + 5 - 1)
        activation = activation + decoder((i * neurons + l) * (width + 5) + t + 1) * rho(i * (width + 5) + t + 1);
      end
    end
    for s = 0:(3 * width + 3 - 1)
      activation = activation + projection(l * (3 * width + 3) + s + 1) * xi(s + 1);
    end
    for t = 0:(neurons - 1)
      activation = activation + recurrent(l * neurons + t + 1) * previous(t + 1);
    end
    hiddenInput = activation;
    hiddenDecay = exp(-abs(hiddenInput));
    hidden(l + 1) = 1.0 / (1.0 + hiddenDecay);
    if hiddenInput < 0.0
      hidden(l + 1) = hiddenDecay / (1.0 + hiddenDecay);
    end
  end
  for y = 0:(outputs - 1)
    projected = 0.0;
    for i = 0:(heads - 1)
      for k = 0:(width - 1)
        projected = projected + readout((i * outputs + y) * width + k + 1) * outReads(i * width + k + 1);
      end
    end
    for l = 0:(neurons - 1)
      projected = projected + direct(y * neurons + l + 1) * hidden(l + 1);
    end
    result(y + 1) = projected;
  end
  % Append the complete next state so independent instances never share storage.
  for j = 0:(neurons - 1)
    result(outputs + j + 1) = hidden(j + 1);
  end
  for j = 0:(slots * width - 1)
    result(outputs + neurons + j + 1) = memory(j + 1);
  end
  for j = 0:(slots - 1)
    result(outputs + neurons + slots * width + j + 1) = usage(j + 1);
  end
  for j = 0:(slots - 1)
    result(outputs + neurons + slots * width + slots + j + 1) = writes(j + 1);
  end
  for j = 0:(slots - 1)
    result(outputs + neurons + slots * width + slots + slots + j + 1) = precedence(j + 1);
  end
  for j = 0:(slots * slots - 1)
    result(outputs + neurons + slots * width + slots + slots + slots + j + 1) = links(j + 1);
  end
  for j = 0:(heads * slots - 1)
    result(outputs + neurons + slots * width + slots + slots + slots + slots * slots + j + 1) = reads(j + 1);
  end
end
