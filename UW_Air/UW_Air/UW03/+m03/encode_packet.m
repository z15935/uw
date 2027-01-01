function bytes = encode_packet(samples,p)
%ENCODE_PACKET M03W v1: 40-byte header, float32 payload, all big-endian.
samples=m03.validate_wave(samples,p.fs);
assert(numel(samples)<=256,'m03:Packet','Maximum 256 samples per packet.');
assert(all(abs(samples)<=double(realmax('single'))),'m03:Packet','float32 overflow.');
assert(p.index>=1 && p.index<=p.count && p.offset>=0 && ...
    p.offset+numel(samples)<=p.totalSamples,'m03:Packet','Invalid packet range.');
head=[uint8('M03W') pack16(1) pack16(0) pack32(p.session) ...
    pack32(p.index) pack32(p.count) pack32(p.fs) ...
    pack32(p.totalSamples) pack32(p.offset) pack16(numel(samples)) pack16(0)];
singleSamples=single(samples);
[~,~,endian]=computer;
if endian=='L', singleSamples=swapbytes(singleSamples); end
payload=reshape(typecast(singleSamples,'uint8'),1,[]);
check=m03.crc32([head payload]);
bytes=[head pack32(check) payload];
end
function b=pack16(v)
v=uint16(v); b=uint8([bitshift(v,-8),bitand(v,255)]);
end
function b=pack32(v)
v=uint32(v); b=uint8([bitshift(v,-24),bitand(bitshift(v,-16),255), ...
    bitand(bitshift(v,-8),255),bitand(v,255)]);
end
