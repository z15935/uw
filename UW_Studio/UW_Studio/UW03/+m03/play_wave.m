function player = play_wave(x,fs,device)
%PLAY_WAVE Explicit physical output only; caller retains player and may stop it.
x=m03.validate_wave(x,fs);
assert(device.confirmed,'m03:DeviceUnconfirmed', ...
    'Confirm actual device, passband, sample rate and interface limits first.');
assert(fs==device.sampleRate,'m03:DeviceRate','Waveform rate differs from device rate.');
assert(isfinite(device.minHz) && isfinite(device.maxHz) && ...
    device.minHz>0 && device.maxHz<fs/2 && device.maxHz>device.minHz, ...
    'm03:DeviceBand','Device passband is missing or invalid.');
validateattributes(device.maxAmplitude,{'numeric'},{'scalar','finite','>',0,'<=',1});
assert(max(abs(x))<=device.maxAmplitude+1e-10,'m03:DeviceAmplitude', ...
    'Waveform exceeds the configured software amplitude limit. Scale explicitly first.');
assert(norm(x)>eps,'m03:EmptySignal','Waveform is silent.');
% Reject major out-of-band energy. This is not an electrical protection circuit.
n=2^nextpow2(numel(x)); X=abs(fft(x,n)).^2;
f=(0:n-1)'*fs/n; f=min(f,fs-f);
outside=f<device.minHz | f>device.maxHz;
assert(sum(X(outside))/sum(X)<.03,'m03:DeviceBand', ...
    'More than 3%% of waveform energy lies outside configured passband.');
player=audioplayer(x,fs,16,device.outputId);
play(player);
end
