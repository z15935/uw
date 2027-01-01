function y = uw_adpcm(direction,x)
% 自定义 2 bit/sample 差分编解码。每帧清零状态，可独立恢复。
% 编码输入为 [-1,1] 单声道，解码输入为载荷比特，均返回列向量。
x = double(x(:));
enc = strcmpi(direction,'encode');
assert(enc || strcmpi(direction,'decode'));
if enc
    assert(all(isfinite(x) & abs(x)<=1));
    N = numel(x);
    y = false(2*N,1);
else
    assert(mod(numel(x),2)==0 && all(x==0 | x==1));
    N = numel(x)/2;
    y = zeros(N,1);
end
prev = 0;
step = 0.01;
for k=1:N
    pred = 0.90*prev;
    if enc
        delta = x(k)-pred;
        y(2*k-1) = delta<0;
        y(2*k) = abs(delta)>=step;
        neg = y(2*k-1);
        big = y(2*k);
    else
        neg = x(2*k-1);
        big = x(2*k);
    end
    prev = max(-1,min(1,pred+(1-2*neg)*(0.5+big)*step));
    step = min(0.6,max(1/32768,step*(0.76+0.94*big)));
    if ~enc, y(k)=prev; end
end
end