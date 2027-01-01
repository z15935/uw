function db = build_library(folder,outFile,p)
%BUILD_LIBRARY Index only user-provided local audio. No downloads or tracks included.
if nargin<3, c=m03.defaults; p=c.fingerprint; end
assert(isfolder(folder),'m03:Library','Audio folder does not exist.');
files=dir(folder); files=files(~[files.isdir]);
extensions={'.wav','.flac','.mp3','.m4a','.ogg'};
tracks=struct('id',{},'title',{},'artist',{},'file',{},'durationSeconds',{},'hashes',{});
hash=zeros(0,1,'uint32'); track=zeros(0,1,'uint32'); anchor=zeros(0,1);
for k=1:numel(files)
    [~,title,ext]=fileparts(files(k).name);
    if ~ismember(lower(ext),extensions), continue; end
    file=fullfile(folder,files(k).name);
    try
        [x,fs]=m03.read_wave(file); fp=m03.fingerprint(x,fs,p);
    catch problem
        warning('m03:LibraryRead','Skipping %s: %s',files(k).name,problem.message); continue;
    end
    if isempty(fp.hash), warning('m03:NoFingerprint','No usable peaks: %s',file); continue; end
    artist=''; split=strsplit(title,' - ');
    if numel(split)>1, artist=split{1}; title=strjoin(split(2:end),' - '); end
    id=numel(tracks)+1;
    tracks(id)=struct('id',id,'title',title,'artist',artist,'file',file, ...
        'durationSeconds',fp.durationSeconds,'hashes',numel(fp.hash));
    hash=[hash;fp.hash]; track=[track;repmat(uint32(id),numel(fp.hash),1)]; %#ok<AGROW>
    anchor=[anchor;fp.anchor]; %#ok<AGROW>
end
assert(~isempty(tracks),'m03:EmptyLibrary','No usable local audio was found.');
[hash,order]=sort(hash); track=track(order); anchor=anchor(order);
db=struct('version',1,'parameters',p,'tracks',tracks,'hash',hash, ...
    'track',track,'anchor',anchor,'createdAt', ...
    char(datetime('now','Format','yyyy-MM-dd''T''HH:mm:ss')));
if nargin>=2 && ~isempty(outFile)
    save(outFile,'db','-v7');
end
end
