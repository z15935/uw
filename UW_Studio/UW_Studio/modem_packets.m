function result=modem_packets(action,folder,x)
% UW v1. 2x100ms per packet. This is application data for a vendor encoder.
studio_setup;
if string(action)=="pack"
    mkdir(folder);
    result=ceil(numel(x)/1600);
    assert(result>=1 && result<=32768);
    sid=randi([0 255],4,1,'uint8');
    for k=1:result
        y=x(1600*(k-1)+1:min(end,1600*k));
        bits=uw_adpcm('encode',y(1:min(end,800)));
        if numel(y)>800, bits=[bits;uw_adpcm('encode',y(801:end))]; end
        bits(end+1:8*ceil(numel(bits)/8))=false;
        body=uint8(2.^(7:-1:0)*double(reshape(bits,8,[])))';
        p=[uint8([85;87;1]);sid;be(k);be(result);be(numel(y));body];
        p=[p;check(p)];
        f=fopen(fullfile(folder,sprintf('%05d.bin',k)),'wb'); assert(f>=0);
        guard=onCleanup(@()fclose(f));
        assert(fwrite(f,p,'uint8')==numel(p)); clear guard
    end
    return
end
assert(string(action)=="unpack");
files=dir(fullfile(folder,'*.bin')); assert(~isempty(files),'无应用包');
for j=1:numel(files)
    assert(files(j).bytes>=18 && files(j).bytes<=417,'长度异常');
    f=fopen(fullfile(files(j).folder,files(j).name),'rb'); assert(f>=0);
    guard=onCleanup(@()fclose(f)); p=fread(f,inf,'*uint8'); clear guard
    assert(isequal(p(1:3),uint8([85;87;1])) && isequal(check(p(1:end-4)),p(end-3:end)),'包头或 CRC32 错误');
    k=num(p(8:9)); N=num(p(10:11)); n=num(p(12:13));
    assert(k>=1 && k<=N && N<=32768 && n>=1 && n<=1600 && (k==N || n==1600) && numel(p)==17+ceil(n/4));
    if j==1, sid=p(4:7); parts=cell(N,1); end
    assert(isequal(sid,p(4:7)) && N==numel(parts),'不同会话混入');
    assert(isempty(parts{k}) || isequal(parts{k},p),'重复包冲突');
    parts{k}=p;
end
missing=find(cellfun(@isempty,parts));
assert(isempty(missing),'需重传序号 %s',mat2str(missing'));
for k=1:N
    p=parts{k}; n=num(p(12:13));
    bits=reshape(dec2bin(p(14:end-4),8)'=='1',[],1);
    y=uw05_adpcm(bits(1:min(1600,2*n)));
    if n>800, y=[y;uw05_adpcm(bits(1601:2*n))]; end
    parts{k}=y;
end
result=vertcat(parts{:});
audiowrite(fullfile(folder,'recovered.wav'),result,8000);
end
function b=be(n)
b=uint8([floor(n/256);mod(n,256)]);
end
function n=num(b)
n=[256 1]*double(b);
end
function b=check(p)
crc=java.util.zip.CRC32;
crc.update(typecast(p,'int8')); v=double(crc.getValue());
b=[be(floor(v/65536));be(mod(v,65536))];
end
