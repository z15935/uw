function win = show_identity(details,sid)
% 只显示当时保存的逐句分数，避免用新模板重算旧身份。
win = uifigure('Name','本次识别详情','Position',[170 150 710 500]);
grid = uigridlayout(win,[7 1],'RowHeight',{26,32,48,36,30,'1x',48},'Padding',[18 14 18 14]);
uilabel(grid,'Text',sprintf('本次通信  %s    ·    共 %d 个语音片段',sid,numel(details)));
items = strings(1,numel(details));
for k=1:numel(details)
    d = details{k};
    items(k) = sprintf('第 %d 句     %.2f – %.2f 秒',k,d.startMs/1000,d.endMs/1000);
end
picker = uidropdown(grid,'Items',cellstr(items),'ItemsData',1:numel(details),'ValueChangedFcn',@render);
caption = uitextarea(grid,'Editable','off');
headline = uilabel(grid,'FontSize',17,'FontWeight','bold','FontColor',[.02 .32 .36]);
evidence = uilabel(grid);
scores = uitable(grid,'ColumnName',{'成员','余弦相似度','相似度减高阈值','判定'}, ...
    'ColumnWidth',{'1x','1x','1x','1x'},'RowName',{});
note = uilabel(grid,'WordWrap','on');
render();
    function render(varargin)
        d = details{picker.Value};
        caption.Value = d.text;
        [vals,order] = sort(d.scores,'descend');
        data = cell(numel(vals),4);
        rule = d.rule;
        note.Text = sprintf('达到高阈值需领先至少 %.4f；达到低阈值需领先至少 %.4f。领先不足时待确认，低于最低分时拒识。置信程度为判决分档。',rule.highGap,rule.gap);
        evidence.Text = d.reason;
        if ~isempty(vals)
            second = "仅一位成员";
            if numel(vals)>1
                gap = vals(1)-vals(2);
                second = sprintf('领先第二名 %.6f',gap);
            end
            evidence.Text = sprintf('最高分 %.6f    ·    %s    ·    %s',vals(1),second,d.reason);
            for j=1:numel(vals)
                verdict = '未选中';
                if j==1
                    verdict = '识别结果';
                    if d.speaker=="未知", verdict = '拒识'; end
                    if d.speaker=="待确认", verdict = '待确认'; end
                end
                data(j,:) = {char(d.names(order(j))),sprintf('%.6f',vals(j)), ...
                    sprintf('%+.6f',vals(j)-d.threshold),verdict};
            end
        end
        headline.Text = sprintf('识别身份  %s     置信程度  %s     高阈值 %.6f     低阈值 %.6f',d.speaker,d.confidence,rule.high,rule.low);
        scores.Data = data;
    end
end
