function unlock_voices(keyfile)
% 仅在本机首次安装。已有库不覆盖。
root=fileparts(mfilename('fullpath'));
file=fullfile(root,'UW04','speaker_templates.mat');
assert(~isfile(file),'已有本地声纹库，未覆盖。');
if nargin==0
    [n,d]=uigetfile('*.key','选择组内私下分发的密钥');
    if isequal(n,0), return; end
    keyfile=fullfile(d,n);
end
key=readbytes(keyfile);
assert(numel(key)==32,'密钥长度不符');
p=readbytes(fullfile(root,'UW04','voices.enc'));
cipher=javax.crypto.Cipher.getInstance('AES/GCM/NoPadding');
cipher.init(2,javax.crypto.spec.SecretKeySpec(key,'AES'),javax.crypto.spec.GCMParameterSpec(128,p(1:12)));
raw=cipher.doFinal(p(13:end));
tmp=[tempname(fullfile(root,'UW04')) '.mat'];
f=fopen(tmp,'wb'); assert(f>=0);
guard=onCleanup(@()fclose(f)); assert(fwrite(f,raw,'int8')==numel(raw)); clear guard
s=load(tmp,'users','threshold','rule');
assert(numel(s.users)==6 && isfield(s,'rule') && isscalar(s.threshold));
movefile(tmp,file);
disp('六人模板安装成功，请重新打开接收界面。');
end
function bytes=readbytes(file)
f=fopen(file,'rb'); assert(f>=0);
guard=onCleanup(@()fclose(f)); bytes=fread(f,inf,'*int8');
end
