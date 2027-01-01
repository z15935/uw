function rule = voice_rule(high,otherScores)
% 所有信道共用同一组参数。建库时仅用校准集排除高分错配。
rule = struct('high',high,'low',max(0,high-0.0127),'gap',0.010,'highGap',0.005);
if nargin<2
    file = fullfile(fileparts(mfilename('fullpath')),'speaker_templates.mat');
    if isfile(file) && ismember('rule',who('-file',file))
        s = load(file,'rule');
        rule = s.rule;
        rule.low = max(0,high-(rule.high-rule.low));
        rule.high = high;
    end
    return
end
% 剔除本人模板后，若有错误候选领先较多，提高补充接受的最低分。
if size(otherScores,2)>=2
    ordered = sort(otherScores,2,'descend');
    risky = ordered(:,1)-ordered(:,2)>=rule.gap;
    if any(risky)
        rule.low = min(high,max(rule.low,max(ordered(risky,1))+0.0001));
    end
end
end
