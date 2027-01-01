function report = evaluate_music(db,manifestFile,outFolder,opt)
%EVALUATE_MUSIC CSV columns: file,expectedTitle. Empty expectedTitle = unknown.
% file must reference held-out decoded audio, not a copy of the enrollment clip.
if nargin<4, c=m03.defaults; opt=c.matcher; end
if ~isfolder(outFolder), mkdir(outFolder); end
manifest=readtable(manifestFile,'TextType','string','Delimiter',',','VariableNamingRule','preserve');
assert(all(ismember({'file','expectedTitle'},manifest.Properties.VariableNames)), ...
    'm03:Manifest','CSV requires file and expectedTitle.');
n=height(manifest); predicted=strings(n,1); expected=predicted;
correct=false(n,1); unknown=false(n,1); elapsed=zeros(n,1); score=elapsed;
for k=1:n
    file=manifest.file(k);
    if ~isfile(file), file=fullfile(fileparts(manifestFile),file); end
    [x,fs]=m03.read_wave(file); r=m03.match_audio(db,x,fs,opt);
    expected(k)=manifest.expectedTitle(k);
    unknown(k)=ismissing(expected(k)) || strlength(strtrim(expected(k)))==0;
    if r.recognized, predicted(k)=r.title; else, predicted(k)="UNKNOWN"; end
    if unknown(k), correct(k)=~r.recognized;
    else, correct(k)=r.recognized && predicted(k)==expected(k); end
    elapsed(k)=r.elapsedSeconds; score(k)=r.score;
end
rows=table(manifest.file,expected,predicted,unknown,correct,score,elapsed, ...
    'VariableNames',{'file','expectedTitle','predicted','expectedUnknown','correct','score','algorithmSeconds'});
writetable(rows,fullfile(outFolder,'music_trials.csv'));
report=struct('trials',n,'knownTrials',nnz(~unknown),'unknownTrials',nnz(unknown), ...
    'knownAccuracy',sum(correct & ~unknown)/max(1,nnz(~unknown)), ...
    'unknownFalseAccepts',nnz(unknown & ~correct), ...
    'meanAlgorithmSeconds',mean(elapsed),'thresholds',opt, ...
    'note','Algorithm time excludes acoustic transmission and clip accumulation.');
m03.write_json(fullfile(outFolder,'music_summary.json'),report);
end
