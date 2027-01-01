function [y,report,h] = channel(x,fs,p)
%CHANNEL Reproducible finite impulse response + attenuation + AWGN model.
% SNR is referenced to INPUT RMS. Changing attenuation does not lower noise.
% Delays are rounded to samples; the convolution tail is retained.
x = m03.validate_wave(x,fs);
validateattributes(p.snrDb,{'numeric'},{'scalar','real','nonnan'});
assert(p.snrDb~= -Inf,'m03:Channel','SNR cannot be -Inf.');
validateattributes(p.attenuationDb,{'numeric'},{'scalar','real','finite','>=',0,'<=',300});
validateattributes(p.delaysMs,{'numeric'},{'vector','real','finite','nonempty','>=',0,'<=',10000});
validateattributes(p.gains,{'numeric'},{'vector','real','finite','nonempty'});
validateattributes(p.seed,{'numeric'},{'scalar','integer','>=',0,'<=',2^32-1});
assert(numel(p.delaysMs)==numel(p.gains),'m03:Channel','Delays and gains must have the same length.');
delays = round(p.delaysMs(:)*fs/1000);
h = zeros(max(delays)+1,1);
for k=1:numel(delays), h(delays(k)+1)=h(delays(k)+1)+p.gains(k); end
signal = conv(x,h)*10^(-p.attenuationDb/20);
inputPower = mean(x.^2);
noiseRms = sqrt(inputPower)*10^(-p.snrDb/20);
previous = rng; restore = onCleanup(@()rng(previous));
rng(p.seed,'twister');
noise = noiseRms*randn(size(signal));
y = signal+noise;
report = struct('model','integer-delay FIR + attenuation + input-referenced AWGN', ...
    'parameters',p,'sampleRate',fs,'actualDelaysSamples',delays.', ...
    'inputSamples',numel(x),'outputSamples',numel(y), ...
    'inputRms',sqrt(inputPower),'noiseRmsRequested',noiseRms, ...
    'inputPeak',max(abs(x)),'outputPeak',max(abs(y)), ...
    'outsideUnitRange',nnz(abs(y)>1),'automaticNormalization',false);
sp=mean(signal.^2); np=mean(noise.^2);
if np==0
    report.measuredSnrDb=Inf;
elseif sp==0
    report.measuredSnrDb=-Inf;
else
    report.measuredSnrDb=10*log10(sp/np);
end
end
