function result = host_front(durationSec, outputDir, processingMode, samples)
%PART01_CAPTURE_DEMO Record speech, apply spectral subtraction and mark VAD.
%   RESULT = PART01_CAPTURE_DEMO() records 8 seconds from the default
%   microphone at 16 kHz, saves WAV/MAT results, and plots the recordings.
%   Keep the first 0.5 seconds quiet so the denoiser can estimate noise.
%   PART01_CAPTURE_DEMO(8, [], 'original') bypasses denoising. The default
%   mode is 'spectral'.
%
%   RESULT.frames.pcm is an N-by-320 int16 matrix (20 ms per row at 16 kHz)
%   for handoff to Part 02. RESULT.frames.vad and timestampSec have one
%   value per row. The PCM samples are normalized to the int16 range.

if nargin < 1 || isempty(durationSec)
    durationSec = 8;
end
if nargin < 2 || isempty(outputDir)
    outputDir = fullfile(fileparts(mfilename('fullpath')), 'part01_results');
end
if nargin < 3 || isempty(processingMode)
    processingMode = 'spectral';
end
if ~(ischar(processingMode) || (isstring(processingMode) && isscalar(processingMode)))
    error('Expected original, spectral or neural.');
end
processingMode = lower(char(processingMode));
if ~ismember(processingMode, {'original','spectral','neural'})
    error('Expected original, spectral or neural.');
end
validateattributes(durationSec, {'numeric'}, {'scalar','real','finite','positive'});

fs = 16000;
bitsPerSample = 16;
channels = 1;
frameMs = 20;
frameSamples = round(fs * frameMs / 1000);
quietSec = min(0.5, durationSec / 4);

if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

fprintf('Part 01 microphone capture\n');
fprintf('Sample rate: %d Hz, mono, %d-bit PCM\n', fs, bitsPerSample);
fprintf('Keep the first %.1f seconds quiet for noise estimation.\n', quietSec);
if nargin<4
    recorder = audiorecorder(fs, bitsPerSample, channels);
    recordblocking(recorder, durationSec);
    raw = getaudiodata(recorder, 'double');
else
    raw = samples;
end
raw = raw(:);
if isempty(raw)
    error('No microphone samples were captured. Check the selected input device.');
end

% Remove DC offset and prevent accidental values outside the audio range.
raw = raw - mean(raw);
raw = min(max(raw, -1), 1);

clean = spectralSubtract(raw, fs, quietSec,strcmp(processingMode,'neural'));
if strcmp(processingMode, 'original')
    processed = raw;
else
    processed = clean;
end
[vad, frameRms, noiseRms] = detectSpeechFrames(processed, fs, frameSamples, quietSec);

% The interface to Part 02 uses fixed 20 ms frames, preserving silence.
frameCount = ceil(numel(processed) / frameSamples);
padded = [processed; zeros(frameCount * frameSamples - numel(processed), 1)];
pcmDouble = reshape(padded, frameSamples, frameCount).';
pcmInt16 = int16(round(max(-1, min(1, pcmDouble)) * 32767));
timestamps = (0:frameCount-1).' * (frameSamples / fs);
vad = vad(:);
if numel(vad) < frameCount
    vad(end+1:frameCount, 1) = false;
elseif numel(vad) > frameCount
    vad = vad(1:frameCount);
end

result.sampleRate = fs;
result.channels = channels;
result.bitsPerSample = bitsPerSample;
result.raw = raw;
result.denoised = clean;
result.processed = processed;
result.processingMode = processingMode;
result.vad.frameRms = frameRms(:);
result.vad.noiseRms = noiseRms;
result.vad.isSpeech = vad;
result.frames.pcm = pcmInt16;
result.frames.vad = vad;
result.frames.timestampSec = timestamps;
result.frames.frameSamples = frameSamples;
result.frames.frameDurationSec = frameSamples / fs;

rawPath = fullfile(outputDir, 'part01_raw.wav');
cleanPath = fullfile(outputDir, 'part01_denoised.wav');
matPath = fullfile(outputDir, 'part01_frames.mat');
audiowrite(rawPath, raw, fs);
audiowrite(cleanPath, clean, fs);
save(matPath, 'result', '-v7');

if nargin<4
    plotResults(raw, processed, fs, frameSamples, vad, outputDir,processingMode);
end
fprintf('Saved raw audio:      %s\n', rawPath);
fprintf('Saved denoised audio: %s\n', cleanPath);
fprintf('Saved Part 02 frames: %s\n', matPath);
fprintf('Mode: %s; frames: %d; VAD speech frames: %d; noise RMS: %.5f\n', ...
    processingMode, frameCount, nnz(vad), noiseRms);
