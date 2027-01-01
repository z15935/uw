function paths = save_wave(stem,x,fs,meta)
%SAVE_WAVE MAT is authoritative; WAV is a scaled listening preview if needed.
if nargin<4, meta=struct; end
x = m03.validate_wave(x,fs);
folder = fileparts(stem);
if ~isempty(folder) && ~isfolder(folder), mkdir(folder); end
scale = max(1,max(abs(x))/0.99);
meta.previewDivisor = scale;
meta.sampleRate = fs; meta.samples = numel(x);
meta.matIsAuthoritative = true;
meta.savedAt = char(datetime('now','Format','yyyy-MM-dd''T''HH:mm:ss.SSS'));
save([char(stem) '.mat'],'x','fs','meta','-v7');
audiowrite([char(stem) '.wav'],x/scale,fs,'BitsPerSample',24);
m03.write_json([char(stem) '.json'],meta);
paths = struct('mat',[char(stem) '.mat'],'wav',[char(stem) '.wav'], ...
    'json',[char(stem) '.json'],'previewDivisor',scale);
end
