function report = udp_send(x,fs,c,cancelFcn)
%UDP_SEND Laboratory-only waveform transport. No retransmission or ACK.
m03.require_network(c); % Must be first, before DNS resolution or sockets.
if nargin<4, cancelFcn=@()false; end
x=m03.validate_wave(x,fs);
assert(numel(x)<=c.udp.maxSamples,'m03:UDPSize','Waveform exceeds configured limit.');
validateattributes(c.udp.port,{'numeric'},{'scalar','integer','>=',1,'<=',65535});
validateattributes(c.udp.chunkSamples,{'numeric'},{'scalar','integer','>=',1,'<=',256});
validateattributes(c.udp.paceSeconds,{'numeric'},{'scalar','finite','>=',0,'<=',1});
address=javaMethod('getByName','java.net.InetAddress',char(c.udp.host));
socket=javaObject('java.net.DatagramSocket');
cleanup=onCleanup(@()socket.close());
session=randi([1 2^32-1]); count=ceil(numel(x)/c.udp.chunkSamples);
clock=tic; bytesSent=0; sent=0; cancelled=false;
for index=1:count
    if mod(index-1,20)==0
        drawnow limitrate;
        if cancelFcn(), cancelled=true; break; end
    end
    first=(index-1)*c.udp.chunkSamples+1;
    last=min(numel(x),first+c.udp.chunkSamples-1);
    p=struct('session',session,'index',index,'count',count,'fs',fs, ...
        'totalSamples',numel(x),'offset',first-1);
    bytes=m03.encode_packet(x(first:last),p);
    packet=javaObject('java.net.DatagramPacket',typecast(bytes,'int8'), ...
        numel(bytes),address,c.udp.port);
    socket.send(packet); bytesSent=bytesSent+numel(bytes); sent=sent+1;
    if c.udp.paceSeconds>0, pause(c.udp.paceSeconds); end
end
report=struct('mode','LAB_UDP_NOT_UNDERWATER','session',session, ...
    'destination',c.udp.host,'port',c.udp.port,'chunksSent',sent,'expectedChunks',count, ...
    'samples',numel(x),'sampleRate',fs,'bytesSent',bytesSent, ...
    'seconds',toc(clock),'deliveryConfirmed',false,'cancelled',cancelled);
end
