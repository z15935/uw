function c = air_profile
% 两端共享固定时长及训练符号，无需传送文件或参考帧首。
c.fs = 48000;
c.frames = 40;
c.n = 1024;
c.cp = 384;
c.bins = (32:191)';
c.symbols = 12;
c.packet = (c.n+c.cp)*c.symbols;
c.stride = c.packet+480;
c.seconds = c.stride*c.frames/c.fs;
stream = RandStream('mt19937ar','Seed',6401);
c.reference = exp(1i*pi/2*randi(stream,4,numel(c.bins),1));
c.order = randperm(stream,numel(c.bins)*(c.symbols-1));
c.scramble = 1-2*randi(stream,[0 1],numel(c.order),2);
s = zeros(c.n,1);
s(c.bins+1) = c.reference;
c.template = real(ifft(s));
end
