function y = resample_audio(x,fs,target)
%RESAMPLE_AUDIO Base MATLAB windowed-sinc resampler for fingerprint input.
x=uw02src.validate_wave(x,fs);
if fs==target, y=x; return; end
validateattributes(target,{'numeric'},{'scalar','integer','>=',1000,'<=',384000});
half=40; offsets=-half:half;
cutoff=.47*min(1,target/fs); % Relative to input sample rate.
n=max(1,floor((numel(x)-1)*target/fs)+1);
y=zeros(n,1); window=.5+.5*cos(pi*offsets/(half+1));
for first=1:1024:n
    range=first:min(n,first+1023);
    position=(range'-1)*fs/target+1;
    center=floor(position); indices=center+offsets;
    delta=position-indices; z=2*cutoff*delta;
    kernel=ones(size(z)); nonzero=abs(z)>eps;
    kernel(nonzero)=sin(pi*z(nonzero))./(pi*z(nonzero));
    kernel=2*cutoff*kernel.*window;
    valid=indices>=1 & indices<=numel(x); kernel=kernel.*valid;
    indices=max(1,min(numel(x),indices));
    y(range)=sum(x(indices).*kernel,2)./(sum(kernel,2)+eps);
end
end
