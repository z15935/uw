function app = speaker_demo
% Local prototype for voice enrollment, renaming, deletion, and identification.
% Enroll several consented clips per person. Test on different clips.

databasePath = fullfile(fileparts(mfilename('fullpath')), 'speaker_templates.mat');
users = struct('name', {}, 'features', {});
if isfile(databasePath)
    saved = load(databasePath, 'users');
    users = saved.users;
end
clip = [];
clipRate = [];

app = uifigure('Name', '04 声纹管理与 06 身份回传', 'Position', [100,100,650,590]);
layout = uigridlayout(app, [11,3]);
layout.ColumnWidth = {'1x','1x','1x'};
layout.RowHeight = {28,56,28,28,28,'1x',28,72,22,28,32};

place(uibutton(layout, 'Text', '导入语音 WAV', 'ButtonPushedFcn', @loadClip),1,1);
place(uibutton(layout, 'Text', '麦克风录 4 秒', 'ButtonPushedFcn', @recordClip),1,2);
place(uibutton(layout, 'Text', '识别当前语音', 'ButtonPushedFcn', @identify),1,3);
clipLabel = place(uilabel(layout, 'Text', '当前没有语音', 'WordWrap', 'on'),2,[1,3]);
place(uilabel(layout, 'Text', '姓名或新姓名'),3,1);
nameField = place(uieditfield(layout, 'text'),3,[2,3]);
place(uibutton(layout, 'Text', '注册 / 追加样本', 'ButtonPushedFcn', @enroll),4,1);
place(uibutton(layout, 'Text', '改名选中账号', 'ButtonPushedFcn', @renameUser),4,2);
place(uibutton(layout, 'Text', '删除选中账号', 'ButtonPushedFcn', @deleteUser),4,3);
place(uilabel(layout, 'Text', '已注册成员'),5,[1,3]);
userList = place(uilistbox(layout, 'Items', {}),6,[1,3]);
place(uilabel(layout, 'Text', '高阈值（低阈值同步调整）'),7,[1,2]);
threshold = place(uieditfield(layout, 'numeric', 'Value', voice_threshold, 'Limits', [0,1]),7,3);
status = place(uilabel(layout, 'Text', '请经本人同意后录入语音。', 'WordWrap', 'on'),8,[1,3]);
place(uilabel(layout,'Text','05 会话编号 sid'),9,1);
place(uilabel(layout,'Text','05 句子编号 uid'),9,2);
place(uilabel(layout,'Text','句首时间 start_ms（毫秒）'),9,3);
sessionField = place(uieditfield(layout,'text'),10,1);
sentenceField = place(uieditfield(layout,'text'),10,2);
startField = place(uieditfield(layout,'numeric','Limits',[0 Inf]),10,3);
place(uibutton(layout,'Text','识别当前语音并向本机 06 发送身份','ButtonPushedFcn',@sendIdentity),11,[1,3]);
refreshUsers();

    function sendIdentity(~,~)
        if isempty(clip)
            status.Text = '请先导入 05 的单句恢复语音。';
            return
        end
        try
            event = uw04_identity(clip,clipRate,sessionField.Value, ...
                sentenceField.Value,startField.Value,threshold.Value);
            uw04_send06(event);
            status.Text = sprintf('已回传 %s / %s，身份为 %s。',event.sid,event.uid,event.speaker);
        catch problem
            status.Text = ['回传失败，请检查编号及本机 06 接收台。',problem.message];
        end
    end

    function control = place(control, row, column)
        control.Layout.Row = row;
        control.Layout.Column = column;
    end

    function setClip(samples, rate, description)
        clip = samples;
        clipRate = rate;
        clipLabel.Text = sprintf('%s  |  %.2f 秒  |  %d Hz', ...
            description, size(samples,1)/rate, rate);
        status.Text = '语音已就绪。可以注册、追加样本或识别。';
    end

    function loadClip(~, ~)
        [file, folder] = uigetfile('*.wav', '选择人声录音');
        if isequal(file,0)
            return
        end
        try
            [samples, rate] = audioread(fullfile(folder,file));
            setClip(samples, rate, file);
        catch problem
            status.Text = problem.message;
        end
    end

    function recordClip(button, ~)
        button.Enable = 'off';
        restoreButton = onCleanup(@() enableRecordButton(button));
        status.Text = '正在录音，请说话。';
        drawnow;
        try
            recorder = audiorecorder(44100,16,1);
            recordblocking(recorder,4);
            setClip(getaudiodata(recorder), recorder.SampleRate, '麦克风录音');
        catch problem
            status.Text = ['录音失败，可改用 WAV 导入。', problem.message];
        end
    end

    function enableRecordButton(button)
        if isvalid(button)
            button.Enable = 'on';
        end
    end

    function feature = readFeature()
        feature = [];
        if isempty(clip)
            status.Text = '请先录音或导入 WAV。';
            return
        end
        try
            feature = speaker_features(clip,clipRate);
            if isempty(feature)
                status.Text = '待确认：有效语音过短或录音过轻。';
            end
        catch problem
            status.Text = problem.message;
        end
    end

    function enroll(~, ~)
        name = strtrim(nameField.Value);
        if isempty(name)
            status.Text = '请输入要注册或追加样本的姓名。';
            return
        end
        feature = readFeature();
        if isempty(feature)
            return
        end
        updated = users;
        index = find(strcmp({users.name},name),1);
        if isempty(index)
            index = numel(users)+1;
            updated(index) = struct('name',name,'features',feature);
        else
            updated(index).features(:,end+1) = feature;
        end
        if saveUsers(updated)
            status.Text = sprintf('已保存 %s 的模板，共 %d 段。', ...
                name, size(updated(index).features,2));
        end
    end

    function renameUser(~, ~)
        index = selectedUser();
        if isempty(index)
            return
        end
        name = strtrim(nameField.Value);
        if isempty(name) || any(strcmp({users.name},name) & (1:numel(users))~=index)
            status.Text = '请输入一个未被其他账号使用的姓名。';
            return
        end
        updated = users;
        updated(index).name = name;
        if saveUsers(updated)
            status.Text = ['已改名为 ',name,'。'];
        end
    end

    function deleteUser(~, ~)
        index = selectedUser();
        if isempty(index)
            return
        end
        name = users(index).name;
        answer = uiconfirm(app, ['删除 ',name,' 的全部声纹模板？'], ...
            '确认删除', 'Options', {'删除','取消'}, ...
            'DefaultOption',2,'CancelOption',2);
        if strcmp(answer,'删除')
            updated = users;
            updated(index) = [];
            if saveUsers(updated)
                status.Text = ['已删除 ',name,' 的声纹模板。'];
            end
        end
    end

    function identify(~, ~)
        feature = readFeature();
        if isempty(feature)
            return
        end
        [index, score, ~, decision] = speaker_match(feature, {users.features}, threshold.Value);
        if isnan(score)
            status.Text = '还没有已注册用户。';
        elseif index == 0
            status.Text = sprintf('%s，最高相似度 %.6f。',decision.reason,score);
        else
            status.Text = sprintf('说话人 %s，相似度 %.6f，置信程度 %s。',users(index).name,score,decision.confidence);
        end
    end

    function index = selectedUser()
        index = find(strcmp({users.name},userList.Value),1);
        if isempty(index)
            status.Text = '请先在列表中选中一个账号。';
        end
    end

    function refreshUsers()
        previous = userList.Value;
        userList.Items = {users.name};
        if ~isempty(previous) && any(strcmp(userList.Items,previous))
            userList.Value = previous;
        elseif ~isempty(users)
            userList.Value = users(1).name;
        end
    end

    function ok = saveUsers(updated)
        ok = false;
        previous = users;
        users = updated;
        try
            saveBank(databasePath,users,threshold.Value);
            refreshUsers();
            ok = true;
        catch problem
            users = previous;
            status.Text = ['模板保存失败。',problem.message];
        end
    end
end

function saveBank(file,users,threshold)
rule = voice_rule(threshold);
save(file,'users','threshold','rule');
end
