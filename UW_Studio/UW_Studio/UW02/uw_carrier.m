function x = uw_carrier(symbols,c)
% 每个突发帧独立起相。保留完整滤波器首尾，无额外零填充。
u = zeros((numel(symbols)-1)*c.sps+1,1);
u(1:c.sps:end) = symbols;
v = conv(u,c.rrc);
n = (0:numel(v)-1)';
x = real(v.*exp(1i*2*pi*c.fc*n/c.FsWave));
end