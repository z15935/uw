function [rx, Fs, stats] = inspect_rx_wav(filename, channel)
% Load a receiver WAV without changing its samples and inspect one channel.
% Use inspect_rx_wav, or [rx, Fs] = inspect_rx_wav("capture.wav", 1).
if nargin < 1
    [name, location] = uigetfile('*.wav', 'Select the receiver recording');
    if isequal(name, 0)
        rx = [];
        Fs = [];
        stats = struct();
        return
    end
    filename = fullfile(location, name);
end
if nargin < 2
    channel = 1;
end

[recording, Fs] = audioread(filename);
validateattributes(channel, {'numeric'}, ...
    {'scalar', 'integer', 'positive', '<=', size(recording,2)});
rx = recording(:,channel);
assert(~isempty(rx), 'The WAV file contains no audio samples.');
stats = struct('sampleCount', numel(rx), 'channels', size(recording,2), ...
    'peak', max(abs(rx)), 'rms', sqrt(mean(rx.^2)), ...
    'nearFullScaleCount', nnz(abs(rx) >= 0.999));
fprintf('%d Hz | channel %d/%d | %.3f s | peak %.4f | RMS %.4f\n', ...
    Fs, channel, stats.channels, stats.sampleCount/Fs, stats.peak, stats.rms);
fprintf('Samples at or above 99.9%% of full scale: %d\n', stats.nearFullScaleCount);

% Use a short-window average for the spectrum so long captures remain usable.
segmentLength = min(numel(rx), 4096);
window = 0.5 - 0.5*cos(2*pi*(0:segmentLength-1)' / segmentLength);
if segmentLength == 1
    window = 1;
end
fftLength = max(2, 2^nextpow2(segmentLength));
bins = (0:fftLength/2)';
segmentStarts = unique(round(linspace(1, numel(rx)-segmentLength+1, 32)));
power = zeros(size(bins));
for start = segmentStarts
    segment = rx(start:start+segmentLength-1);
    spectrum = fft((segment-mean(segment)).*window, fftLength);
    power = power + abs(spectrum(bins+1)).^2 / (Fs * sum(window.^2));
end
power = power / numel(segmentStarts);
power(2:end-1) = 2 * power(2:end-1);

figure('Name', 'Receiver WAV inspection');
tiledlayout(2,1);
nexttile;
plot((0:numel(rx)-1)/Fs, rx);
xlabel('Time (s)');
ylabel('Sample amplitude');
grid on;
nexttile;
plot(bins * Fs / fftLength, 10*log10(max(power, realmin)));
xlabel('Frequency (Hz)');
ylabel('Power spectral density (dB/Hz)');
grid on;
end
