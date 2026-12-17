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

function result = accelerator_addressing(keys, strength, memory, usage, allocation_gate, write_gate)
  if nargin == 1 && isstruct(keys)
    frame = keys;
    result = accelerator_addressing_frame( ...
        frame.slots, ...
        frame.width, ...
        frame.heads, ...
        frame.readKeys, ...
        frame.readStrength, ...
        frame.freeGate, ...
        frame.modes, ...
        frame.writeKey, ...
        frame.writeStrength, ...
        frame.erase, ...
        frame.value, ...
        frame.gates, ...
        frame.previous);
    return;
  end
% Combine content addressing with usage-based write allocation.
% keys[n], strength, memory[m,n], usage[m], allocation_gate, write_gate -> result[m].
  assert(isvector(keys) && ~isempty(keys));
  keys = keys(:);
  n = size(keys, 1);
  assert(isscalar(strength));
  assert(ndims(memory) <= 2 && ~isempty(memory));
  m = size(memory, 1);
  assert(size(memory, 2) == n);
  assert(isvector(usage) && ~isempty(usage));
  usage = usage(:);
  assert(size(usage, 1) == m);
  assert(isscalar(allocation_gate));
  assert(isscalar(write_gate));
  scores = zeros(m, 1);
  lookup = zeros(m, 1);
  order = zeros(m, 1);
  result = zeros(m, 1);
  for i = 0:(m - 1)
    dot = 0.0;
    aa = 0.0;
    bb = 0.0;
    for j = 0:(n - 1)
      dot = dot + (keys(j + 1) * memory(i + 1, j + 1));
      aa = aa + (keys(j + 1) * keys(j + 1));
      bb = bb + (memory(i + 1, j + 1) * memory(i + 1, j + 1));
    end
    scores(i + 1) = 0.0;
    if aa * bb > 0.0
      scores(i + 1) = strength * (dot / sqrt(aa * bb));
    end
  end
  peak = scores(0 + 1);
  for i = 0:(m - 1)
    if scores(i + 1) > peak
      peak = scores(i + 1);
    end
  end
  total = 0.0;
  for i = 0:(m - 1)
    scores(i + 1) = exp((scores(i + 1) - peak));
    total = total + scores(i + 1);
  end
  for i = 0:(m - 1)
    lookup(i + 1) = (scores(i + 1) / total);
  end
  for i = 0:(m - 1)
    position = 0;
    for j = 0:(m - 1)
      if (usage(j + 1) < usage(i + 1) || (usage(j + 1) == usage(i + 1) && j < i))
        position = position + 1;
      end
    end
    order(position + 1) = i;
  end
  prefix = 1.0;
  for i = 0:(m - 1)
    slot = order(i + 1);
    result(slot + 1) = ((1.0 - usage(slot + 1)) * prefix);
    prefix = prefix * usage(slot + 1);
  end
  for i = 0:(m - 1)
    result(i + 1) = (write_gate * ((allocation_gate * result(i + 1)) + ((1.0 - allocation_gate) * lookup(i + 1))));
  end
end

% Pass one structure with the fields in the frame signature and flat row-major vectors.
% PU-DNC frame. Use flat row-major arrays and positive 4-bit dimensions.
% Gates are write then allocation. Modes are backward, content, forward.
% Return the head read vectors followed by the next state.
% State order: memory, usage, write weights, precedence, links, read weights.
% Supply zeros after reset or a dimension change. Otherwise feed back the previous state.
% readKeys[heads * width], readStrength[heads], freeGate[heads], modes[heads * 3],
% writeKey[width], writeStrength[1], erase[width], value[width], gates[2], previous[slots *
% width + slots + slots + slots + slots * slots + heads * slots] -> result[heads * width +
% slots * width + slots + slots + slots + slots * slots + heads * slots].
function result = accelerator_addressing_frame(slots, width, heads, readKeys, readStrength, ...
    freeGate, modes, writeKey, writeStrength, erase, value, gates, previous)
  assert(~(slots > 15 || slots <= 0 || slots ~= fix(slots) || width > 15 || width <= 0 || ...
      width ~= fix(width) || heads > 15 || heads <= 0 || heads ~= fix(heads) || ...
      numel(readKeys) ~= heads * width || numel(readStrength) ~= heads || numel(freeGate) ~= heads || ...
      numel(modes) ~= heads * 3 || numel(writeKey) ~= width || numel(writeStrength) ~= 1 || ...
      numel(erase) ~= width || numel(value) ~= width || numel(gates) ~= 2 || ...
      numel(previous) ~= slots * width + slots + slots + slots + slots * slots + heads * slots));
  scores = zeros(1, slots);
  outReads = zeros(1, heads * width);
  memory = zeros(1, slots * width);
  usage = zeros(1, slots);
  writes = zeros(1, slots);
  precedence = zeros(1, slots);
  links = zeros(1, slots * slots);
  reads = zeros(1, heads * slots);
  nextRead = zeros(1, slots);
  result = zeros(1, heads * width + slots * width + slots + slots + slots + slots * slots + heads * slots);
  for j = 0:(slots * width - 1)
    memory(j + 1) = previous(j + 1);
  end
  for j = 0:(slots - 1)
    usage(j + 1) = previous(slots * width + j + 1);
  end
  for j = 0:(slots - 1)
    writes(j + 1) = previous(slots * width + slots + j + 1);
  end
  for j = 0:(slots - 1)
    precedence(j + 1) = previous(slots * width + slots + slots + j + 1);
  end
  for j = 0:(slots * slots - 1)
    links(j + 1) = previous(slots * width + slots + slots + slots + j + 1);
  end
  for j = 0:(heads * slots - 1)
    reads(j + 1) = previous(slots * width + slots + slots + slots + slots * slots + j + 1);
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
  for j = 0:(heads * width - 1)
    result(j + 1) = outReads(j + 1);
  end
  % Append the complete next state so independent instances never share storage.
  for j = 0:(slots * width - 1)
    result(heads * width + j + 1) = memory(j + 1);
  end
  for j = 0:(slots - 1)
    result(heads * width + slots * width + j + 1) = usage(j + 1);
  end
  for j = 0:(slots - 1)
    result(heads * width + slots * width + slots + j + 1) = writes(j + 1);
  end
  for j = 0:(slots - 1)
    result(heads * width + slots * width + slots + slots + j + 1) = precedence(j + 1);
  end
  for j = 0:(slots * slots - 1)
    result(heads * width + slots * width + slots + slots + slots + j + 1) = links(j + 1);
  end
  for j = 0:(heads * slots - 1)
    result(heads * width + slots * width + slots + slots + slots + slots * slots + j + 1) = reads(j + 1);
  end
end
