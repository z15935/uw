function [frameStarts, peakScores, score] = rx_find_preamble(rx, preamble, threshold, minGap)
% Find frame starts using normalized correlation with a known passband preamble.
% minGap is the minimum separation, in samples, between accepted starts.
arguments
    rx (:,1) double {mustBeReal, mustBeFinite}
    preamble (:,1) double {mustBeReal, mustBeFinite}
    threshold (1,1) double {mustBeGreaterThan(threshold,0), mustBeLessThanOrEqual(threshold,1)} = 0.60
    minGap (1,1) double {mustBeInteger, mustBePositive} = numel(preamble)
end

template = preamble - mean(preamble);
templateNorm = norm(template);
assert(numel(template) >= 2 && templateNorm > 0, ...
    'The preamble must contain at least two distinct samples.');

frameStarts = zeros(0,1);
peakScores = zeros(0,1);
score = zeros(0,1);
if numel(rx) < numel(template)
    return
end

sampleCount = numel(template);
window = ones(sampleCount,1);
windowSum = conv(rx, window, 'valid');
windowPower = conv(rx.^2, window, 'valid');
centeredPower = max(windowPower - windowSum.^2 / sampleCount, 0);
numerator = abs(conv(rx, flipud(template), 'valid'));
score = min(numerator ./ (templateNorm * sqrt(max(centeredPower, realmin))), 1);
score(centeredPower <= eps(max(windowPower, realmin)) * sampleCount) = 0;

% Compare neighboring scores, then keep the strongest peak of each cluster.
isPeak = score >= threshold & score > [-Inf; score(1:end-1)] ...
    & score >= [score(2:end); -Inf];
candidates = find(isPeak);
[~, order] = sort(score(candidates), 'descend');
for index = candidates(order).'
    if all(abs(frameStarts - index) >= minGap)
        frameStarts(end+1,1) = index; %#ok<AGROW>
    end
end
frameStarts = sort(frameStarts);
peakScores = score(frameStarts);
end
