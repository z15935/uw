function test_host
root=fileparts(mfilename('fullpath'));
folder=tempname; mkdir(folder);
x=audioread(fullfile(root,'input_8k.wav')); x=x(1:32000);
t=host_front(4,folder,'neural',host_resample(x,8000,16000));
assert(numel(t.processed)==64000);
u=udpport("datagram","IPV4","LocalHost","127.0.0.1","Timeout",3);
v=udpport("datagram","IPV4","LocalHost","127.0.0.1","Timeout",3);
for c=1:2
    b=host_codec("encode",x,[],c);
    packets=host_packet('pack',b,numel(x),480,c);
    fprintf('codec=%d bytes=%d packets=%d\n',c,numel(b),numel(packets));
    assert(numel(b)==350*(c==1)+8000*(c==2));
    for k=numel(packets):-1:1
        write(u,packets{k}(:)','uint8','127.0.0.1',v.LocalPort);
    end
    received=read(v,numel(packets),'uint8');
    parts=cell(1,numel(packets));
    for k=1:numel(parts), parts{k}=uint8(received(k).Data(:)); end
    r=host_packet('join',[parts parts(1)]);
    assert(numel(r.audio)==32000 && norm(r.audio)>0);
    bad=packets{1}; bad(end)=bitxor(bad(end),uint8(1));
    [a,tail]=host_stream([uint8([0;255]);bad;packets{1}(1:20)]);
    assert(isempty(a)); [a,tail]=host_stream([tail;packets{1}(21:end);packets{1}]);
    assert(numel(a)==2 && isempty(tail));
    if c==2
        z=host_packet('join',parts(2:end)); assert(isequal(z.missing,18));
    end
    y=x(1:12001); b=host_codec("encode",y,[],c);
    p=host_packet('pack',b,numel(y),90,c);
    z=host_packet('join',p); assert(numel(z.audio)==12001);
end
disp('HOST_TEST_OK')
end
