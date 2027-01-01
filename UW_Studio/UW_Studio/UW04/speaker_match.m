function [index, score, scores, decision] = speaker_match(feature, templates, threshold)
% Match against enrolled users. Each templates cell holds one user's samples.
% index 为 0 时保留拒识或待确认原因，避免强行指定组员。
if isstruct(threshold)
    rule = threshold;
else
    rule = voice_rule(threshold);
end
decision = struct('rule',rule,'gap',NaN,'confidence',"无法评分",'reason',"无有效模板",'pending',false);
index = 0;
score = NaN;
scores = zeros(0,1);
if isempty(feature) || isempty(templates)
    return
end

scores = zeros(numel(templates),1);
for user = 1:numel(templates)
    centroid = mean(templates{user},2);
    scores(user) = dot(feature, centroid) / max(norm(centroid),eps);
end
scores = min(1,max(-1,scores));
[score,best] = max(scores);
if numel(scores)>1
    sorted = sort(scores,'descend');
    decision.gap = sorted(1)-sorted(2);
end
if score>=rule.high && (numel(scores)==1 || decision.gap>=rule.highGap)
    index = best;
    decision.confidence = "高";
    decision.reason = "达到高阈值且领先充分";
    if numel(scores)==1
        decision.confidence = "中";
        decision.reason = "单人库仅按高阈值判决";
    end
elseif score>=rule.low && decision.gap>=rule.gap
    index = best;
    decision.confidence = "中";
    decision.reason = "达到最低分且明显领先第二名";
elseif score>=rule.low && numel(scores)>1
    decision.confidence = "低";
    decision.pending = true;
    decision.reason = "领先不足，待确认";
else
    decision.confidence = "低";
    decision.reason = "分数不足，拒识";
end
end