end

function clean = spectralSubtract(x, fs, quietSec,neural)
% Short-time power spectral subtraction with overlap-add reconstruction.
frameLen = round(0.032 * fs);
hop = round(frameLen / 2);
nfft = 2^nextpow2(frameLen);
% Build a Hamming window directly so Signal Processing Toolbox is not needed.
window = 0.54 - 0.46 * cos(2*pi*(0:frameLen-1).' / frameLen);
starts = 1:hop:numel(x);
noiseFrameCount = max(1, min(numel(starts), floor(quietSec * fs / hop)));
powerFrames = zeros(nfft/2 + 1, noiseFrameCount);
for k = 1:noiseFrameCount
    frame = getFrame(x, starts(k), frameLen) .* window;
    spectrum = fft(frame, nfft);
    powerFrames(:, k) = abs(spectrum(1:nfft/2+1)).^2;
end
noisePower = mean(powerFrames, 2);

clean = zeros(size(x));
weightSum = zeros(size(x));
for k = 1:numel(starts)
    first = starts(k);
    frame = getFrame(x, first, frameLen) .* window;
    spectrum = fft(frame, nfft);
    positive = spectrum(1:nfft/2+1);
    power = abs(positive).^2;
    if neural
        magnitude = abs(positive).*host_mask(power,noisePower);
    else
        estimatedPower = max(power - 1.5 * noisePower, 0.02 * noisePower);
        magnitude = sqrt(estimatedPower);
    end
    filteredPositive = magnitude .* exp(1i * angle(positive));
    filteredSpectrum = [filteredPositive; conj(filteredPositive(end-1:-1:2))];
    filteredFrame = real(ifft(filteredSpectrum, nfft));
    filteredFrame = filteredFrame(1:frameLen) .* window;
    last = min(first + frameLen - 1, numel(x));
    count = last - first + 1;
    clean(first:last) = clean(first:last) + filteredFrame(1:count);
    weightSum(first:last) = weightSum(first:last) + window(1:count).^2;
end
clean = clean ./ max(weightSum, 1e-8);
clean = clean - mean(clean);
peak = max(abs(clean));
if peak > 1
    clean = clean / peak;
end
end

function frame = getFrame(x, first, frameLen)
frame = zeros(frameLen, 1);
last = min(first + frameLen - 1, numel(x));
if last >= first
    frame(1:last-first+1) = x(first:last);
end
end

function [speech, rmsValues, noiseRms] = detectSpeechFrames(x, fs, frameSamples, quietSec)
frameCount = ceil(numel(x) / frameSamples);
padded = [x; zeros(frameCount * frameSamples - numel(x), 1)];
frames = reshape(padded, frameSamples, frameCount);
rmsValues = sqrt(mean(frames.^2, 1)).';
quietFrames = max(1, min(frameCount, floor(quietSec * fs / frameSamples)));
noiseRms = median(rmsValues(1:quietFrames));
threshold = max(2.5 * noiseRms, 0.006);
speech = rmsValues > threshold;

% Fill one-frame gaps and retain 2 frames before / 8 frames after speech.
for k = 2:frameCount-1
    if ~speech(k) && speech(k-1) && speech(k+1)
        speech(k) = true;
    end
end
base = speech;
speech = false(size(base));
preRoll = 2;
postRoll = 8;
active = find(base);
for k = 1:numel(active)
    first = max(1, active(k) - preRoll);
    last = min(frameCount, active(k) + postRoll);
    speech(first:last) = true;
end
end

function plotResults(raw, clean, fs, frameSamples, vad, outputDir,processingMode)
t = (0:numel(raw)-1) / fs;
frameTime = (0:numel(vad)-1) * frameSamples / fs;
fig = figure('Visible','off','Name', 'Part 01 - Capture, denoise and VAD', 'Color', 'w');
subplot(3,1,1);
plot(t, raw, 'Color', [0.35 0.35 0.55]); grid on;
ylabel('Amplitude'); title('Raw microphone input');
subplot(3,1,2);
plot(t, clean, 'Color', [0.05 0.45 0.70]); grid on;
ylabel('Amplitude'); title(processingMode);
subplot(3,1,3);
stairs(frameTime, double(vad), 'LineWidth', 1.2); grid on;
ylim([-0.1 1.1]); xlabel('Time (s)'); ylabel('VAD');
title('Speech activity (with pre-roll and post-roll)');
saveas(fig, fullfile(outputDir, 'part01_waveforms_vad.png')); close(fig);
end

