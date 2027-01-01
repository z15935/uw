function c = uw_config()
% 第一版离线协议。扫频后在这里改参数，三方一起更新 MAT 和模板。
c.FsWave = 48000;
c.FsSpeech = 8000;
c.fc = 12000;
c.Rs = 4000;
c.sps = c.FsWave/c.Rs;
c.beta = 0.35;
c.span = 10;
c.guard = round(0.050*c.FsWave);
c.frameRms = 0.16;                 % 含成形尾，不含帧间静默
c.speechBlock = 800;
c.headBits = 40;
c.crcBits = 16;
bw = (1+c.beta)*c.Rs;
assert(c.fc>bw/2 && c.fc+bw/2<c.FsWave/2,'Carrier band out of range');
assert(c.sps==round(c.sps) && c.sps>=3 && mod(c.span,2)==0);
% 六级序列，初值六个 1，产生 63 比特
p = true(63,1);
for k=1:57
    p(k+6) = xor(p(k),p(k+1));
end
c.preambleBits = p;
% 单位能量根升余弦，时间以符号周期为单位
b = c.beta;
t = (-c.span*c.sps/2:c.span*c.sps/2)'/c.sps;
h = zeros(size(t));
i = t==0;
j = abs(abs(4*b*t)-1)<1e-12;
m = ~(i|j);
h(i) = 1-b+4*b/pi;
h(j) = b/sqrt(2)*((1+2/pi)*sin(pi/(4*b))+(1-2/pi)*cos(pi/(4*b)));
u = t(m);
h(m) = (sin(pi*u*(1-b))+4*b*u.*cos(pi*u*(1+b)))./(pi*u.*(1-(4*b*u).^2));
c.rrc = h/norm(h);
% 截到首个帧头脉冲之前。相关峰对应第一个成形样点。
x = uw_carrier(1-2*double(p),c);
c.preambleWave = x(1:numel(p)*c.sps);
end