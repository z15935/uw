function win = show_history(reports)
% 每次批量建库单独统计，拒识也计入测试分母。
[~,order] = sort([reports.datenum],'descend');
reports = reports(order);
labels = strings(1,numel(reports));
for k=1:numel(reports)
    [~,stamp] = fileparts(reports(k).folder);
    labels(k) = "批次  "+string(stamp);
end
win = uifigure('Name','历史测试报告','Position',[125 130 860 450]);
grid = uigridlayout(win,[5 1],'RowHeight',{32,38,30,26,'1x'},'Padding',[18 14 18 14]);
picker = uidropdown(grid,'Items',cellstr(labels),'ItemsData',1:numel(reports),'ValueChangedFcn',@render);
headline = uilabel(grid,'FontSize',17,'FontWeight','bold','FontColor',[.02 .32 .36]);
comparison = uilabel(grid);
uilabel(grid,'Text','混淆矩阵按行显示真实成员，按列显示识别结果。每次单独运行通信不会增加批量测试次数。');
matrix = uitable(grid,'RowName',{});
render();
    function render(varargin)
        r = reports(picker.Value);
        data = readcell(fullfile(r.folder,r.name),'Encoding','UTF-8');
        counts = cell2mat(data(2:end,2:end));
        n = size(counts,1);
        correct = diag(counts(:,1:n));
        total = sum(counts,2);
        metrics = fullfile(r.folder,'metrics.mat');
        comparison.Text = '历史固定阈值批次';
        if isfile(metrics)
            s = load(metrics,'report');
            if isfield(s.report,'baseline')
                old = s.report.baseline;
                comparison.Text = sprintf('同批次固定阈值 %.1f%%   →   双阈值 %.1f%%     待确认 %d 段（计入拒识）    陌生人样本 %d 段', ...
                    100*trace(old(:,1:n))/sum(total),100*sum(correct)/sum(total),s.report.pending,s.report.strangers);
            end
        end
        rates = string(compose('%.1f%%',100*correct./max(total,1)));
        rates(total==0) = "无样本";
        headline.Text = sprintf('整体准确率  %.1f%%     正确 %d / %d     拒识 %d     误认 %d', ...
            100*sum(correct)/max(1,sum(total)),sum(correct),sum(total),sum(counts(:,end)), ...
            sum(total)-sum(correct)-sum(counts(:,end)));
        matrix.ColumnName = [{'真实成员'},data(1,2:end),{'测试数','正确数','正确率'}];
        matrix.ColumnWidth = repmat({'1x'},1,n+5);
        matrix.Data = [data(2:end,1),num2cell(counts),num2cell(total),num2cell(correct),cellstr(rates)];
    end
end
