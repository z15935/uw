function [report,folder] = build_voices(source)
% 01–03 注册，04–05 留作校准，06–10 只在校准完成后评估。
root = studio_setup;
if nargin==0
    source = fullfile(fileparts(root),'six_sounds','m4a'); if ~isfolder(source), source=fullfile(fileparts(fileparts(root)),'six_sounds','m4a'); end
end
files = dir(source);
names = strings(0,1);
clips = strings(0,10);
for k=1:numel(files)
    f = files(k);
    if f.isdir, continue; end
    parts = regexpi(f.name,'^(.+?)[ _-]*(0?[1-9]|10)\.(wav|m4a|mp3|flac)$','tokens','once');
    if isempty(parts), continue; end
    whoName = strtrim(string(parts{1}));
    n = str2double(parts{2});
    i = find(names==whoName,1);
    if isempty(i)
        i = numel(names)+1;
        names(i,1) = whoName;
        clips(i,1:10) = "";
    end
    assert(clips(i,n)=="",'样本重复：%s',f.name);
    clips(i,n) = fullfile(f.folder,f.name);
end
N = numel(names);
assert(N>=2 && all(clips(:)~=""),'至少两名成员，每人需独立的 01 至 10 号文件。');
users = struct('name',{},'features',{});
features = cell(N,10);
for i=1:N
    for n=1:5
        features{i,n} = featureFromFile(clips(i,n));
    end
    users(i).name = char(names(i));
    users(i).features = [features{i,1:3}];
end
positive = zeros(N,2);
negative = zeros(N,2);
others = zeros(N*2,N-1);
for i=1:N
    for j=1:2
        [~,~,scores] = speaker_match(features{i,j+3},{users.features},0);
        positive(i,j) = scores(i);
        negative(i,j) = max(scores((1:N)~=i));
        others(i+(j-1)*N,:) = scores((1:N)~=i).';
    end
end
% 正样本拒绝率和最相近非本人接受率等权。此处没有陌生人数据。
grid = (0:0.0001:1);
loss = mean(positive(:)<grid,1)+mean(negative(:)>=grid,1);
best = find(loss==min(loss));
threshold = grid(best(ceil(end/2)));
rule = voice_rule(threshold,others);
counts = zeros(N,N+1);
baseline = zeros(N,N+1);
gaps = zeros(N,5);
pending = false(N,5);
predicted = strings(N,5);
similarity = zeros(N,5);
for i=1:N
    for n=6:10
        feat = featureFromFile(clips(i,n));
        [idx,score,scores,decision] = speaker_match(feat,{users.features},rule);
        [~,old] = max(scores);
        if score<threshold, old=N+1; end
        baseline(i,old) = baseline(i,old)+1;
        gaps(i,n-5) = decision.gap;
        pending(i,n-5) = decision.pending;
        if idx==0, idx=N+1; end
        labels = [names;"未知"];
        counts(i,idx) = counts(i,idx)+1;
        predicted(i,n-5) = labels(idx);
        similarity(i,n-5) = score;
    end
end
report = struct('members',N,'threshold',threshold,'rule',rule,'pending',nnz(pending), ...
    'baseline',baseline,'correct',trace(counts(:,1:N)), ...
    'total',5*N,'unknown',sum(counts(:,end)),'matrix',counts);
% 将从未入库的受试者单独统计，不能把已注册成员之间的比较当作陌生人测试。
strangers = dir(fullfile(source,'unknown','*'));
strangerResults = table();
for k=1:numel(strangers)
    f = strangers(k);
    if f.isdir || isempty(regexpi(f.name,'\.(wav|m4a|mp3|flac)$','once')), continue; end
    feat = featureFromFile(fullfile(f.folder,f.name));
    [idx,score] = speaker_match(feat,{users.features},rule);
    strangerResults = [strangerResults;table(string(f.name),score,idx>0,score>=threshold, ...
        'VariableNames',{'file','similarity','accepted','oldAccepted'})]; %#ok<AGROW>
end
report.strangers = height(strangerResults);
report.falseAcceptanceRate = NaN;
if ~isempty(strangerResults)
    report.falseAcceptanceRate = mean(strangerResults.accepted);
end
folder = fullfile(root,'private',char(datetime('now','Format','yyyyMMdd_HHmmss_SSS')));
mkdir(folder);
if ~isempty(strangerResults)
    writetable(strangerResults,fullfile(folder,'strangers.csv'));
end
save(fullfile(folder,'metrics.mat'),'report');
writetable(table(names,positive,negative),fullfile(folder,'calibration.csv'));
writetable(table(names,predicted,similarity,gaps,pending),fullfile(folder,'test.csv'));
method = ["固定阈值";"双阈值与领先差值"];
correct = [trace(baseline(:,1:N));report.correct];
rejected = [sum(baseline(:,end));report.unknown];
wrong = report.total-correct-rejected;
accuracy = correct/report.total;
rejectRate = rejected/report.total;
falseAcceptRate = [NaN;report.falseAcceptanceRate];
if ~isempty(strangerResults)
    falseAcceptRate(1) = mean(strangerResults.oldAccepted);
end
writetable(table(method,correct,rejected,wrong,accuracy,rejectRate,falseAcceptRate), ...
    fullfile(folder,'comparison.csv'));
writecell([{'真实 / 识别'},cellstr(labels)';cellstr(names),num2cell(counts)],fullfile(folder,'confusion.csv'));
file = fullfile(root,'UW04','speaker_templates.mat');
if isfile(file)
    copyfile(file,fullfile(folder,'previous.mat'));
end
tmp = fullfile(folder,'new.mat');
save(tmp,'users','threshold','rule');
movefile(tmp,file,'f');
disp(report);
end

function feat = featureFromFile(file)
% 注册与盲测统一经过 02 和 05 的实际 ADPCM 编解码，模拟无误码恢复音频。
x = studio_read(file,8000);
for first=1:800:numel(x)
    ix = first:min(first+799,numel(x));
    x(ix) = uw05_adpcm(uw_adpcm('encode',x(ix)));
end
feat = speaker_features(x,8000);
assert(~isempty(feat),'语音过短或无效：%s',file);
end
