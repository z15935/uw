function report=compare_speakers(studio,source)
% Compare the same held-out recordings with the same fixed enrollment.
addpath(studio,fullfile(studio,'UW04'),fullfile(studio,'UW02'));
bank=load(fullfile(studio,'UW04','speaker_templates.mat'));
files=dir(source); scores=zeros(2,4);
for who=1:numel(bank.users)
    for n=6:10
        pat=['^' regexptranslate('escape',bank.users(who).name) '[ _-]*0?' num2str(n) '\.(wav|m4a|mp3|flac)$'];
        file=files(~cellfun(@isempty,regexpi({files.name},pat,'once')));
        assert(isscalar(file));
        x=studio_read(fullfile(file.folder,file.name),8000);
        for c=1:2
            b=host_codec("encode",x,[],c);
            y=host_codec("decode",b,numel(x),c);
            feat=speaker_features(y,8000);
            [idx,~,~,d]=speaker_match(feat,{bank.users.features},bank.rule);
            scores(c,:)=scores(c,:)+[idx==who,idx~=0 && idx~=who,d.pending,idx==0 && ~d.pending];
        end
    end
end
report=array2table(scores,'VariableNames',{'correct','wrong','pending','unknown'},'RowNames',{'700C','ADPCM'});
disp(report)
end
