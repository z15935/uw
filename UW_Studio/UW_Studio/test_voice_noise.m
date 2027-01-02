function results = test_voice_noise(source)
% 麦克风端多人干扰压力测试。固定模板、阈值和随机种子，不改动声纹库。
root = studio_setup;
if nargin==0, source = fullfile(fileparts(root),'six_sounds','m4a'); if ~isfolder(source), source=fullfile(fileparts(fileparts(root)),'six_sounds','m4a'); end end
bank = load(fullfile(root,'UW04','speaker_templates.mat'),'users','threshold');
rule = voice_rule(bank.threshold);
templates = {bank.users.features};
stream = RandStream('mt19937ar','Seed',104);
talkers = cell(3,1);
for k=1:3
    talkers{k} = studio_read(fullfile(root,'UW05','tests',sprintf('tts%d.wav',k)),8000);
end
levels = [Inf 20 10 0];
counts = zeros(numel(levels),4);
files = dir(source);
for i=1:numel(bank.users)
    for num=6:10
        pattern = ['^' regexptranslate('escape',bank.users(i).name) '[ _-]*0?' num2str(num) '\.(wav|m4a|mp3|flac)$'];
        chosen = files(~cellfun(@isempty,regexpi({files.name},pattern,'once')));
        assert(isscalar(chosen),'每位成员的 06 至 10 号样本应各有一份。');
        x = studio_read(fullfile(chosen.folder,chosen.name),8000);
        noise = zeros(size(x));
        for k=1:3
            t = talkers{k};
            offset = randi(stream,numel(t));
            noise = noise + t(1+mod((0:numel(x)-1)'+offset,numel(t)));
        end
        noise = noise*(norm(x)/max(norm(noise),eps));
        for n=1:numel(levels)
            y = x + noise*10^(-levels(n)/20);
            y = y/max(1,max(abs(y)));
            for first=1:800:numel(y)
                ix = first:min(first+799,numel(y));
                y(ix) = uw05_adpcm(uw_adpcm('encode',y(ix)));
            end
            feat = speaker_features(y,8000);
            [id,~,~,d] = speaker_match(feat,templates,rule);
            counts(n,:) = counts(n,:)+[id==i,id~=0 && id~=i,d.pending,id==0 && ~d.pending];
        end
    end
end
results = array2table([levels',counts,counts(:,1)./sum(counts,2)], ...
    'VariableNames',{'SNR_dB','correct','wrong','pending','unknown','accuracy'});
disp(results);
folder = fullfile(root,'results');
if ~isfolder(folder), mkdir(folder); end
writetable(results,fullfile(folder,'voice_noise.csv'));
end
