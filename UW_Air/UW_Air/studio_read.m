function y = studio_read(file,rate)
[x,fs] = audioread(file);
assert(~isempty(x) && all(isfinite(x(:))),'音频为空或异常。');
x = mean(x,2);
x = x-mean(x);
x = x/max(1,max(abs(x)));
y = uw02src.resample_audio(x,fs,rate);
y = y/max(1,max(abs(y)));
end
