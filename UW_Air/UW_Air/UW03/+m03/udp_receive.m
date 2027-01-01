function [x,fs,report] = udp_receive(c,stem,cancelFcn,readyFcn)
%UDP_RECEIVE Bounded wait, CRC/gap detection; missing samples are never hidden.
m03.require_network(c);
if nargin<2, stem=''; end
if nargin<3, cancelFcn=@()false; end
if nargin<4, readyFcn=@()[]; end
if ~isempty(stem)
    folder=fileparts(stem);
    if ~isempty(folder) && ~isfolder(folder), mkdir(folder); end
end
validateattributes(c.udp.timeoutSeconds,{'numeric'},{'scalar','finite','>',0,'<=',600});
socket=javaObject('java.net.DatagramSocket',c.udp.port);
cleanup=onCleanup(@()socket.close());
socket.setSoTimeout(100); socket.setReceiveBufferSize(4*1024*1024);
readyFcn();
s=[]; clock=tic; invalid=0; duplicate=0; other=0; cancelled=false;
while toc(clock)<c.udp.timeoutSeconds
    drawnow limitrate;
    if cancelFcn(), cancelled=true; break; end
    packet=javaObject('java.net.DatagramPacket',zeros(1,2048,'int8'),2048);
    try
        socket.receive(packet);
    catch problem
        if contains(problem.message,'SocketTimeoutException'), continue; end
        rethrow(problem);
    end
    raw=typecast(int8(packet.getData()),'uint8');
    try
        p=m03.decode_packet(raw(1:double(packet.getLength())),c.udp.maxSamples);
        [s,status]=m03.ingest_packet(s,p);
    catch
        invalid=invalid+1; continue;
    end
    duplicate=duplicate+strcmp(status,'duplicate');
    other=other+strcmp(status,'other_session');
    if s.complete, break; end
end
report=struct('mode','LAB_UDP_NOT_UNDERWATER','complete',false, ...
    'cancelled',cancelled,'seconds',toc(clock),'invalidPackets',invalid, ...
    'duplicatePackets',duplicate,'otherSessionPackets',other, ...
    'chunksReceived',0,'expectedChunks',0,'samplesReceived',0, ...
    'missingSamples',0,'session',NaN);
x=[]; fs=[];
if ~isempty(s)
    fs=s.fs; report.session=s.session; report.complete=s.complete;
    report.chunksReceived=nnz(s.seen); report.expectedChunks=s.count;
    report.samplesReceived=nnz(s.received);
    report.missingSamples=nnz(~s.received);
    if s.complete
        x=s.x;
        if ~isempty(stem), m03.save_wave(stem,x,fs,report); end
    elseif ~isempty(stem)
        partial=s;
        save([char(stem) '_partial.mat'],'partial','report','-v7');
    end
end
if ~isempty(stem), m03.write_json([char(stem) '_udp_report.json'],report); end
end
