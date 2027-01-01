function paths=export_uw04(stem,x,fs,meta)
%EXPORT_UW04 Keep canonical x/fs and compatibility aliases for supplied readers.
if nargin<4, meta=struct; end
x=m03.validate_wave(x,fs);
meta.compatibility='UW02 v1 / read04 / uw05_rx; aliases refer to the same waveform';
paths=m03.save_wave(stem,x,fs,meta);
% txWave lets original read04.m load the simulated/received waveform.
% rawWave is the 04 -> 05 raw-recording convention, not evidence of a hydrophone.
txWave=x; rawWave=x; FsWave=fs;
save(paths.mat,'txWave','rawWave','FsWave','-append');
end
