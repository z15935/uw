function udp_receiver_fixture(outFolder,port)
root=fileparts(fileparts(mfilename('fullpath'))); addpath(root);
if ~isfolder(outFolder), mkdir(outFolder); end
c=m03.defaults; c.poolMode=false; c.udp.port=port; c.udp.timeoutSeconds=30;
[x,fs,report]=m03.udp_receive(c,fullfile(outFolder,'received'),@()false,@ready);
save(fullfile(outFolder,'received_result.mat'),'x','fs','report');
assert(report.complete && fs==48000 && numel(x)==8193,'m03:Loopback','UDP transfer incomplete.');
assert(max(abs(x-double(single(linspace(-.2,.2,8193)'))))==0);
m03.write_json(fullfile(outFolder,'receiver_pass.json'),report);
    function ready
        fid=fopen(fullfile(outFolder,'ready.flag'),'w'); fprintf(fid,'ready'); fclose(fid);
    end
end
