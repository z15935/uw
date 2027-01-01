function demo_rx_sync
% Simulate known underwater-receiver frames and validate preamble detection.
% Run demo_rx_sync in the MATLAB Command Window.
rngState = rng;
restoreRng = onCleanup(@() rng(rngState));
rng(4);

Fs = 48000;
carrierHz = 6000;
samplesPerSymbol = 24;
symbols = 2*randi([0,1], 143, 1) - 1;
baseband = repelem(symbols, samplesPerSymbol);
t = (0:numel(baseband)-1)' / Fs;
frame = baseband .* cos(2*pi*carrierHz*t);
preamble = frame(1:63*samplesPerSymbol);
frameLength = numel(frame);
threshold = 0.60;
minGap = frameLength;

% The payload is included so the detector searches through a whole capture.
examples = [1500, 7500, 0.15; 2300, 9100, 0.30; 300, 5700, 0.55];
fprintf('True starts       Detected starts   Correlation peaks\n');
for testIndex = 1:size(examples,1)
    delays = examples(testIndex,1:2);
    noiseStd = examples(testIndex,3);
    expected = delays(:) + 1;
    capture = zeros(delays(end) + frameLength + 600, 1);
    for start = expected.'
        capture(start:start+frameLength-1) = 0.6 * frame;
    end
    rx = capture + noiseStd * randn(size(capture));
    [detected, peaks, score] = rx_find_preamble(rx, preamble, threshold, minGap);
    assert(isequal(detected, expected), 'Unexpected preamble locations in case %d.', testIndex);
    fprintf('%5d %7d      %5d %7d     %.3f %.3f\n', ...
        expected(1), expected(2), detected(1), detected(2), peaks(1), peaks(2));
end

assert(isempty(rx_find_preamble(randn(size(rx)), preamble, threshold, minGap)), ...
    'The detector triggered on the noise-only capture.');
assert(isempty(rx_find_preamble(zeros(20,1), preamble, threshold, minGap)), ...
    'A short capture should not contain a complete preamble.');
fprintf('All frame locations and the noise-only and short-capture checks passed.\n');

figure('Name', 'Receiver preamble synchronization');
plot(score);
hold on;
plot(detected, peaks, 'ro');
yline(threshold, '--', 'Detection threshold');
xlabel('Candidate preamble start (sample)');
ylabel('Normalized correlation');
title('Detected preambles in the simulated capture');
grid on;
end
