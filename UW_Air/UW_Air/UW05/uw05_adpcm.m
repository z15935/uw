function x=uw05_adpcm(bits)
% 本批 02 样例的 2 bit ADPCM 兼容实现。每个载荷独立初始化。
assert(mod(numel(bits),2)==0 && all(bits(:)==0 | bits(:)==1));
q=0; step=.01; x=zeros(numel(bits)/2,1);
for i=1:numel(x)
    large=double(bits(2*i)); signBit=double(bits(2*i-1));
    q=.9*q+(1-2*signBit)*(.5+large)*step;
    q=max(-1,min(1,q)); % UW02: saturate state before next prediction
    x(i)=q;
    if large, step=min(.6,(0.76+0.94)*step); else, step=max(1/32768,.76*step); end
end
end
