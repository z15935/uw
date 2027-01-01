function crc = uw_crc(bits)
% CRC-16/CCITT-FALSE, init FFFF, poly 1021, MSB first, xorout 0000
r = uint16(65535);
for k=1:numel(bits)
    feedback = xor(r>=32768,logical(bits(k)));
    r = bitshift(r,1);
    if feedback
        r = bitxor(r,uint16(4129));
    end
end
crc = uw_bits(r,16);
end