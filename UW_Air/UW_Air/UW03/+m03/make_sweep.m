function [x,meta] = make_sweep(fs,f0,f1,seconds,amplitude)
%MAKE_SWEEP Generate a tapered linear chirp; never plays it.
validateattributes(fs,{'numeric'},{'scalar','integer','>=',1000,'<=',384000});
validateattributes(f0,{'numeric'},{'scalar','finite','>',0,'<',fs/2});
validateattributes(f1,{'numeric'},{'scalar','finite','>',f0,'<',fs/2});
validateattributes(seconds,{'numeric'},{'scalar','finite','>=',.1,'<=',60});
validateattributes(amplitude,{'numeric'},{'scalar','finite','>',0,'<=',1});
n = round(seconds*fs); t=(0:n-1)'/fs;
x=amplitude*sin(2*pi*(f0*t+0.5*(f1-f0)/seconds*t.^2));
edge=min(round(.02*fs),floor(n/4));
ramp=sin(linspace(0,pi/2,edge)').^2;
x(1:edge)=x(1:edge).*ramp;
x(end-edge+1:end)=x(end-edge+1:end).*flipud(ramp);
meta=struct('kind','linear_sweep','f0Hz',f0,'f1Hz',f1, ...
    'seconds',seconds,'amplitude',amplitude,'sampleRate',fs, ...
    'note','Software probe; actual device limits must be confirmed before output.');
end
