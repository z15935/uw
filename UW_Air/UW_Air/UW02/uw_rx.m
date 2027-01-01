function [r,z] = uw_rx(x,c)
% 05 参考实现：x(1) 已对准帧首，整数定时，零频偏。由前导估计复增益。
% 支持传入含后续帧的波形。先解固定头，不依赖发端 mode 或载荷真值。
if nargin<2, c=uw_config(); end
z = []; x = double(x(:));
L = numel(c.preambleBits);
H = L+c.headBits;
r = struct('ok',false,'mode','','seq',NaN,'nSamples',NaN,...
    'payloadBits',[],'frameBits',[],'dataSymbols',[],'preambleErrors',NaN);
if numel(x)<(H-1+c.span)*c.sps+1, return; end
n = (0:numel(x)-1)';
z = conv(2*x.*exp(-1i*2*pi*c.fc*n/c.FsWave),c.rrc);
z = z(1+c.span*c.sps:c.sps:numel(x));
a = mean(z(1:L).*(1-2*double(c.preambleBits)));
if abs(a)<1e-10, return; end
z = z/a;
prefix = real(z(1:H))<0;
r.preambleErrors = nnz(prefix(1:L)~=c.preambleBits);
b = prefix(L+1:H);
val = @(v) 2.^(numel(v)-1:-1:0)*double(v(:));
id = val(b(1:8));
r.seq = val(b(9:24));
N = val(b(25:40));
if id>1 || N==0 || mod(N,2)~=0, return; end
M = (N+c.crcBits)/(1+id);
if numel(z)<H+M, return; end
r.nSamples = (H+M-1+c.span)*c.sps+1;
w = z(H+(1:M));
if id==0
    r.mode='BPSK';
    body = real(w)<0;
else
    r.mode='QPSK';
    body = reshape([real(w)<0,imag(w)<0].',[],1);
end
r.dataSymbols = w(1:N/(1+id));
r.payloadBits = body(1:N);
r.frameBits = [prefix;body];
r.ok = isequal(uw_crc([b;r.payloadBits]),body(N+1:end));
end