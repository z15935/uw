function crc=uw05_crc(bits)
% CRC-16/CCITT-FALSE，逐位，兼容 938 bit 非整字节尾帧。
crc=uint16(65535);
for i=1:numel(bits)
    fb=xor(crc>=32768,logical(bits(i)));
    crc=bitshift(crc,1);
    if fb,crc=bitxor(crc,uint16(4129));end
end
end
