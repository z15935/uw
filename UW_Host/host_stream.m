function [packets,buf]=host_stream(buf)
% Extract UV1 frames from partial, noisy or concatenated serial reads.
buf=uint8(buf(:)); packets={};
while numel(buf)>=17
    if ~isequal(buf(1:3),uint8([85;86;1]))
        buf=buf(2:end); continue
    end
    n=21+[256 1]*double(buf(16:17));
    if n<=21 || n>500, buf=buf(2:end); continue; end
    if numel(buf)<n, return; end
    try
        host_packet('parse',buf(1:n));
        packets{end+1}=buf(1:n); %#ok<AGROW>
        buf=buf(n+1:end);
    catch
        buf=buf(2:end);
    end
end
end
