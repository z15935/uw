function out=host_packet(op,varargin)
% UV v1. One datagram = one application packet. Network order.
switch op
    case 'pack'
        [b,n,limit,codec]=deal(varargin{:});
        validateattributes(limit,{'double'},{'integer','scalar','>=',32,'<=',500});
        assert(n>=1 && n<=480000 && any(codec==[1 2]));
        chunk=limit-21; N=ceil(numel(b)/chunk);
        id=randi([0 255],4,1,'uint8'); out=cell(1,N);
        for k=1:N
            body=b((k-1)*chunk+1:min(k*chunk,end));
            p=[uint8([85;86;1;codec]);id;be(k,2);be(N,2);be(n,3);be(numel(body),2);body(:)];
            % Length includes only Codec 2 bytes.
            out{k}=[p;crc(p)];
        end
    case 'parse'
        p=varargin{1}(:);
        assert(isa(p,'uint8') && numel(p)>21 && numel(p)<=500 && isequal(p(1:3),uint8([85;86;1])) && ismember(p(4),[1 2]),'非 UV1 数据包');
        assert(isequal(p(end-3:end),crc(p(1:end-4))),'CRC32 校验失败');
        out=struct('sid',sprintf('%02X',p(5:8)),'k',val(p(9:10)),'N',val(p(11:12)), ...
            'n',val(p(13:15)),'body',p(18:end-4));
        out.codec=double(p(4));
        assert(out.n>=1 && out.n<=480000 && out.k>=1 && out.k<=out.N && out.N<=10910 && val(p(16:17))==numel(out.body),'包参数异常');
    case 'join'
        packets=varargin{1}; assert(~isempty(packets));
        head=host_packet('parse',packets{1}); parts=cell(1,head.N);
        for k=1:numel(packets)
            a=host_packet('parse',packets{k});
            assert(strcmp(head.sid,a.sid) && head.N==a.N && head.n==a.n && head.codec==a.codec,'混入不同会话');
            assert(isempty(parts{a.k}) || isequal(parts{a.k},a.body),'重复包冲突');
            parts{a.k}=a.body;
        end
        out=head; out.missing=find(cellfun(@isempty,parts)); out.audio=[];
        if isempty(out.missing)
            out.audio=host_codec("decode",vertcat(parts{:}),out.n,head.codec);
        end
    otherwise
        error('Unknown operation');
end
end
function b=crc(p)
c=java.util.zip.CRC32; c.update(typecast(p,'int8')); b=be(double(c.getValue()),4);
end
function b=be(v,len)
b=uint8(mod(floor(v./256.^(len-1:-1:0)),256))';
end
function v=val(b)
v=256.^(numel(b)-1:-1:0)*double(b);
end

