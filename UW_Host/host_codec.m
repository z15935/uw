function y=host_codec(action,x,n,codec)
if codec==2
    if action=="encode"
        bits=false(2*numel(x),1);
        for j=1:800:numel(x)
            ix=j:min(j+799,numel(x));
            bits(2*j-1:2*ix(end))=uw_adpcm('encode',x(ix));
        end
        bits(end+1:8*ceil(numel(bits)/8))=0;
        y=uint8(2.^(7:-1:0)*double(reshape(bits,8,[])))';
    else
        assert(numel(x)==ceil(n/4));
        bits=reshape(dec2bin(x,8)'=='1',[],1); y=zeros(n,1);
        for j=1:800:n
            ix=j:min(j+799,n);
            y(ix)=uw05_adpcm(bits(2*j-1:2*ix(end)));
        end
    end
    return
end
assert(codec==1)
% Run the two upstream Codec 2 CLIs with ASCII relative paths.
base=fileparts(mfilename('fullpath'));
folder=tempname;
mkdir(folder);
old=pwd; clean=onCleanup(@()finish(old,folder));
cd(folder)
if action=="encode"
    validateattributes(x,{'double'},{'vector','finite','real','nonempty','<=',1,'>=',-1});
    x=x(:); x(end+1:320*ceil(numel(x)/320))=0;
    savebin('in.raw',int16(x*32767),'int16');
    runcli(base,'c2enc','in.raw out.bin');
    b=readbin('out.bin','*uint8');
    assert(numel(b)==numel(x)/80,'Codec 2 frame size error');
    bits=reshape(dec2bin(b,8)'=='1',32,[]);
    bits=reshape(bits(1:28,:),[],1);
    bits(end+1:8*ceil(numel(bits)/8))=0;
    y=uint8(2.^(7:-1:0)*double(reshape(bits,8,[])))';
else
    assert(action=="decode" && numel(x)==ceil(28*ceil(n/320)/8));
    bits=reshape(dec2bin(x,8)'=='1',[],1);
    frames=reshape(bits(1:28*ceil(n/320)),28,[]);
    frames(29:32,:)=false;
    b=uint8(2.^(7:-1:0)*double(reshape(frames,8,[])))';
    savebin('in.bin',b,'uint8');
    runcli(base,'c2dec','in.bin out.raw');
    samples=readbin('out.raw','*int16');
    assert(numel(samples)==320*ceil(n/320),'Codec 2 decode size error');
    y=double(samples(1:n))/32768;
end
end
function runcli(base,exe,args)
% ProcessBuilder avoids shell quoting for Chinese paths.
p=java.lang.ProcessBuilder({fullfile(base,'codec',[exe '.exe']),'700C',strtok(args),extractAfter(args,' ')});
p.directory(java.io.File(pwd)); p.redirectErrorStream(true);
p.redirectOutput(java.io.File(fullfile(pwd,'log.txt')));
proc=p.start();
assert(proc.waitFor()==0,'Codec 2 error: %s',fileread('log.txt'));
end
function savebin(file,x,fmt)
f=fopen(file,'wb','ieee-le'); assert(f>=0); c=onCleanup(@()fclose(f));
assert(fwrite(f,x,fmt)==numel(x));
end
function x=readbin(file,fmt)
f=fopen(file,'rb','ieee-le'); assert(f>=0); c=onCleanup(@()fclose(f));
x=fread(f,inf,fmt);
end
function finish(old,folder)
cd(old); rmdir(folder,'s');
end
