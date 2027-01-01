function value = crc32(bytes)
%CRC32 Non-cryptographic transmission error detection (Java standard CRC32).
checksum=javaObject('java.util.zip.CRC32');
checksum.update(typecast(uint8(bytes(:)),'int8'));
value=uint32(checksum.getValue());
end
