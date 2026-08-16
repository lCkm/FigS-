function varargout = FigS(varargin)
% FIGS  模板驱动样式/颜色/用户模板/常用函数版
% MATLAB 图表美化工具 GUI 主入口
% 功能：提供图形化界面，对 MATLAB 图窗进行样式预设、坐标轴调整、字体设置和图片导出。
% 输入：可选命令行参数
%   FigS                     启动 GUI 界面
%   FigS('apply')            对所有打开的图窗快速应用默认美化
%   FigS('preset', name)     对所有普通图窗应用预设风格
%   FigS('export')           导出普通图窗
%   FigS('inset')            局部放大功能
% 输出：无（GUI 操作通过回调函数实现）
% 依赖：fb_apply, fb_export, fb_inset, fb_presets, fb_color, fb_font 等后端函数

% ---- 初始化项目路径和 templates 路径 ----
% 加密为 FigS.p 后，不能依赖当前工作目录 pwd；这里会主动搜索 templates 文件夹。
P = initFigSProjectPath(true);
tplPath = P.templateDir;

% ---- 命令行快捷调用：无 GUI 模式 ----
if nargin > 0 && (ischar(varargin{1}) || (isstring(varargin{1}) && isscalar(varargin{1})))
    switch lower(char(varargin{1}))
        case 'apply',       fb_apply(); return;
        case 'preset'
            if nargin > 1
                fb_apply('preset', varargin{2});
            else
                fb_apply('preset', 'default');
            end
            return;
        case 'export',      fb_export(); return;
        case 'inset',       fb_inset(); return;
    end
end
prevFig = get(0, 'CurrentFigure');
build_gui();
% 避免启动 GUI 后把用户后续 plot 误画到 GUI 窗口中
if ~isempty(prevFig) && ishandle(prevFig)
    try set(0, 'CurrentFigure', prevFig); catch, end
end

%% ==================== GUI 主构建函数 ======================================
    function build_gui()
        % 构建整个 GUI 窗口和三个选项卡
        % 定义全局配色方案 C，所有子控件通过 C 获取颜色，确保风格统一
        % Clean modern flat color scheme
        C = struct(...
            'fig_bg',      [0.953 0.957 0.965], ...  % #F3F4F6
            'panel_bg',    [0.976 0.980 0.984], ...  % #F9FAFB
            'subpanel_bg', [0.949 0.953 0.961], ...  % #F2F3F5
            'btn_blue',    [0.145 0.388 0.922], ...  % #2563EB 低饱和蓝
            'btn_green',   [0.086 0.639 0.290], ...  % #16A34A
            'btn_orange',  [0.961 0.620 0.043], ...  % #F59E0B
            'btn_gray',    [0.420 0.459 0.510], ...  % #6B7280
            'btn_fg',      [1.00 1.00 1.00], ...     % #FFFFFF
            'input_bg',    [1.00 1.00 1.00], ...     % #FFFFFF
            'input_fg',    [0.067 0.094 0.153], ...  % #111827
            'label_fg',    [0.294 0.341 0.388], ...  % #4B5563
            'title_fg',    [0.067 0.094 0.153], ...  % #111827
            'border',      [0.820 0.835 0.843]);      % #D1D5DB

        hFig = figure('Name', 'Plot Style Studio', 'NumberTitle', 'off', ...
            'Position', [50, 50, 440, 590], 'Resize', 'on', ...
            'MenuBar', 'none', 'ToolBar', 'none', ...
            'IntegerHandle', 'off',...
            'Color', C.fig_bg, 'Tag', 'FBV2_MainFig', ...
            'HandleVisibility', 'callback', ...
            'CloseRequestFcn', @(s,e) delete(s), ...
            'Visible', 'on');
        drawnow;

        % 记录启动 GUI 前的用户图窗，后续每次按钮操作后优先把该 Fig 置顶
        try
            if ~isempty(prevFig) && isgraphics(prevFig, 'figure') && ...
                    ~strcmpi(get(prevFig, 'Tag'), 'FBV2_MainFig')
                setappdata(hFig, 'LastTargetFig', prevFig);
            end
        catch
        end

        tabGroup = uitabgroup('Parent', hFig, ...
            'Position', [0.010, 0.035, 0.980, 0.950]);

        buildStyleTab(tabGroup, C);
        buildAdjustTab(tabGroup, C);
        buildExportTab(tabGroup, C);

        uicontrol('Parent', hFig, 'Style', 'text', ...
            'String', 'Yao Jia Ban - Plot Style Studio  |  v1', ...
            'Position', [10, 3, 300, 18], 'FontSize', 8, ...
            'ForegroundColor', [0.580 0.600 0.620], ...
            'BackgroundColor', C.fig_bg, 'HorizontalAlignment', 'left');
    end

%% ==================== 全局工具函数 ========================================
    % on(fh): 回调包装器 —— 丢弃 MATLAB 自动传入的 src/event 参数，用 try/catch 保护执行
    function cb = on(fh)
        cb = @(src, evt) safeCall(fh);  % src/evt 由 MATLAB 回调机制传入，这里丢弃
    end
    % safeCall(fh): 安全执行回调函数，执行前自动保存状态以支持撤销
    function safeCall(fh)
        % 每次 GUI 操作前重新确认项目路径，防止加密后 templates 路径丢失
        initFigSProjectPath(false);

        % 每次 GUI 操作前先记录当前目标 Fig；操作完成后再把该 Fig 提到桌面最前面
        targetBefore = getPreferredTargetFigure();
        pushUndo();
        try
            fh();
        catch ME
            warndlg(sprintf('Error:\n%s', ME.message), 'FigBest');
            fprintf(2, '[FigBest] %s\n', ME.getReport());
        end
        refreshFigureInfo();
        targetAfter = getPreferredTargetFigure(targetBefore);
        bringTargetFigureToFront(targetAfter);
    end
    % onSelect(fh): 选择类回调包装器 —— 仅更新 GUI 自身状态（选中项/预览/当前格式）。
    % 与 on() 不同，选择操作不把图窗置顶、不写撤销历史；
    % 只有真正执行命令（应用/运行/导出）时才把目标图窗置顶。
    function cb = onSelect(fh)
        cb = @(src, evt) safeCallSelect(fh);
    end
    % safeCallSelect(fh): 安全执行“纯选择”回调，跳过置顶与撤销逻辑。
    function safeCallSelect(fh)
        initFigSProjectPath(false);
        try
            fh();
        catch ME
            warndlg(sprintf('Error:\n%s', ME.message), 'FigBest');
            fprintf(2, '[FigBest] %s\n', ME.getReport());
        end
    end
    % refreshFigureInfo(): 更新调整界面底部的图窗信息栏
    function refreshFigureInfo()
        hInfo = findobj(0, 'Tag', 'InfoBar');
        if isempty(hInfo), return; end
        figs = fb_util('targetfigs');
        if isempty(figs)
            set(hInfo, 'String', '无已打开图窗');
            return;
        end
        f = figs(1);
        rememberTargetFigure(f);
        ax = fb_util('targetaxes', f);
        if isempty(ax)
            set(hInfo, 'String', '图窗无坐标轴');
            return;
        end
        ax = ax(1);
        fn = get(ax, 'FontName');
        fs = num2str(get(ax, 'FontSize'));
        lw = num2str(get(ax, 'LineWidth'));
        gd = get(ax, 'XGrid');
        bx = get(ax, 'Box');
        info = sprintf('当前图窗 | 字体: %s %s | 线宽: %s | 网格: %s | 边框: %s | 图窗数: %d', ...
            fn, fs, lw, gd, bx, length(figs));
        set(hInfo, 'String', info);
    end

    % rememberTargetFigure(f): 记录最近需要置顶的普通 Fig 图窗
    function rememberTargetFigure(f)
        if ~isTargetFigure(f), return; end
        hMain = findobj(0, 'Type', 'figure', 'Tag', 'FBV2_MainFig');
        if isempty(hMain), return; end
        try
            setappdata(hMain(1), 'LastTargetFig', f);
        catch
        end
    end

    % getPreferredTargetFigure(): 获取本次操作后应置顶的 Fig
    % 优先级：当前普通 Fig > 回调前记录的 Fig > GUI 记录的 LastTargetFig > 第一个普通 Fig
    function f = getPreferredTargetFigure(fFallback)
        if nargin < 1, fFallback = []; end
        f = [];
        figs = fb_util('targetfigs');
        if isempty(figs), return; end

        cf = [];
        try cf = get(0, 'CurrentFigure'); catch, end
        if isTargetFigure(cf) && isFigureInList(cf, figs)
            f = cf;
            rememberTargetFigure(f);
            return;
        end

        if isTargetFigure(fFallback) && isFigureInList(fFallback, figs)
            f = fFallback;
            rememberTargetFigure(f);
            return;
        end

        hMain = findobj(0, 'Type', 'figure', 'Tag', 'FBV2_MainFig');
        if ~isempty(hMain)
            try
                lastFig = getappdata(hMain(1), 'LastTargetFig');
                if isTargetFigure(lastFig) && isFigureInList(lastFig, figs)
                    f = lastFig;
                    return;
                end
            catch
            end
        end

        f = figs(1);
        rememberTargetFigure(f);
    end

    % bringTargetFigureToFront(f): 将所有普通 Fig 提到 GUI 前面；目标 Fig 最后置顶
    function bringTargetFigureToFront(f)
        figs = [];
        try
            figs = fb_util('targetfigs');
        catch
            try
                figs = findall(0, 'Type', 'figure');
                keep = false(size(figs));
                for kk = 1:numel(figs)
                    keep(kk) = isTargetFigure(figs(kk));
                end
                figs = figs(keep);
            catch
                figs = [];
            end
        end
        if isempty(figs), return; end

        if ~isTargetFigure(f) || ~isFigureInList(f, figs)
            f = figs(1);
        end
        rememberTargetFigure(f);

        % 先依次唤醒其他普通图窗，让多图窗口整体跑到 GUI 前面；
        % 最后再唤醒目标图窗，保证它仍然是当前操作对象。
        for kk = 1:numel(figs)
            if isFigureInList(figs(kk), f), continue; end
            raiseOneFigure(figs(kk), false);
        end
        raiseOneFigure(f, true);
        drawnow limitrate nocallbacks;
    end

    % raiseOneFigure(f, makeCurrent): 安全唤醒单个普通 Fig
    function raiseOneFigure(f, makeCurrent)
        if nargin < 2, makeCurrent = true; end
        if ~isTargetFigure(f), return; end

        oldHandleVisibility = 'on';
        try oldHandleVisibility = get(f, 'HandleVisibility'); catch, end

        try set(f, 'HandleVisibility', 'on'); catch, end

        try
            figure(f);
        catch
            try set(0, 'CurrentFigure', f); catch, end
        end

        try set(f, 'HandleVisibility', oldHandleVisibility); catch, end
    end

    function tf = isTargetFigure(f)
        tf = false;
        try
            tf = ~isempty(f) && isgraphics(f, 'figure') && ~fb_util('isguifig', f);
        catch
            tf = false;
        end
    end

    function tf = isFigureInList(f, figs)
        tf = false;
        if isempty(f) || isempty(figs), return; end
        try
            tf = any(figs == f);
        catch
            for ii = 1:numel(figs)
                if isequal(figs(ii), f)
                    tf = true;
                    return;
                end
            end
        end
    end
    % ---- 撤销机制 ----
    function pushUndo()
        fh = findall(0, 'Type', 'figure', 'Tag', 'FBV2_MainFig');
        if isempty(fh), return; end

        % 没有普通绘图窗口时不保存撤销，避免点 GUI 按钮也产生无效历史。
        try
            figs0 = fb_util('targetfigs');
            if isempty(figs0), return; end
        catch
        end

        state = captureState();
        if isempty(state), return; end

        history = getappdata(fh(1), 'undoHistory');
        if isempty(history), history = {}; end
        history{end+1} = state;

        % 撤销状态只保留少量样式信息，历史层数不宜过多，否则多子图/大数据图会明显卡顿。
        maxUndo = 6;
        if numel(history) > maxUndo
            history = history(end-maxUndo+1:end);
        end
        setappdata(fh(1), 'undoHistory', history);
    end

    function state = captureState()
        % 轻量撤销：只保存样式属性，不保存 XData/YData 等大数组。
        state = {};
        try
            figs = fb_util('targetfigs');
        catch
            figs = findall(0, 'Type', 'figure');
        end

        for fi = 1:numel(figs)
            f = figs(fi);
            if ~isTargetFigure(f), continue; end

            fs = struct();
            fs.handle = f;
            try fs.Position = get(f, 'Position'); catch, end
            try fs.Color = get(f, 'Color'); catch, end
            fs.axes = {};

            try
                axs = fb_util('targetaxes', f);
            catch
                axs = findall(f, 'Type', 'axes');
            end

            for ai = 1:numel(axs)
                ax = axs(ai);
                if isempty(ax) || ~isgraphics(ax, 'axes'), continue; end

                a = struct();
                a.handle = ax;
                try a.Position   = get(ax, 'Position'); catch, end
                try a.View       = get(ax, 'View'); catch, end
                try a.Box        = get(ax, 'Box'); catch, end
                try a.XGrid      = get(ax, 'XGrid'); catch, end
                try a.YGrid      = get(ax, 'YGrid'); catch, end
                try a.ZGrid      = get(ax, 'ZGrid'); catch, end
                try a.LineWidth  = get(ax, 'LineWidth'); catch, end
                try a.TickDir    = get(ax, 'TickDir'); catch, end
                try a.Color      = get(ax, 'Color'); catch, end
                try a.XColor     = get(ax, 'XColor'); catch, end
                try a.YColor     = get(ax, 'YColor'); catch, end
                try a.ZColor     = get(ax, 'ZColor'); catch, end
                try a.FontName   = get(ax, 'FontName'); catch, end
                try a.FontSize   = get(ax, 'FontSize'); catch, end
                try a.FontWeight = get(ax, 'FontWeight'); catch, end
                try a.GridLineStyle      = get(ax, 'GridLineStyle'); catch, end
                try a.XMinorGrid         = get(ax, 'XMinorGrid'); catch, end
                try a.YMinorGrid         = get(ax, 'YMinorGrid'); catch, end
                try a.ZMinorGrid         = get(ax, 'ZMinorGrid'); catch, end
                try a.MinorGridLineStyle = get(ax, 'MinorGridLineStyle'); catch, end
                try a.MinorGridAlpha     = get(ax, 'MinorGridAlpha'); catch, end
                try a.TickLength         = get(ax, 'TickLength'); catch, end
                try a.XMinorTick         = get(ax, 'XMinorTick'); catch, end
                try a.YMinorTick         = get(ax, 'YMinorTick'); catch, end
                try a.ZMinorTick         = get(ax, 'ZMinorTick'); catch, end
                try a.XTickLabelRotation = get(ax, 'XTickLabelRotation'); catch, end
                try a.YTickLabelRotation = get(ax, 'YTickLabelRotation'); catch, end
                try a.XLim = get(ax, 'XLim'); catch, end
                try a.YLim = get(ax, 'YLim'); catch, end
                try a.ZLim = get(ax, 'ZLim'); catch, end
                try a.XScale = get(ax, 'XScale'); catch, end
                try a.YScale = get(ax, 'YScale'); catch, end
                try a.ZScale = get(ax, 'ZScale'); catch, end
                try a.XTickLabelMode = get(ax, 'XTickLabelMode'); catch, end
                try a.YTickLabelMode = get(ax, 'YTickLabelMode'); catch, end
                try a.ZTickLabelMode = get(ax, 'ZTickLabelMode'); catch, end
                if isprop(ax, 'TickLabelInterpreter')
                    try a.TickLabelInterpreter = get(ax, 'TickLabelInterpreter'); catch, end
                end
                if isprop(ax, 'LooseInset')
                    try a.LooseInset = get(ax, 'LooseInset'); catch, end
                end

                for tg = {'Title','XLabel','YLabel','ZLabel'}
                    try
                        th = get(ax, tg{1});
                        a.text.(tg{1}).String      = get(th, 'String');
                        a.text.(tg{1}).Interpreter = get(th, 'Interpreter');
                        a.text.(tg{1}).FontName    = get(th, 'FontName');
                        a.text.(tg{1}).FontSize    = get(th, 'FontSize');
                        a.text.(tg{1}).FontWeight  = get(th, 'FontWeight');
                        try a.text.(tg{1}).Rotation = get(th, 'Rotation'); catch, end
                    catch
                    end
                end

                % 数据对象只记录样式，不记录 XData/YData/CData 等大数据。
                a.data = {};
                try children = get(ax, 'Children'); catch, children = gobjects(0); end
                for ci = 1:numel(children)
                    ch = children(ci);
                    if ~isgraphics(ch), continue; end
                    d = struct();
                    d.handle = ch;
                    try d.Type = get(ch, 'Type'); catch, end
                    try d.LineWidth = get(ch, 'LineWidth'); catch, end
                    try d.Color = get(ch, 'Color'); catch, end
                    try d.Marker = get(ch, 'Marker'); catch, end
                    try d.MarkerSize = get(ch, 'MarkerSize'); catch, end
                    try d.MarkerFaceColor = get(ch, 'MarkerFaceColor'); catch, end
                    try d.MarkerEdgeColor = get(ch, 'MarkerEdgeColor'); catch, end
                    try d.MarkerIndices = get(ch, 'MarkerIndices'); catch, end
                    try d.FaceColor = get(ch, 'FaceColor'); catch, end
                    try d.FaceAlpha = get(ch, 'FaceAlpha'); catch, end
                    try d.EdgeColor = get(ch, 'EdgeColor'); catch, end
                    try d.LineStyle = get(ch, 'LineStyle'); catch, end
                    try d.BarWidth = get(ch, 'BarWidth'); catch, end
                    try d.SizeData = get(ch, 'SizeData'); catch, end
                    a.data{end+1} = d;
                end
                fs.axes{end+1} = a;
            end
            state{end+1} = fs;
        end
    end

    % undoLast(): 恢复到上一次操作前的状态
    function undoLast()
        fh = findall(0, 'Type', 'figure', 'Tag', 'FBV2_MainFig');
        if isempty(fh), return; end
        history = getappdata(fh(1), 'undoHistory');
        if isempty(history)
            toast('没有可撤销的操作');
            return;
        end

        target = history{end};
        history(end) = [];
        setappdata(fh(1), 'undoHistory', history);
        restoreState(target);
        toast('已撤销');
    end
    function restoreState(state)
        for fi = 1:length(state)
            fs = state{fi};
            f = fs.handle;
            if ~ishandle(f) || ~isvalid(f), continue; end
            try set(f, 'Position', fs.Position); catch, end
            try set(f, 'Color', fs.Color); catch, end
            for ai = 1:length(fs.axes)
                as = fs.axes{ai};
                ax = as.handle;
                if ~ishandle(ax) || ~isvalid(ax), continue; end
                try set(ax, 'Position',   as.Position);   catch, end
                try set(ax, 'View',       as.View);       catch, end
                try set(ax, 'Box',        as.Box);        catch, end
                try set(ax, 'XGrid',      as.XGrid);      catch, end
                try set(ax, 'YGrid',      as.YGrid);      catch, end
                try set(ax, 'ZGrid',      as.ZGrid);      catch, end
                try set(ax, 'LineWidth',  as.LineWidth);  catch, end
                try set(ax, 'TickDir',    as.TickDir);    catch, end
                try set(ax, 'Color',      as.Color);      catch, end
                try set(ax, 'XColor',     as.XColor);     catch, end
                try set(ax, 'YColor',     as.YColor);     catch, end
                try set(ax, 'ZColor',     as.ZColor);     catch, end
                try set(ax, 'FontName',   as.FontName);   catch, end
                try set(ax, 'FontSize',   as.FontSize);   catch, end
                try set(ax, 'FontWeight', as.FontWeight); catch, end
                % Grid & minor grid
                try set(ax, 'GridLineStyle',      as.GridLineStyle);      catch, end
                try set(ax, 'XMinorGrid',         as.XMinorGrid);         catch, end
                try set(ax, 'YMinorGrid',         as.YMinorGrid);         catch, end
                try set(ax, 'ZMinorGrid',         as.ZMinorGrid);         catch, end
                try set(ax, 'MinorGridLineStyle', as.MinorGridLineStyle); catch, end
                try set(ax, 'MinorGridAlpha',     as.MinorGridAlpha);     catch, end
                % Tick
                try set(ax, 'TickLength',         as.TickLength);         catch, end
                try set(ax, 'XMinorTick',         as.XMinorTick);         catch, end
                try set(ax, 'YMinorTick',         as.YMinorTick);         catch, end
                try set(ax, 'ZMinorTick',         as.ZMinorTick);         catch, end
                % Tick label rotation
                try set(ax, 'XTickLabelRotation', as.XTickLabelRotation); catch, end
                try set(ax, 'YTickLabelRotation', as.YTickLabelRotation); catch, end
                % Axis limits & scale
                try set(ax, 'XLim', as.XLim); catch, end
                try set(ax, 'YLim', as.YLim); catch, end
                try set(ax, 'ZLim', as.ZLim); catch, end
                try set(ax, 'XScale', as.XScale); catch, end
                try set(ax, 'YScale', as.YScale); catch, end
                try set(ax, 'ZScale', as.ZScale); catch, end
                % Tick label mode
                try set(ax, 'XTickLabelMode', as.XTickLabelMode); catch, end
                try set(ax, 'YTickLabelMode', as.YTickLabelMode); catch, end
                try set(ax, 'ZTickLabelMode', as.ZTickLabelMode); catch, end
                % Interpreter
                if isprop(ax, 'TickLabelInterpreter')
                    try set(ax, 'TickLabelInterpreter', as.TickLabelInterpreter); catch, end
                end
                if isprop(ax, 'LooseInset')
                    try set(ax, 'LooseInset', as.LooseInset); catch, end
                end
                % 恢复文本
                for tg = {'Title','XLabel','YLabel','ZLabel'}
                    th = get(ax, tg{1});
                    try set(th, 'String',      as.text.(tg{1}).String);      catch, end
                    try set(th, 'Interpreter', as.text.(tg{1}).Interpreter); catch, end
                    try set(th, 'FontName',    as.text.(tg{1}).FontName);    catch, end
                    try set(th, 'FontSize',    as.text.(tg{1}).FontSize);    catch, end
                    try set(th, 'FontWeight',  as.text.(tg{1}).FontWeight);  catch, end
                    try set(th, 'Rotation',    as.text.(tg{1}).Rotation);    catch, end
                end
                % 恢复数据对象
                if isfield(as, 'data')
                    try children = get(ax, 'Children'); catch, children = gobjects(0); end
                    for di = 1:length(as.data)
                        ds = as.data{di};
                        ch = [];
                        try
                            if isfield(ds, 'handle') && isgraphics(ds.handle)
                                ch = ds.handle;
                            elseif di <= numel(children)
                                ch = children(di);
                            end
                        catch
                        end
                        if isempty(ch) || ~isgraphics(ch), continue; end
                        try set(ch, 'LineWidth',       ds.LineWidth);       catch, end
                        try set(ch, 'Color',           ds.Color);           catch, end
                        try set(ch, 'Marker',          ds.Marker);          catch, end
                        try set(ch, 'MarkerSize',      ds.MarkerSize);      catch, end
                        try set(ch, 'MarkerFaceColor', ds.MarkerFaceColor); catch, end
                        try set(ch, 'MarkerEdgeColor', ds.MarkerEdgeColor); catch, end
                        try set(ch, 'MarkerIndices',   ds.MarkerIndices);   catch, end
                        try set(ch, 'FaceColor',       ds.FaceColor);       catch, end
                        try set(ch, 'FaceAlpha',       ds.FaceAlpha);       catch, end
                        try set(ch, 'EdgeColor',       ds.EdgeColor);       catch, end
                        try set(ch, 'LineStyle',       ds.LineStyle);       catch, end
                        try set(ch, 'BarWidth',        ds.BarWidth);        catch, end
                        try set(ch, 'SizeData',        ds.SizeData);        catch, end
                    end
                end
            end
        end
    end
    % iff(cond, t, f): 三元条件表达式，cond 为真返回 t，否则返回 f
    function out = iff(cond, t, f)
        if cond, out = t; else, out = f; end
    end
    % toast(msg): 在状态栏显示提示消息（查找 Tag='StatusBar' 的文本控件）
    function toast(msg)
        % 不依赖 gcf，避免当前图窗不是 GUI 时状态栏失效
        st = findobj(0, 'Tag', 'StatusBar');
        if ~isempty(st), set(st(1), 'String', msg); end
    end


%% ============ 选项卡 1：样式预设 (Style) ==================================
% 布局：左上 = 预设风格，右上 = 用户模板
%       左下 = 颜色模板，右下 = 常用函数
% 逻辑：四类列表均从 templates 文件夹中的 .m 配置文件读取。
%       修改 preset_styles.m / color_schemes.m / user_styles.m / common_functions.m 后，
%       点击“刷新列表”即可在 GUI 页面更新，不需要改主函数内部列表。
    function buildStyleTab(tg, C)
        tab = uitab('Parent', tg, 'Title', '  样式  ');
        bg = uipanel('Parent', tab, 'Units', 'normalized', ...
            'Position', [0 0 1 1], 'BackgroundColor', C.panel_bg, ...
            'BorderType', 'none');

        % ---- Template data loaded from /templates ----
        presetDefs = struct(); presetNames = {}; presetKeys = {};
        colorDefs  = struct(); colorNames  = {}; colorKeys  = {};
        userDefs   = struct(); userNames   = {}; userKeys   = {};
        funcDefs   = struct(); funcNames   = {}; funcKeys   = {};
        colorEnabled = true;

        loadAllTemplateData(false);

        % ===== Top quick actions =====
        pQuick = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [8, 476, 404, 44], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', 'HighlightColor', C.border, 'ShadowColor', C.border);

        uicontrol('Parent', pQuick, 'Style', 'text', ...
            'String', '快速操作', ...
            'Position', [10, 12, 70, 18], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        uicontrol('Parent', pQuick, 'Style', 'pushbutton', ...
            'String', '应用预设', 'Position', [90, 8, 86, 28], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_green, 'ForegroundColor', C.panel_bg, ...
            'Callback', on(@() applyCurrentPreset()));

        uicontrol('Parent', pQuick, 'Style', 'pushbutton', ...
            'String', '应用模板', 'Position', [184, 8, 86, 28], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_blue, 'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() applyCurrentTemplate()));

        hColorToggle = uicontrol('Parent', pQuick, 'Style', 'pushbutton', ...
            'String', '配色: 启用', 'Position', [278, 8, 96, 28], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_blue, 'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() toggleColorEnabled()));

        % ===== Preset styles =====
        pPreset = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [8, 288, 198, 180], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', 'HighlightColor', C.border, 'ShadowColor', C.border);
        uicontrol('Parent', pPreset, 'Style', 'text', ...
            'String', '预设风格', ...
            'Position', [10, 150, 160, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');
        hPreset = listbox(pPreset, C, nonemptyCell(presetNames, {'无预设风格'}), [10, 10, 178, 138]);

        % ===== User templates =====
        pUser = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [214, 288, 198, 180], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', 'HighlightColor', C.border, 'ShadowColor', C.border);
        uicontrol('Parent', pUser, 'Style', 'text', ...
            'String', '用户模板', ...
            'Position', [10, 150, 160, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');
        hUser = listbox(pUser, C, nonemptyCell(userNames, {'无用户模板'}), [10, 10, 178, 138]);

        % ===== Color templates =====
        pColor = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [8, 42, 198, 238], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', 'HighlightColor', C.border, 'ShadowColor', C.border);
        uicontrol('Parent', pColor, 'Style', 'text', ...
            'String', '颜色模板', ...
            'Position', [10, 206, 160, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');
        hColor = listbox(pColor, C, nonemptyCell(colorNames, {'无颜色模板'}), [10, 64, 178, 138]);

        % Color preview patches: 5×2 小色块。
        patchAx = gobjects(1, 10);
        patchObj = gobjects(1, 10);
        for j = 1:10
            col = mod(j-1, 5);
            row = floor((j-1) / 5);
            px = 12 + col * 35;
            py = 34 - row * 22;
            patchAx(j) = axes('Parent', pColor, 'Units', 'pixels', ...
                'Position', [px, py, 28, 16], ...
                'XTick', [], 'YTick', [], 'Box', 'on', ...
                'Color', [0.94 0.94 0.95], 'Tag', 'FBV2_ColorPreviewAxes');
            patchObj(j) = patch([0 1 1 0], [0 0 1 1], [0.55 0.55 0.55], ...
                'Parent', patchAx(j));
        end

        % ===== Common functions =====
        pFunc = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [214, 42, 198, 238], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', 'HighlightColor', C.border, 'ShadowColor', C.border);
        uicontrol('Parent', pFunc, 'Style', 'text', ...
            'String', '常用函数', ...
            'Position', [10, 206, 160, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');
        hFunc = listbox(pFunc, C, nonemptyCell(funcNames, {'无常用函数'}), [10, 54, 178, 144]);

        uicontrol('Parent', pFunc, 'Style', 'pushbutton', ...
            'String', '运行选中', 'Position', [10, 16, 84, 28], ...
            'FontSize', 9, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_green, 'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() runCurrentFunction()));
        uicontrol('Parent', pFunc, 'Style', 'pushbutton', ...
            'String', '刷新列表', 'Position', [104, 16, 84, 28], ...
            'FontSize', 9, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_gray, 'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() refreshTemplateLists()));

        % === Callbacks ===
        % 选择类回调使用 onSelect：选中预设/函数只更新 GUI 预览，不把图窗置顶。
        set(hPreset, 'Callback', onSelect(@() updatePreviewForPreset()));
        set(hColor,  'Callback', on(@() onColorSelect()));
        set(hFunc,   'Callback', onSelect(@() runFunctionFromListbox()));

        % loadAllTemplateData(): 从 templates 中读取所有配置。
        function loadAllTemplateData(doClear)
            if nargin < 1, doClear = false; end

            % 每次读取模板前，重新确认 templates 已加入 MATLAB 路径
            initFigSProjectPath(false);

            if doClear
                try clear('preset_styles'); catch, end
                try clear('color_schemes'); catch, end
                try clear('fb_color'); catch, end
                try clear('user_styles'); catch, end
                try clear('common_functions'); catch, end
            end

            [presetDefs, presetNames, presetKeys] = loadPresetTemplateData();
            [colorDefs,  colorNames,  colorKeys]  = loadColorTemplateData();
            [userDefs,   userNames,   userKeys]   = loadUserTemplateData();
            [funcDefs,   funcNames,   funcKeys]   = loadCommonFunctionData();
        end

        % refreshTemplateLists(): 修改 templates/*.m 后，点击此按钮刷新 GUI 列表。
        function refreshTemplateLists()
            loadAllTemplateData(true);
            refreshOneList(hPreset, presetNames);
            refreshOneList(hColor,  colorNames);
            refreshOneList(hUser,   userNames);
            refreshOneList(hFunc,   funcNames);
            if ~isempty(colorKeys)
                updateColorBlocks(colorKeys{min(get(hColor, 'Value'), numel(colorKeys))});
            end
            toast('已从 templates 文件夹刷新预设、颜色、用户模板和常用函数');
        end

        function refreshOneList(h, names)
            names = nonemptyCell(names, {'无内容'});
            oldVal = 1;
            try oldVal = get(h, 'Value'); catch, end
            newVal = min(max(1, oldVal), numel(names));
            set(h, 'String', names, 'Value', newVal);
        end

        function [defs, names, keys] = loadPresetTemplateData()
            defs = struct(); names = {}; keys = {};
            try
                [defs, pNames, keys] = callTemplateFunction('preset_styles');
                names = displayNamesFromStruct(pNames, defs, keys);
            catch ME
                toast(['读取 preset_styles.m 失败: ' ME.message]);
            end
        end

        function [defs, names, keys] = loadColorTemplateData()
            defs = struct(); names = {}; keys = {};
            try
                [defs, cNames, keys] = callTemplateFunction('color_schemes');
                names = displayNamesFromStruct(cNames, defs, keys);
            catch ME
                toast(['读取 color_schemes.m 失败: ' ME.message]);
            end
        end

        function [defs, names, keys] = loadUserTemplateData()
            defs = struct(); names = {}; keys = {};
            try
                try
                    [defs, uNames, keys] = callTemplateFunction('user_styles');
                catch
                    defs = callTemplateFunction('user_styles');
                    uNames = struct();
                    keys = fieldnames(defs);
                    for kk = 1:numel(keys)
                        key = keys{kk};
                        if isstruct(defs.(key)) && isfield(defs.(key), 'name')
                            uNames.(key) = defs.(key).name;
                        else
                            uNames.(key) = key;
                        end
                    end
                end
                names = displayNamesFromStruct(uNames, defs, keys);
            catch ME
                toast(['读取 user_styles.m 失败: ' ME.message]);
            end
        end

        function [defs, names, keys] = loadCommonFunctionData()
            defs = struct(); names = {}; keys = {};
            try
                [defs, fNames, keys] = callTemplateFunction('common_functions');
                names = displayNamesFromStruct(fNames, defs, keys);
            catch ME
                toast(['读取 common_functions.m 失败: ' ME.message]);
            end
        end

        function names = displayNamesFromStruct(nameStruct, defStruct, keys)
            names = cell(size(keys));
            for kk = 1:numel(keys)
                key = keys{kk};
                if isstruct(nameStruct) && isfield(nameStruct, key)
                    names{kk} = nameStruct.(key);
                elseif isstruct(defStruct) && isfield(defStruct, key) && ...
                        isstruct(defStruct.(key)) && isfield(defStruct.(key), 'name')
                    names{kk} = defStruct.(key).name;
                else
                    names{kk} = key;
                end
            end
        end

        function c = nonemptyCell(c, fallback)
            if isempty(c), c = fallback; end
        end

        % applyCurrentPreset(): 将左侧选中的预设风格应用到所有图窗。
        function applyCurrentPreset()
            idx = get(hPreset, 'Value');
            if isempty(presetKeys) || idx > numel(presetKeys)
                return;
            end
        
            % 关键：没有普通绘图窗口时，不执行预设
            figs = fb_util('targetfigs');
            if isempty(figs)
                toast('当前没有可应用预设的普通图窗，请先绘图。');
                return;
            end
        
            key = presetKeys{idx};
        
            try
                if isfield(presetDefs, key)
                    sPreset = normalizeUserStyle(presetDefs.(key));
                    fb_apply('all', sPreset);
                else
                    fb_apply('preset', key);
                end
                toast(['已应用预设: ' presetNames{idx}]);
            catch ME
                toast(['应用预设失败: ' ME.message]);
            end
        end

        % applyCurrentTemplate(): 将右上选中的用户模板应用到所有图窗。
        function applyCurrentTemplate()
            idx = get(hUser, 'Value');
            if isempty(userKeys) || idx > numel(userKeys), return; end
            key = userKeys{idx};
            if ~isfield(userDefs, key), return; end
            try
                applyUserTemplateStruct(userDefs.(key));
                toast(['已应用模板: ' userNames{idx}]);
            catch ME
                toast(['应用用户模板失败: ' ME.message]);
            end
        end

        % applyUserTemplateStruct(): 用户模板统一从 user_styles.m 的结构体读取。
        function applyUserTemplateStruct(us)
            if ~isstruct(us)
                error('用户模板必须是结构体。');
            end
            s = normalizeUserStyle(us);
            if isfield(s, 'name'), s = rmfield(s, 'name'); end
            if isfield(s, 'description'), s = rmfield(s, 'description'); end

            % fb_apply 已统一处理 figure/axes/data，并遍历 subplot/tiledlayout 中的全部坐标轴。
            try
                fb_apply('all', s);
            catch
                fb_apply();
            end

            % 高级扩展：用户可在 user_styles.m 中写 callback = @myFcn。
            % myFcn 会收到一个 ctx 结构体，可继续自定义线条、柱图、曲面等细节。
            % 多图场景下为每个目标图窗各执行一次 callback，确保所有图片都与模板严格一致，
            % 而不是只处理第一个/当前图窗。
            if isfield(us, 'callback') && isa(us.callback, 'function_handle')
                initFigSProjectPath(false);
                figs = [];
                try figs = fb_util('targetfigs'); catch, end
                if ~isempty(figs)
                    for ff = figs(:)'
                        ctx = createTemplateContext(ff);
                        feval(us.callback, ctx);
                    end
                else
                    % 无目标图窗时回退到默认上下文，保持原有行为。
                    ctx = createTemplateContext();
                    feval(us.callback, ctx);
                end
            end
        end

        % applyStyleStructToAllSubplots(s): 本地样式应用器，确保 subplot/tiledlayout 的每个子图都被处理。
        function applyStyleStructToAllSubplots(s)
            if ~isstruct(s), return; end
            figs = fb_util('targetfigs');
            for ff = figs(:)'
                try
                    if isfield(s, 'figureColor'), set(ff, 'Color', s.figureColor); end
                    if isfield(s, 'figureUnits'), set(ff, 'Units', s.figureUnits); end
                    if isfield(s, 'figureWidth') && isfield(s, 'figureHeight')
                        oldPos = get(ff, 'Position');
                        set(ff, 'Position', [oldPos(1), oldPos(2), s.figureWidth, s.figureHeight]);
                        set(ff, 'PaperUnits', 'centimeters');
                        set(ff, 'PaperPosition', [0, 0, s.figureWidth, s.figureHeight]);
                        set(ff, 'PaperSize', [s.figureWidth, s.figureHeight]);
                    end
                catch
                end

                axs = fb_util('targetaxes', ff);
                for ax = axs(:)'
                    applyStyleToOneAxes(ax, s);
                end
            end

            if isfield(s, 'colorScheme') && (ischar(s.colorScheme) || isstring(s.colorScheme))
                applyColorSchemeToAllAxes(s.colorScheme);
            end
        end

        function applyStyleToOneAxes(ax, s)
            if isempty(ax) || ~isgraphics(ax, 'axes'), return; end
            try
                if isfield(s, 'axesLineWidth'), set(ax, 'LineWidth', s.axesLineWidth); end
                if isfield(s, 'grid'), grid(ax, s.grid); end
                if isfield(s, 'gridMinor')
                    try set(ax, 'XMinorGrid', s.gridMinor); catch, end
                    try set(ax, 'YMinorGrid', s.gridMinor); catch, end
                    try set(ax, 'ZMinorGrid', s.gridMinor); catch, end
                end
                if isfield(s, 'gridLineStyle'), set(ax, 'GridLineStyle', s.gridLineStyle); end
                if isfield(s, 'minorGridLineStyle'), set(ax, 'MinorGridLineStyle', s.minorGridLineStyle); end
                if isfield(s, 'gridAlpha')
                    try set(ax, 'GridAlpha', s.gridAlpha); catch, end
                    try set(ax, 'MinorGridAlpha', s.gridAlpha); catch, end
                end
                if isfield(s, 'box'), set(ax, 'Box', s.box); end
                if isfield(s, 'tickDir'), set(ax, 'TickDir', s.tickDir); end
                if isfield(s, 'tickLength'), set(ax, 'TickLength', [s.tickLength, s.tickLength]); end
                if isfield(s, 'fontName'), set(ax, 'FontName', s.fontName); end
                if isfield(s, 'fontSize'), set(ax, 'FontSize', s.fontSize); end
                if isfield(s, 'fontWeight'), set(ax, 'FontWeight', s.fontWeight); end
                if isfield(s, 'fontAngle'), set(ax, 'FontAngle', s.fontAngle); end
                if isfield(s, 'axesColor'), set(ax, 'Color', s.axesColor); end
                if isfield(s, 'xColor'), set(ax, 'XColor', s.xColor); end
                if isfield(s, 'yColor'), set(ax, 'YColor', s.yColor); end
                if isfield(s, 'zColor'), try set(ax, 'ZColor', s.zColor); catch, end; end
                if isfield(s, 'tickLabelInterpreter') && isprop(ax, 'TickLabelInterpreter')
                    set(ax, 'TickLabelInterpreter', s.tickLabelInterpreter);
                end
            catch
            end

            try
                labs = [get(ax, 'XLabel'), get(ax, 'YLabel'), get(ax, 'ZLabel')];
                ttl = get(ax, 'Title');
                if isfield(s, 'fontName'), set([labs, ttl], 'FontName', s.fontName); end
                if isfield(s, 'fontWeight'), set([labs, ttl], 'FontWeight', s.fontWeight); end
                if isfield(s, 'fontAngle'), set([labs, ttl], 'FontAngle', s.fontAngle); end
                if isfield(s, 'fontSize'), set(labs, 'FontSize', s.fontSize); end
                if isfield(s, 'titleFontSize'), set(ttl, 'FontSize', s.titleFontSize); end
            catch
            end

            applyDataStyleToOneAxes(ax, s);
        end

        function applyDataStyleToOneAxes(ax, s)
            objs = findall(ax);
            for obj = objs(:)'
                try
                    if ~isgraphics(obj) || isequal(obj, ax), continue; end
                    typ = lower(string(get(obj, 'Type')));
                    if typ == "text" || typ == "axes" || contains(typ, "legend") || contains(typ, "colorbar")
                        continue;
                    end
                    if isfield(s, 'dataLineWidth') && isprop(obj, 'LineWidth')
                        set(obj, 'LineWidth', s.dataLineWidth);
                    end
                    if isfield(s, 'marker') && isprop(obj, 'Marker') && ~strcmpi(string(s.marker), "保持")
                        set(obj, 'Marker', s.marker);
                    end
                    if isfield(s, 'markerSize')
                        if isprop(obj, 'MarkerSize'), set(obj, 'MarkerSize', s.markerSize); end
                        if isprop(obj, 'SizeData'), set(obj, 'SizeData', s.markerSize.^2); end
                    end
                    if isfield(s, 'markerFaceColor') && isprop(obj, 'MarkerFaceColor')
                        if strcmpi(string(s.markerFaceColor), "auto")
                            if isprop(obj, 'Color'), set(obj, 'MarkerFaceColor', get(obj, 'Color')); end
                        else
                            set(obj, 'MarkerFaceColor', s.markerFaceColor);
                        end
                    end
                    if isfield(s, 'edgeColor') && isprop(obj, 'EdgeColor'), set(obj, 'EdgeColor', s.edgeColor); end
                    if isfield(s, 'faceAlpha') && isprop(obj, 'FaceAlpha'), set(obj, 'FaceAlpha', s.faceAlpha); end
                    if isfield(s, 'barWidth') && isprop(obj, 'BarWidth'), set(obj, 'BarWidth', s.barWidth); end
                catch
                end
            end
        end

        function s = normalizeUserStyle(s)
            if isfield(s, 'axesLW') && ~isfield(s, 'axesLineWidth')
                s.axesLineWidth = s.axesLW;
            end
            if isfield(s, 'dataLW') && ~isfield(s, 'dataLineWidth')
                s.dataLineWidth = s.dataLW;
            end
            if isfield(s, 'titleFS') && ~isfield(s, 'titleFontSize')
                s.titleFontSize = s.titleFS;
            end
            dropFields = {'axesLW', 'dataLW', 'titleFS', 'callback'};
            for kk = 1:numel(dropFields)
                if isfield(s, dropFields{kk})
                    s = rmfield(s, dropFields{kk});
                end
            end
        end

        % createTemplateContext(fig): 传递给 templates/common_functions.m 或 user_styles.m callback 的上下文。
        % fig 可选：传入具体图窗时，ctx.getFigure() 固定返回该图窗
        % （多图场景下为每个图窗各执行一次 callback）。
        function ctx = createTemplateContext(fig)
            if nargin >= 1 && ~isempty(fig) && isgraphics(fig, 'figure')
                ctx.getFigure = @() fig;
            else
                ctx.getFigure = @getPreferredTargetFigure;
            end
            ctx.getAxes = @(f) fb_util('targetaxes', f);
            ctx.toast = @(msg) toast(msg);
            ctx.rememberFigure = @(f) rememberTargetFigure(f);
            ctx.bringToFront = @(f) bringTargetFigureToFront(f);
            ctx.getColorDefs = @() colorDefs;
            ctx.getColorKeys = @() colorKeys;
        end

        % runFunctionFromListbox(): 双击列表项时直接运行，单击只负责选中。
        % 外层回调已改为 onSelect（不置顶）；双击属于“执行命令”，此时才把目标图窗置顶。
        function runFunctionFromListbox()
            try
                fig0 = ancestor(hFunc, 'figure');
                if isgraphics(fig0) && strcmpi(get(fig0, 'SelectionType'), 'open')
                    runCurrentFunction();
                    bringTargetFigureToFront(getPreferredTargetFigure());
                end
            catch
            end
        end

        % runCurrentFunction(): 运行右侧常用函数。函数定义来自 templates/common_functions.m。
        function runCurrentFunction()
            idx = get(hFunc, 'Value');
            if isempty(funcKeys) || idx > numel(funcKeys), return; end
            key = funcKeys{idx};
            if ~isfield(funcDefs, key), return; end
            def = funcDefs.(key);
            try
                initFigSProjectPath(false);
                if isa(def, 'function_handle')
                    feval(def, createTemplateContext());
                elseif isstruct(def) && isfield(def, 'callback') && isa(def.callback, 'function_handle')
                    feval(def.callback, createTemplateContext());
                elseif isstruct(def) && isfield(def, 'functionName')
                    feval(def.functionName, createTemplateContext());
                else
                    error('common_functions.m 中 %s 缺少 callback。', key);
                end
                toast(['已运行函数: ' funcNames{idx}]);
            catch ME
                toast(['运行常用函数失败: ' ME.message]);
            end
        end

        % toggleColorEnabled(): 切换配色启用/停用状态。
        function toggleColorEnabled()
            colorEnabled = ~colorEnabled;
            if colorEnabled
                set(hColorToggle, 'String', '配色: 启用', ...
                    'BackgroundColor', C.btn_blue);
                idx = get(hColor, 'Value');
                if idx <= length(colorKeys)
                    updateColorBlocks(colorKeys{idx});
                    try applyColorSchemeToAllAxes(colorKeys{idx}); catch, end
                end
                toast('配色已启用');
            else
                set(hColorToggle, 'String', '配色: 停用', ...
                    'BackgroundColor', C.btn_gray);
                for jj = 1:10
                    if isgraphics(patchObj(jj))
                        set(patchObj(jj), 'FaceColor', [0.7 0.7 0.7]);
                    end
                end
                toast('配色已停用，使用默认颜色');
            end
        end

        % updatePreviewForPreset(): 选中预设时更新下方颜色预览块。
        function updatePreviewForPreset()
            idx = get(hPreset, 'Value');
            if isempty(presetKeys) || idx > length(presetKeys), return; end
            try
                key = presetKeys{idx};
                if isfield(presetDefs, key) && isfield(presetDefs.(key), 'colorScheme')
                    updateColorBlocks(presetDefs.(key).colorScheme);
                end
            catch
            end
        end

        % onColorSelect(): 选中颜色模板时更新预览；仅在启用状态下应用到图窗。
        function onColorSelect()
            idx = get(hColor, 'Value');
            if isempty(colorKeys) || idx > length(colorKeys), return; end
            ck = colorKeys{idx};
            updateColorBlocks(ck);
            if colorEnabled
                try applyColorSchemeToAllAxes(ck); catch, end
                toast(['配色: ' ck]);
            else
                toast(['配色(仅预览): ' ck]);
            end
        end

        % applyColorSchemeToAllAxes(schemeName): 将颜色模板应用到每个 Fig 的每个子图。
        % 这里不只依赖 fb_color，避免 subplot/tiledlayout 情况下只修改 CurrentAxes。
        function applyColorSchemeToAllAxes(schemeName)
            colors = resolveColorSchemeForApply(schemeName);
            if isempty(colors)
                % 兜底：保留对旧版 fb_color 的兼容。
                try fb_color('apply', schemeName); catch, end
                return;
            end

            figs = fb_util('targetfigs');
            for ff = figs(:)'
                axs = fb_util('targetaxes', ff);
                for ax = axs(:)'
                    % imagesc / surf / pcolor / contourf 等依赖 colormap 的图，
                    % 修改对象 Color/FaceColor 无效，必须把离散颜色模板插值为 colormap。
                    if axesHasColormapData(ax)
                        cmap = colorsToColormap(colors);
                        try
                            colormap(ax, cmap);
                        catch
                            try colormap(cmap); catch, end
                        end
                        refreshColorbarForAxes(ax);
                    end
                    applyColorsToOneAxes(ax, colors);
                end
            end
        end

        function colors = resolveColorSchemeForApply(schemeName)
            colors = [];
            if isempty(schemeName), return; end
            if isstring(schemeName), schemeName = char(schemeName); end

            try
                if isfield(colorDefs, schemeName)
                    colors = normalizeColorList(colorDefs.(schemeName));
                    if ~isempty(colors), return; end
                end
            catch
            end

            try
                S = fb_color('list');
                if isstruct(S) && isfield(S, schemeName)
                    colors = normalizeColorList(S.(schemeName));
                end
            catch
            end
        end

        function colors = normalizeColorList(v)
            colors = [];
            try
                if isnumeric(v) && size(v, 2) == 3
                    colors = v;
                elseif iscell(v)
                    tmp = zeros(0, 3);
                    for ii = 1:numel(v)
                        ci = v{ii};
                        if isnumeric(ci) && numel(ci) == 3
                            tmp(end+1, :) = reshape(ci, 1, 3); %#ok<AGROW>
                        elseif ischar(ci) || isstring(ci)
                            rgb = colorNameToRGB(char(ci));
                            if ~isempty(rgb), tmp(end+1, :) = rgb; end %#ok<AGROW>
                        end
                    end
                    colors = tmp;
                end
            catch
                colors = [];
            end
        end

        function rgb = colorNameToRGB(c)
            rgb = [];
            if isempty(c), return; end
            switch lower(strtrim(c))
                case {'y','yellow'},  rgb = [1 1 0];
                case {'m','magenta'}, rgb = [1 0 1];
                case {'c','cyan'},    rgb = [0 1 1];
                case {'r','red'},     rgb = [1 0 0];
                case {'g','green'},   rgb = [0 1 0];
                case {'b','blue'},    rgb = [0 0 1];
                case {'w','white'},   rgb = [1 1 1];
                case {'k','black'},   rgb = [0 0 0];
            end
        end

        function applyColorsToOneAxes(ax, colors)
            if isempty(ax) || ~isgraphics(ax, 'axes') || isempty(colors), return; end
            try set(ax, 'ColorOrder', colors); catch, end

            objs = findall(ax);
            objs = flipud(objs(:));
            k = 1;
            for ii = 1:numel(objs)
                obj = objs(ii);
                if ~isgraphics(obj) || isequal(obj, ax), continue; end
                try typ = lower(string(get(obj, 'Type'))); catch, typ = ""; end
                if typ == "text" || typ == "axes" || contains(typ, "legend") || contains(typ, "colorbar")
                    continue;
                end
                % 依赖 colormap 的对象（image/surface/contour、带映射 CData 的 scatter/patch）
                % 不按离散颜色上色，避免覆盖 colormap 渲染。
                if isColormapDependentObject(obj)
                    continue;
                end
                c = colors(mod(k - 1, size(colors, 1)) + 1, :);
                changed = false;
                if isprop(obj, 'Color')
                    try set(obj, 'Color', c); changed = true; catch, end
                end
                % Histogram/bar/patch/area 等对象没有普通 Color，填充色由 FaceColor 控制。
                if isprop(obj, 'FaceColor')
                    try set(obj, 'FaceColor', c); changed = true; catch, end
                end
                if isprop(obj, 'MarkerEdgeColor')
                    try set(obj, 'MarkerEdgeColor', c); changed = true; catch, end
                end
                if isprop(obj, 'MarkerFaceColor')
                    try
                        mfc = get(obj, 'MarkerFaceColor');
                        if ischar(mfc) || isstring(mfc) || (isnumeric(mfc) && numel(mfc) == 3)
                            set(obj, 'MarkerFaceColor', c);
                            changed = true;
                        end
                    catch
                    end
                end
                if changed
                    k = k + 1;
                end
            end
        end

        % isColormapDependentObject(obj): 判断对象是否依赖 axes colormap 上色。
        % image/surface/contour 以及使用数值 CData 映射的 scatter/patch 均属此类。
        function tf = isColormapDependentObject(obj)
            tf = false;
            if ~isgraphics(obj), return; end
            try ctype = lower(get(obj, 'Type')); catch, return; end
            switch ctype
                case 'image'
                    tf = ~isTrueColorObject(obj);
                case 'surface'
                    tf = ~isTrueColorObject(obj);
                case 'contour'
                    tf = true;
                case {'scatter', 'patch'}
                    tf = hasMappedCData(obj);
            end
        end

        % axesHasColormapData(ax): 判断坐标轴中是否存在依赖 colormap 的对象。
        function tf = axesHasColormapData(ax)
            tf = false;
            if isempty(ax) || ~isgraphics(ax, 'axes'), return; end
            children = findall(ax);
            for k = 1:numel(children)
                ch = children(k);
                if ~isgraphics(ch) || isequal(ch, ax), continue; end
                if isColormapDependentObject(ch)
                    tf = true;
                    return;
                end
            end
        end

        function tf = hasMappedCData(obj)
            tf = false;
            try cd = get(obj, 'CData'); catch, return; end
            if isempty(cd) || ~isnumeric(cd), return; end
            % 单个 1×3 RGB 或 N×3 真彩列表不算 colormap 映射数据。
            if ismatrix(cd) && size(cd, 2) == 3 && size(cd, 1) >= 1
                if all(cd(:) >= 0 & cd(:) <= 1), return; end
            end
            tf = true;
        end

        function tf = isTrueColorObject(obj)
            tf = false;
            try cd = get(obj, 'CData'); catch, return; end
            if isempty(cd) || ~isnumeric(cd), return; end
            % M×N×3 的 CData 是 RGB 真彩图，不应替换 colormap。
            if ndims(cd) == 3 && size(cd, 3) == 3
                tf = true;
                return;
            end
            if ismatrix(cd) && size(cd, 2) == 3 && all(cd(:) >= 0 & cd(:) <= 1)
                tf = true;
            end
        end

        % colorsToColormap(colors): 将离散颜色模板线性插值为 256 级 colormap。
        function cmap = colorsToColormap(colors)
            colors = double(colors);
            n = size(colors, 1);
            if n <= 1
                cmap = repmat(colors, 256, 1);
                return;
            end
            x  = linspace(0, 1, n);
            xi = linspace(0, 1, 256);
            cmap = interp1(x, colors, xi, 'linear');
            cmap = max(0, min(1, cmap));
        end

        % refreshColorbarForAxes(ax): 刷新属于该坐标轴的 colorbar，让颜色条同步更新。
        function refreshColorbarForAxes(ax)
            try
                fig = ancestor(ax, 'figure');
                cbs = findall(fig, 'Type', 'colorbar');
                for i = 1:numel(cbs)
                    try
                        if isequal(cbs(i).Axes, ax)
                            drawnow limitrate;
                        end
                    catch
                    end
                end
            catch
            end
        end

        % updateColorBlocks(schemeName): 根据配色方案名称更新颜色预览色块。
        function updateColorBlocks(schemeName)
            try
                if isfield(colorDefs, schemeName)
                    colors = colorDefs.(schemeName);
                else
                    S = fb_color('list');
                    if ~isfield(S, schemeName), return; end
                    colors = S.(schemeName);
                end
                nC = min(length(colors), 10);
                for jj = 1:10
                    if isgraphics(patchObj(jj))
                        if ~colorEnabled
                            set(patchObj(jj), 'FaceColor', [0.7 0.7 0.7]);
                        elseif jj <= nC
                            set(patchObj(jj), 'FaceColor', colors{jj});
                        else
                            set(patchObj(jj), 'FaceColor', [0.85 0.85 0.85]);
                        end
                    end
                end
            catch
            end
        end

        % 初始化：加载默认配色预览。
        if ~isempty(colorKeys)
            updateColorBlocks(colorKeys{1});
        end
    end

%% ============ 选项卡 2：图表调整 (Adjust) =================================
% 功能：调整视图方向、坐标轴样式、字体、网格、边框等图表属性
% 布局：左侧 = 视图按钮 → 默认标签输入 → 标签/文字按钮 → 轴/网格按钮 → 图样细调按钮 → 应用按钮
%       右侧面板 = 坐标轴参数（线宽、网格、边框、刻度、标题、标签、字体、字号、透明度、色图）
    function buildAdjustTab(tg, C)
        tab = uitab('Parent', tg, 'Title', '  调整  ');
        bg = uipanel('Parent', tab, 'Units', 'normalized', ...
            'Position', [0 0 1 1], 'BackgroundColor', C.panel_bg, ...
            'BorderType', 'none');

        % targetFigs(): 返回所有需要处理的普通图窗，排除本 GUI
        function figs = targetFigs()
            figs = fb_util('targetfigs');
        end

        % targetAxes(f): 返回当前 Fig 内全部普通数据坐标区。
        % 注意：必须包含 subplot/tiledlayout 中的所有子图，不能只处理 CurrentAxes。
        function axs = targetAxes(f)
            axs = allPlotAxes(f, false);
        end

        % allPlotAxes(f, includeInset): 更稳健的坐标轴收集器，兼容 subplot/tiledlayout。
        function axs = allPlotAxes(f, includeInset)
            if nargin < 2, includeInset = false; end
            axs = gobjects(0);
            if isempty(f) || ~isgraphics(f, 'figure'), return; end

            try
                axs = findall(f, '-isa', 'matlab.graphics.axis.Axes');
            catch
                try axs = findall(f, 'Type', 'axes'); catch, axs = gobjects(0); end
            end
            if isempty(axs), return; end

            keep = false(size(axs));
            for ii = 1:numel(axs)
                keep(ii) = isUsablePlotAxes(axs(ii), includeInset);
            end
            axs = axs(keep);

            % 尽量保持用户看到的绘图顺序，避免 findall 的逆序影响多子图处理。
            try axs = flipud(axs(:)); catch, axs = axs(:); end
        end

        function tf = isUsablePlotAxes(ax, includeInset)
            tf = false;
            try
                if isempty(ax) || ~isgraphics(ax, 'axes'), return; end
                tag = lower(string(get(ax, 'Tag')));
                cls = lower(string(class(ax)));
                if contains(tag, 'legend') || contains(tag, 'colorbar') || ...
                        contains(cls, 'legend') || contains(cls, 'colorbar') || ...
                        strcmpi(char(tag), 'FBV2_ColorPreviewAxes')
                    return;
                end
                if ~includeInset && strcmpi(char(tag), 'FBV2_InsetAxes')
                    return;
                end
                tf = true;
            catch
                tf = false;
            end
        end

        % eachAx(fn): 遍历所有非 GUI 图窗的坐标区，对每个坐标区执行 fn(ax)
        function eachAx(fn)
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs(:)'
                    try
                        fn(ax);
                    catch ME
                        fprintf(2, '[FigBest] Button callback skipped one axes: %s\n', ME.message);
                    end
                end
            end
        end
        % setAllTextInterp(interp): 设置所有图窗中全部文字的解析器 (tex/latex/none)
        function setAllTextInterp(interp)
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs'
                    try set(ax, 'TickLabelInterpreter', interp); catch, end
                    for h = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')]'
                        try set(h, 'Interpreter', interp); catch, end
                    end
                end
                for leg = findall(f, 'Type', 'legend')'
                    try set(leg, 'Interpreter', interp); catch, end
                end
                for cb = findall(f, 'Type', 'colorbar')'
                    try set(cb, 'TickLabelInterpreter', interp); catch, end
                end
            end
        end
        % setAllTextFont(fontName): 设置所有图窗中全部文字的字体名称
        function setAllTextFont(fontName)
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs'
                    try set(ax, 'FontName', fontName); catch, end
                    for h = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')]'
                        try set(h, 'FontName', fontName); catch, end
                    end
                end
                for leg = findall(f, 'Type', 'legend')'
                    try set(leg, 'FontName', fontName); catch, end
                end
                for cb = findall(f, 'Type', 'colorbar')'
                    try set(cb, 'FontName', fontName); catch, end
                end
            end
        end
        % setFigSize(w, h): 将所有非 GUI 图窗的画布尺寸设为 w×h (厘米)
        function setFigSize(w, h)
            figs = targetFigs();
            if isempty(figs)
                toast('当前没有可调整尺寸的普通图窗');
                return;
            end

            ws = warning('off');
            for f = figs(:)'
                if ~isTargetFigure(f), continue; end
                try
                    oldUnits = get(f, 'Units');
                    set(f, 'Units', 'centimeters');
                    pos = get(f, 'Position');
                    set(f, 'Position', [pos(1), pos(2), w, h]);
                    set(f, 'PaperUnits', 'centimeters');
                    set(f, 'PaperSize', [w, h]);
                    set(f, 'PaperPosition', [0, 0, w, h]);
                    try set(f, 'Units', oldUnits); catch, end
                catch
                end
            end
            warning(ws);
            drawnow limitrate nocallbacks;
            toast(sprintf('画布尺寸: %.1f × %.1f cm', w, h));
        end
        % customRatio(): 弹窗让用户自定义画布宽高 (厘米)
        function customRatio()
            dft = currentFigureSizeDefaults();
            answer = inputdlg({'宽度 (cm):', '高度 (cm):'}, ...
                '自定义画布比例', 1, dft);
            if ~isempty(answer)
                w = str2double(answer{1});
                h = str2double(answer{2});
                if ~isnan(w) && ~isnan(h) && w > 0 && h > 0
                    setFigSize(w, h);
                else
                    toast('请输入有效的数字 (cm)');
                end
            end
        end

        % currentFigureSizeDefaults(): 点击“比例”时读取当前图窗尺寸作为默认输入值。
        % 多图且尺寸不一致时，随机取一个普通图窗的宽高。
        function dft = currentFigureSizeDefaults()
            dft = {'16', '10'};
            figs = targetFigs();
            if isempty(figs), return; end

            sz = zeros(0, 2);
            for kk = 1:numel(figs)
                f = figs(kk);
                if ~isgraphics(f, 'figure'), continue; end
                oldUnits = '';
                try oldUnits = get(f, 'Units'); catch, end
                try
                    set(f, 'Units', 'centimeters');
                    pos = get(f, 'Position');
                    if numel(pos) >= 4 && all(isfinite(pos(3:4))) && all(pos(3:4) > 0)
                        sz(end+1, :) = pos(3:4); %#ok<AGROW>
                    end
                catch
                end
                try
                    if ~isempty(oldUnits), set(f, 'Units', oldUnits); end
                catch
                end
            end

            if isempty(sz), return; end

            % 判断是否存在不同尺寸；存在则随机取一个，否则取第一个。
            if size(sz, 1) > 1 && any(any(abs(sz - sz(1, :)) > 1e-6, 2))
                idx = randi(size(sz, 1));
            else
                idx = 1;
            end

            dft = {sprintf('%.4g', sz(idx, 1)), sprintf('%.4g', sz(idx, 2))};
        end

        % ---- Compact section helpers for the Adjust page ----
        function p = sectionPanel(titleText, pos)
            p = uipanel('Parent', bg, 'Units', 'pixels', ...
                'Position', pos, 'BackgroundColor', C.panel_bg, ...
                'BorderType', 'line', 'HighlightColor', C.border, ...
                'ShadowColor', C.border);
            uicontrol('Parent', p, 'Style', 'text', ...
                'String', ['  ' titleText], ...
                'Position', [8, pos(4)-24, pos(3)-16, 18], ...
                'FontSize', 10, 'FontWeight', 'bold', ...
                'ForegroundColor', C.title_fg, ...
                'BackgroundColor', C.panel_bg, ...
                'HorizontalAlignment', 'left');
        end

        function makeButtonGrid(parent, names, cbs, nCol, x0, y0, bw, bh, gapX, gapY)
            for kk = 1:numel(names)
                if isempty(names{kk}), continue; end
                col = mod(kk-1, nCol);
                row = floor((kk-1) / nCol);
                x = x0 + col * (bw + gapX);
                y = y0 - row * (bh + gapY);
                uicontrol('Parent', parent, 'Style', 'pushbutton', ...
                    'String', names{kk}, 'Position', [x, y, bw, bh], ...
                    'FontSize', 8.5, ...
                    'BackgroundColor', C.subpanel_bg, ...
                    'ForegroundColor', C.label_fg, ...
                    'Callback', on(cbs{kk}));
            end
        end

        pView  = sectionPanel('视图 / 画布', [8, 452, 404, 58]);
        pLabel = sectionPanel('默认标签', [8, 356, 404, 88]);
        pText  = sectionPanel('标签 / 字体 / 解析器', [8, 236, 404, 112]);
        pData  = sectionPanel('数据对象 / 标记 / 局部放大', [8, 174, 404, 56]);
        pAxis  = sectionPanel('坐标轴 / 网格 / 背景', [8, 48, 404, 118]);

        % ---- View and canvas buttons ----
        
        views = {'XY','XZ','YZ','3D','透视','比例','3:2'};
        viewCB = {
            @() eachAx(@(ax) view(ax, 0, 90)), ...       % 1 XY 视图
            @() eachAx(@(ax) view(ax, 0, 0)), ...        % 2 XZ 视图
            @() eachAx(@(ax) view(ax, 90, 0)), ...       % 3 YZ 视图
            @() eachAx(@(ax) view(ax, 3)), ...           % 4 3D 视图
            @() eachAx(@(ax) camproj(ax, 'perspective')), ... % 5 透视
            @() customRatio(), ...                       % 6 比例 (自定义宽高)
            @() setFigSize(20, 13.34), ...               % 7 3:2 (20cm×13.34cm)
        };
        makeButtonGrid(pView, views, viewCB, 7, 12, 8, 52, 24, 4, 4);

        % ---- Default text inputs ----

        % 说明：输入框本身保持为空；灰色提示文字作为覆盖层显示在输入框背景上。
        % 提示文字不是 edit 的 String，因此不会被选中、修改，也不会写入图中的 xlabel/ylabel/title。
        defTags = {'DefXLabel','DefYLabel','DefZLabel','DefTitle'};
        defHints = {'X轴标签', 'Y轴标签', 'Z轴标签', '图标题'};
        defTip  = {'输入 xlabel，例如 Time / 时间', ...
                   '输入 ylabel，例如 Voltage / 电压', ...
                   '输入 zlabel，例如 Temperature / 温度', ...
                   '输入 title，例如 SOH estimation results'};
        defEditPos  = {[96, 36, 140, 24], [246, 36, 140, 24], [96, 8, 140, 24], [246, 8, 140, 24]};
        for k = 1:4
            hEdit = uicontrol('Parent', pLabel, 'Style', 'edit', 'String', '', ...
                'Position', defEditPos{k}, 'FontSize', 10, ...
                'Tag', defTags{k}, ...
                'TooltipString', defTip{k}, ...
                'BackgroundColor', C.input_bg, 'ForegroundColor', C.input_fg, ...
                'Callback', @(src,~) updateLabelHint(src), ...
                'KeyPressFcn', @(src,~) hideLabelHint(src));

            hp = defEditPos{k};
            uicontrol('Parent', pLabel, 'Style', 'text', 'String', defHints{k}, ...
                'Position', [hp(1)+6, hp(2)+4, hp(3)-12, hp(4)-8], ...
                'FontSize', 9, 'HorizontalAlignment', 'left', ...
                'BackgroundColor', C.input_bg, 'ForegroundColor', [0.55 0.55 0.55], ...
                'Tag', [defTags{k} '_Hint'], ...
                'Enable', 'inactive', ...
                'ButtonDownFcn', @(~,~) focusLabelEdit(get(hEdit,'Tag')));
        end

        % ---- Label / Font / Interpreter buttons ----
        ltBtns = {'应用标签','修正刻度','TeX','LaTeX', ...
                  '中英字体','全局字体','全局字号','字号+', ...
                  '字号-','TimesNR','Arial','撤销'};
        ltCb = {
            @() applyDefLabels(), ...
            @() eachAx(@(ax) set(ax,'XTickLabelMode','auto','YTickLabelMode','auto','ZTickLabelMode','auto')), ...
            @() setAllTextInterp('tex'), ...
            @() setAllTextInterp('latex'), ...
            @() applyCJKFontToLabels(), ...
            @() pickGlobalFont(), ...
            @() pickGlobalFontSize(), ...
            @() scaleAllFonts(1.15), ...
            @() scaleAllFonts(0.85), ...
            @() setAllTextFont('Times New Roman'), ...
            @() setAllTextFont('Arial'), ...
            @() undoLast() ...
        };
        % pickGlobalFont(): 弹窗列出所有可用字体，选择后应用到全部图窗
        function pickGlobalFont()
            fonts = listfonts();
            initVal = find(strcmpi(fonts, 'Helvetica'), 1);
            if isempty(initVal), initVal = 1; end
            [sel, ok] = listdlg('ListString', fonts, ...
                'SelectionMode', 'single', 'ListSize', [300 400], ...
                'Name', '选择全局字体', 'PromptString', '请选择图表字体:', ...
                'InitialValue', initVal);
            if ok && ~isempty(sel)
                setAllTextFont(fonts{sel});
                toast(['全局字体: ' fonts{sel}]);
            end
        end
        % pickGlobalFontSize(): 弹窗输入字号，应用到全部图窗
        function pickGlobalFontSize()
            answer = inputdlg('请输入全局字号:', '全局字号', 1, {'10'});
            if isempty(answer), return; end
            fs = str2double(answer{1});
            if isnan(fs) || fs <= 0, return; end
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs'
                    set(ax, 'FontSize', fs);
                    set(get(ax, 'Title'), 'FontSize', fs + 2);
                    for lbl = [get(ax, 'XLabel'), get(ax, 'YLabel'), get(ax, 'ZLabel')]
                        set(lbl, 'FontSize', fs);
                    end
                end
                for leg = findall(f, 'Type', 'legend')'
                    try set(leg, 'FontSize', max(1, fs - 1)); catch, end
                end
                for cb = findall(f, 'Type', 'colorbar')'
                    try set(cb, 'FontSize', max(1, fs - 1)); catch, end
                end
            end
            toast(['全局字号: ' num2str(fs)]);
        end
        % scaleAllFonts(factor): 对所有 Fig 的全部子图同步缩放字体，避免只缩放当前子图。
        function scaleAllFonts(factor)
            if isempty(factor) || ~isnumeric(factor) || ~isfinite(factor) || factor <= 0
                return;
            end
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs(:)'
                    try set(ax, 'FontSize', max(1, get(ax, 'FontSize') * factor)); catch, end
                    hs = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')];
                    for h = hs(:)'
                        try set(h, 'FontSize', max(1, get(h, 'FontSize') * factor)); catch, end
                    end
                end
                for leg = findall(f, 'Type', 'legend')'
                    try set(leg, 'FontSize', max(1, get(leg, 'FontSize') * factor)); catch, end
                end
                for cb = findall(f, 'Type', 'colorbar')'
                    try set(cb, 'FontSize', max(1, get(cb, 'FontSize') * factor)); catch, end
                end
            end
            toast(sprintf('字号缩放 %.2g，已作用于所有子图', factor));
        end

        % applyCJKFontToLabels(): 安全处理中英文字体
        % 纯英文/纯中文：只设置 FontName，不改写标签 String；
        % 中英混排：仅在必要时写入 \fontname{}，并强制使用 TeX 解释器。
        % 再点一次会清除已有 \fontname{} 指令。
        function applyCJKFontToLabels()
            cnFont = 'SimSun';             % Windows: 宋体
            enFont = 'Times New Roman';   % 英文字体
            hasFontname = false;

            % 第一遍扫描：只检查真实图窗中的 title/xlabel/ylabel/zlabel
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs(:)'
                    for h = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')]'
                        try
                            str = get(h, 'String');
                            if textHasFontname(str)
                                hasFontname = true;
                                break;
                            end
                        catch
                        end
                    end
                    if hasFontname, break; end
                end
                if hasFontname, break; end
            end

            % 第二遍：已有 \fontname{} 则清除；否则按语言设置字体
            changed = 0;
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs(:)'
                    hs = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')];
                    for h = hs(:)'
                        try
                            str = get(h, 'String');
                            if isemptyText(str), continue; end

                            if hasFontname
                                str = stripFontnameText(str);
                                set(h, 'String', str, 'Interpreter', 'tex');
                                changed = changed + 1;
                            else
                                % 跳过 MATLAB/GUI 的泛化默认标签，避免 X/Y/Title 被写成带 \fontname 的字符串
                                if isGenericDefaultLabel(str), continue; end
                                [newStr, fontName, needTex] = formatMixedFontText(str, cnFont, enFont);
                                if needTex
                                    set(h, 'String', newStr, 'Interpreter', 'tex', 'FontName', fontName);
                                else
                                    set(h, 'String', newStr, 'FontName', fontName);
                                end
                                changed = changed + 1;
                            end
                        catch ME
                            fprintf(2, '[FigBest] CJK font skipped one text: %s\n', ME.message);
                        end
                    end
                end
            end

            if hasFontname
                toast(sprintf('已清除 \\fontname 指令，共处理 %d 个标签', changed));
            else
                toast(sprintf('中英字体已应用，共处理 %d 个标签', changed));
            end
        end

        function tf = textHasFontname(str)
            tf = false;
            if iscell(str)
                for ii = 1:numel(str)
                    tf = tf || ~isempty(strfind(char(str{ii}), '\fontname{')); %#ok<STREMP>
                end
            elseif isstring(str)
                for ii = 1:numel(str)
                    tf = tf || ~isempty(strfind(char(str(ii)), '\fontname{')); %#ok<STREMP>
                end
            else
                tf = ~isempty(strfind(char(str), '\fontname{')); %#ok<STREMP>
            end
        end

        function tf = isemptyText(str)
            if isempty(str)
                tf = true;
            elseif iscell(str)
                tf = all(cellfun(@(x) isempty(strtrim(char(x))), str));
            elseif isstring(str)
                tf = all(strlength(strtrim(str)) == 0);
            else
                tf = isempty(strtrim(char(str)));
            end
        end

        function out = stripFontnameText(str)
            if iscell(str)
                out = str;
                for ii = 1:numel(out)
                    out{ii} = regexprep(char(out{ii}), '\\fontname\{[^}]*\}', '');
                end
            elseif isstring(str)
                out = str;
                for ii = 1:numel(out)
                    out(ii) = string(regexprep(char(out(ii)), '\\fontname\{[^}]*\}', ''));
                end
            else
                out = regexprep(char(str), '\\fontname\{[^}]*\}', '');
            end
        end

        function tf = isGenericDefaultLabel(str)
            raw = stripFontnameText(str);
            if iscell(raw) || isstring(raw)
                if numel(raw) ~= 1, tf = false; return; end
                raw = char(raw(1));
            end
            raw = strtrim(char(raw));
            tf = any(strcmp(raw, {'X','Y','Z','Title'}));
        end

        function [out, fontName, needTex] = formatMixedFontText(str, cnFont, enFont)
            if iscell(str)
                out = str;
                fontName = enFont;
                needTex = false;
                for ii = 1:numel(str)
                    [out{ii}, fontName, nt] = formatMixedFontOneLine(char(str{ii}), cnFont, enFont);
                    needTex = needTex || nt;
                end
            elseif isstring(str)
                out = str;
                fontName = enFont;
                needTex = false;
                for ii = 1:numel(str)
                    [tmp, fontName, nt] = formatMixedFontOneLine(char(str(ii)), cnFont, enFont);
                    out(ii) = string(tmp);
                    needTex = needTex || nt;
                end
            else
                [out, fontName, needTex] = formatMixedFontOneLine(char(str), cnFont, enFont);
            end
        end

        function [out, fontName, needTex] = formatMixedFontOneLine(s0, cnFont, enFont)
            s0 = regexprep(s0, '\\fontname\{[^}]*\}', '');
            hasCN = any(arrayfun(@isCJKChar, s0));
            hasEN = any(arrayfun(@isLatinDigitOrSymbol, s0));

            if hasCN && hasEN
                out = addFontnameByLanguage(s0, cnFont, enFont);
                fontName = enFont;
                needTex = true;
            elseif hasCN
                out = s0;
                fontName = cnFont;
                needTex = false;
            else
                out = s0;
                fontName = enFont;
                needTex = false;
            end
        end

        function out = addFontnameByLanguage(s0, cnFont, enFont)
            out = '';
            n = numel(s0);
            p = 1;
            while p <= n
                isCN = isCJKChar(s0(p));
                q = p;
                while q <= n && isCJKChar(s0(q)) == isCN
                    q = q + 1;
                end
                seg = s0(p:q-1);
                if isCN
                    out = [out '\fontname{' cnFont '}' seg]; %#ok<AGROW>
                else
                    out = [out '\fontname{' enFont '}' seg]; %#ok<AGROW>
                end
                p = q;
            end
        end

        function tf = isLatinDigitOrSymbol(c)
            % 非中文且不是空白字符，视为英文字体段；包含英文、数字、单位、括号、百分号等
            tf = ~isCJKChar(c) && ~isspace(c);
        end

        function tf = isCJKChar(c)
            code = double(c);
            tf = (code >= hex2dec('4E00') && code <= hex2dec('9FFF')) || ...
                 (code >= hex2dec('3400') && code <= hex2dec('4DBF')) || ...
                 (code >= hex2dec('3000') && code <= hex2dec('303F')) || ...
                 (code >= hex2dec('FF00') && code <= hex2dec('FFEF')) || ...
                 (code >= hex2dec('FE30') && code <= hex2dec('FE4F'));
        end
        makeButtonGrid(pText, ltBtns, ltCb, 4, 12, 58, 90, 23, 5, 4);

        % ---- Data object / marker / inset buttons ----
        dataBtns = {'线宽','柱宽','标记大小','添加标记','清除标记','局部放大'};
        dataCb = {
            @() setDataLineWidthPrompt(), ...
            @() setBarWidthPrompt(), ...
            @() setMarkerSizePrompt(), ...
            @() addMarkers(), ...
            @() clearMarkers(), ...
            @() interactiveInsetFromGUI() ...
        };
        makeButtonGrid(pData, dataBtns, dataCb, 6, 10, 8, 60, 23, 5, 4);

        % ---- Axis / Grid / Background buttons ----
        agBtns = {'坐标轴边框','粗','细','轴范围','刻度', ...
                  '网格X','网格Y','内容适配','小刻度X','小刻度Y', ...
                  'X标签旋转','透明背景','白底黑线','黑底白线',''};
        agCb = {
            @() eachAx(@(ax) set(ax,'Box',tern(strcmp(get(ax,'Box'),'on'),'off','on'))), ...
            @() eachAx(@(ax) set(ax,'LineWidth',get(ax,'LineWidth')+0.5)), ...
            @() eachAx(@(ax) set(ax,'LineWidth',max(0.3,get(ax,'LineWidth')-0.5))), ...
            @() eachAx(@(ax) axis(ax,'tight')), ...
            @() eachAx(@(ax) set(ax,'TickDir',tern(strcmp(get(ax,'TickDir'),'in'),'out','in'))), ...
            @() eachAx(@(ax) set(ax,'XGrid',tern(strcmp(get(ax,'XGrid'),'on'),'off','on'))), ...
            @() eachAx(@(ax) set(ax,'YGrid',tern(strcmp(get(ax,'YGrid'),'on'),'off','on'))), ...
            @() eachAx(@(ax) fitAxesContent(ax)), ...
            @() eachAx(@(ax) set(ax,'XMinorTick',tern(strcmp(get(ax,'XMinorTick'),'on'),'off','on'))), ...
            @() eachAx(@(ax) set(ax,'YMinorTick',tern(strcmp(get(ax,'YMinorTick'),'on'),'off','on'))), ...
            @() eachAx(@(ax) xtickangle(ax, tern(xtickangle(ax)==0, 45, 0))), ...
            @() eachAx(@(ax) set(ax,'Color','none')), ...
            @() eachAx(@(ax) applyAxesTheme(ax, 'light')), ...
            @() eachAx(@(ax) applyAxesTheme(ax, 'dark')), ...
            @() toast('') ...
        };
        function addMarkers()
            answer = inputdlg('每条线添加几个标记?', '添加标记', 1, {'10'});
            if isempty(answer), return; end
            n = str2double(answer{1});
            if isnan(n) || n < 1, return; end
            figs = targetFigs();
            for fi = 1:length(figs)
                f = figs(fi);
                axs = targetAxes(f);
                for ai = 1:length(axs)
                    ax = axs(ai);
                    lines = findall(ax, 'Type', 'line');
                    for li = 1:length(lines)
                        ln = lines(li);
                        xd = get(ln, 'XData');
                        if isempty(xd) || length(xd) < 2, continue; end
                        idx = round(linspace(1, length(xd), n));
                        set(ln, 'Marker', 'o', 'MarkerIndices', idx, ...
                            'MarkerSize', 6, 'MarkerFaceColor', 'auto');
                    end
                end
            end
            toast(['已为每条线添加 ' num2str(n) ' 个标记']);
        end
        function clearMarkers()
            figs = targetFigs();
            for fi = 1:length(figs)
                f = figs(fi);
                axs = targetAxes(f);
                for ai = 1:length(axs)
                    ax = axs(ai);
                    lines = findall(ax, 'Type', 'line');
                    for li = 1:length(lines)
                        set(lines(li), 'Marker', 'none');
                    end
                end
            end
            toast('已清除所有标记');
        end
        function setDataLineWidthPrompt()
            answer = inputdlg({'请输入数据线宽：'}, '设置线宽', 1, {'1.5'});
            if isempty(answer), return; end
            lw = str2double(answer{1});
            if isnan(lw) || lw <= 0
                toast('请输入大于 0 的线宽');
                return;
            end

            n = 0;
            figs = targetFigs();
            for fi = 1:numel(figs)
                axs = targetAxes(figs(fi));
                for ai = 1:numel(axs)
                    objs = findall(axs(ai));
                    for oi = 1:numel(objs)
                        if strcmp(get(objs(oi), 'Type'), 'axes')
                            continue;
                        end
                        if isprop(objs(oi), 'LineWidth')
                            try
                                set(objs(oi), 'LineWidth', lw);
                                n = n + 1;
                            catch
                            end
                        end
                    end
                end
            end

            toast(sprintf('已设置线宽 %.2g，共修改 %d 个对象', lw, n));
        end

        function setBarWidthPrompt()
            answer = inputdlg({'请输入柱宽，建议 0.3～1.0：'}, '设置柱宽', 1, {'0.8'});
            if isempty(answer), return; end
            bw0 = str2double(answer{1});
            if isnan(bw0) || bw0 <= 0 || bw0 > 1.5
                toast('请输入有效柱宽，建议 0.3～1.0');
                return;
            end

            n = 0;
            figs = targetFigs();
            for fi = 1:numel(figs)
                axs = targetAxes(figs(fi));
                for ai = 1:numel(axs)
                    objs = findall(axs(ai));
                    for oi = 1:numel(objs)
                        if isprop(objs(oi), 'BarWidth')
                            try
                                set(objs(oi), 'BarWidth', bw0);
                                n = n + 1;
                            catch
                            end
                        end
                    end
                end
            end

            if n == 0
                toast('当前图窗中未找到柱状图对象');
            else
                toast(sprintf('已设置柱宽 %.2g，共修改 %d 个对象', bw0, n));
            end
        end

        function setMarkerSizePrompt()
            answer = inputdlg({'请输入标记大小：'}, '设置标记大小', 1, {'6'});
            if isempty(answer), return; end
            ms = str2double(answer{1});
            if isnan(ms) || ms <= 0
                toast('请输入大于 0 的标记大小');
                return;
            end

            n = 0;
            figs = targetFigs();
            for fi = 1:numel(figs)
                axs = targetAxes(figs(fi));
                for ai = 1:numel(axs)
                    objs = findall(axs(ai));
                    for oi = 1:numel(objs)
                        if isprop(objs(oi), 'MarkerSize')
                            try
                                set(objs(oi), 'MarkerSize', ms);
                                n = n + 1;
                            catch
                            end
                        elseif isprop(objs(oi), 'SizeData')
                            try
                                set(objs(oi), 'SizeData', ms.^2);
                                n = n + 1;
                            catch
                            end
                        end
                    end
                end
            end

            toast(sprintf('已设置标记大小 %.2g，共修改 %d 个对象', ms, n));
        end
        function interactiveInsetFromGUI()
            figs = targetFigs();
            if isempty(figs)
                warndlg('没有找到可用的 Fig 图窗！请先绘制一张图。', '局部放大');
                toast('没有找到可用的 Fig 图窗');
                return;
            end

            if numel(figs) == 1
                f = figs(1);
            else
                figNames = cell(numel(figs), 1);
                for ii = 1:numel(figs)
                    try figNum = get(figs(ii), 'Number'); catch, figNum = ii; end
                    figName = get(figs(ii), 'Name');
                    if isempty(figName)
                        figNames{ii} = sprintf('Figure %d', figNum);
                    else
                        figNames{ii} = sprintf('Figure %d - %s', figNum, figName);
                    end
                end
                [idx, ok] = listdlg('PromptString', '请选择要添加局部放大的 Fig 图窗：', ...
                    'SelectionMode', 'single', 'ListString', figNames, 'ListSize', [320, 180]);
                if ~ok
                    toast('已取消局部放大');
                    return;
                end
                f = figs(idx);
            end

            rememberTargetFigure(f);

            ax = get(f, 'CurrentAxes');
            if isempty(ax) || ~isgraphics(ax, 'axes') || fb_util('isspecialaxes', ax)
                ax = fb_util('mainaxes', f);
            end
            if isempty(ax)
                warndlg('所选 Fig 中没有可用坐标轴！', '局部放大');
                toast('所选 Fig 中没有可用坐标轴');
                return;
            end

            % 局部放大不再使用 ginput，改用目标 Fig 的鼠标回调取点。
            % 这样可以避免 GUI 回调环境导致 ginput 反复被中断。
            try
                if ~isgraphics(f, 'figure')
                    toast('局部放大已取消：目标图窗不存在');
                    return;
                end
                if ~isgraphics(ax, 'axes')
                    toast('局部放大已取消：目标坐标轴不存在');
                    return;
                end

                oldHV = get(f, 'HandleVisibility');
                set(f, 'HandleVisibility', 'on');
                figure(f);
                axes(ax); %#ok<LAXES>
                drawnow;

                toast('局部放大：先在原图中点选放大区域的两个角点，再点选插图放置区域');
                fb_inset('interactive', 'figure', f, 'axes', ax, 'confirm', true);

                if isgraphics(f, 'figure')
                    rememberTargetFigure(f);
                    bringTargetFigureToFront(f);
                end
                toast('局部放大操作结束');

                try set(f, 'HandleVisibility', oldHV); catch, end
            catch ME
                try
                    if exist('oldHV', 'var') && isgraphics(f, 'figure')
                        set(f, 'HandleVisibility', oldHV);
                    end
                catch
                end

                msg = ME.message;
                isCancel = contains(msg, 'ginput') || ...
                    contains(msg, '图窗删除') || ...
                    contains(msg, '删除操作中断') || ...
                    contains(lower(msg), 'interrupted') || ...
                    contains(lower(msg), 'deleted');

                if isCancel
                    toast('已取消局部放大：取点过程中目标图窗被关闭或操作被中断');
                    return;
                else
                    rethrow(ME);
                end
            end
        end

        function out = tern(cond, t, f)
            if cond, out = t; else, out = f; end
        end
        function applyAxesTheme(ax, mode)
            switch lower(mode)
                case 'light'
                    bgc = [1 1 1]; fgc = [0 0 0];
                case 'dark'
                    bgc = [0 0 0]; fgc = [1 1 1];
                otherwise
                    return;
            end
            set(ax, 'Color', bgc, 'XColor', fgc, 'YColor', fgc);
            try set(ax, 'ZColor', fgc); catch, end
            hs = [get(ax,'Title'), get(ax,'XLabel'), get(ax,'YLabel'), get(ax,'ZLabel')];
            for hh = hs(:)'
                try set(hh, 'Color', fgc); catch, end
            end
        end
        % fitAxesContent(ax): 以 xlabel/ylabel 为边界，坐标轴自动缩让，
        % 确保标签在画布内且不盖住坐标轴
        function fitAxesContent(ax)
            set(ax, 'Units', 'normalized');
            ti = get(ax, 'TightInset');
            % 标签所需空间直接作为边距，坐标轴在剩余空间内铺满
            left   = ti(1);
            bottom = ti(2);
            width  = max(0.1, 1 - ti(1) - ti(3));
            height = max(0.1, 1 - ti(2) - ti(4));
            set(ax, 'Position', [left, bottom, width, height]);
        end
        makeButtonGrid(pAxis, agBtns, agCb, 5, 12, 64, 72, 23, 6, 4);

        % ---- Bottom: current figure info bar ----
        uicontrol('Parent', bg, 'Style', 'text', ...
            'String', '', 'Position', [10, 7, 404, 34], ...
            'FontSize', 8, 'Tag', 'InfoBar', ...
            'ForegroundColor', C.label_fg, 'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        % ---- Nested helpers ----
        % applyAxes(): (no-op since toolbar controls removed)
        function applyAxes()
            % 兼容旧版调用：当前版本不再使用底部参数工具条。
        end
        % applyFonts(): (no-op since toolbar controls removed)
        function applyFonts()
            % 兼容旧版调用：当前版本不再使用底部参数工具条。
        end

        % applyDefLabels(): 仅将用户真实输入的内容写入图窗标签
        % 默认标签区旁边的 X/Y/Z/标题 是静态说明文字，不属于输入框内容。
        % 输入框为空时不会修改图窗标签；中英文字体只由“中英字体”按钮处理。
        function applyDefLabels()
            updateAllLabelHints();
            s.xlabel = strtrim(getLabelStr('DefXLabel'));
            s.ylabel = strtrim(getLabelStr('DefYLabel'));
            s.zlabel = strtrim(getLabelStr('DefZLabel'));
            s.title  = strtrim(getLabelStr('DefTitle'));

            if isempty(s.xlabel) && isempty(s.ylabel) && isempty(s.zlabel) && isempty(s.title)
                toast('默认标签为空，未修改图窗标签');
                return;
            end

            nChanged = 0;
            figs = targetFigs();
            for f = figs(:)'
                axs = targetAxes(f);
                for ax = axs(:)'
                    if ~isempty(s.xlabel)
                        set(get(ax, 'XLabel'), 'String', s.xlabel);
                        nChanged = nChanged + 1;
                    end
                    if ~isempty(s.ylabel)
                        set(get(ax, 'YLabel'), 'String', s.ylabel);
                        nChanged = nChanged + 1;
                    end
                    if ~isempty(s.zlabel)
                        set(get(ax, 'ZLabel'), 'String', s.zlabel);
                        nChanged = nChanged + 1;
                    end
                    if ~isempty(s.title)
                        set(get(ax, 'Title'), 'String', s.title);
                        nChanged = nChanged + 1;
                    end
                end
            end
            toast(sprintf('已应用标签，共修改 %d 项', nChanged));
        end

        function v = getStr(tg)
            h = findobj(bg,'Tag',tg); v = iff(isempty(h),'',get(h,'String'));
        end

        % markLabelEdited(src): 保留该函数，兼容旧版回调。
        function markLabelEdited(src)
            set(src, 'ForegroundColor', C.input_fg);
            updateLabelHint(src);
        end

        % focusLabelEdit(tg): 点击灰色提示文字时，将焦点切换到底层输入框。
        function focusLabelEdit(tg)
            h = findobj(bg, 'Tag', tg);
            hh = findobj(bg, 'Tag', [tg '_Hint']);
            if ~isempty(hh), set(hh, 'Visible', 'off'); end
            if ~isempty(h), uicontrol(h); end
        end

        % hideLabelHint(src): 开始输入时隐藏背景提示。
        function hideLabelHint(src)
            tg = get(src, 'Tag');
            hh = findobj(bg, 'Tag', [tg '_Hint']);
            if ~isempty(hh), set(hh, 'Visible', 'off'); end
        end

        % updateLabelHint(src): 输入框为空时显示背景提示，非空时隐藏。
        function updateLabelHint(src)
            tg = get(src, 'Tag');
            hh = findobj(bg, 'Tag', [tg '_Hint']);
            if isempty(hh), return; end
            if isempty(strtrim(get(src, 'String')))
                set(hh, 'Visible', 'on');
            else
                set(hh, 'Visible', 'off');
            end
        end

        % updateAllLabelHints(): 批量刷新默认标签区的背景提示显示状态。
        function updateAllLabelHints()
            tags = {'DefXLabel','DefYLabel','DefZLabel','DefTitle'};
            for ii = 1:numel(tags)
                h = findobj(bg, 'Tag', tags{ii});
                if ~isempty(h), updateLabelHint(h); end
            end
        end

        % getLabelStr(tg): 获取用户真实输入的标签。
        % 背景提示文字不是 edit 的 String，所以这里不会读到“X轴标签”等提示。
        function v = getLabelStr(tg)
            h = findobj(bg,'Tag',tg);
            if isempty(h)
                v = '';
                return;
            end
            v = strtrim(get(h, 'String'));
        end

        % getDirty(tg): 检查输入框是否被用户编辑过
        function d = getDirty(tg)
            h = findobj(bg,'Tag',tg);
            if isempty(h)
                d = false;
            else
                try
                    ud = get(h, 'UserData');
                    if isstruct(ud), d = ud.dirty; else, d = logical(ud); end
                catch
                    d = false;
                end
            end
        end
        function v = getPop(tg)
            h = findobj(bg,'Tag',tg);
            if isempty(h), v=''; else s=get(h,'String'); v=s{get(h,'Value')}; end
        end
        function v = getNum(tg, dft)
            h = findobj(bg,'Tag',tg);
            if isempty(h), v=dft; else v=str2double(get(h,'String'));
                if isnan(v), v=dft; end
            end
        end
    end

%% ============ 选项卡 3：图片导出 (Export) =================================
% 功能：选择导出格式(Png/Jpg/Tiff/Eps/Pdf/Emf)、设置分辨率 DPI、指定保存路径和文件名
% 布局：格式按钮 → DPI 滑块 → 保存路径 → 文件名 → 导出按钮 → 状态栏
    function buildExportTab(tg, C)
        tab = uitab('Parent', tg, 'Title', '  导出  ');
        bg = uipanel('Parent', tab, 'Units', 'normalized', ...
            'Position', [0 0 1 1], 'BackgroundColor', C.panel_bg, ...
            'BorderType', 'none');

        currentFormat = 'png';
        fmtNames  = {'Png','Jpg','Tiff','Eps','Pdf','Emf'};
        fmtValues = {'png','jpg','tiff','eps','pdf','emf'};
        fmtBtns = gobjects(1, 6);

        % =================================================================
        % 顶部导出说明卡片：填充原来的空白区域，让页面更完整
        % =================================================================
        topCard = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [12, 478, 404, 58], ...
            'BackgroundColor', C.subpanel_bg, ...
            'BorderType', 'line', ...
            'HighlightColor', C.border, ...
            'ShadowColor', C.border);

        uicontrol('Parent', topCard, 'Style', 'text', ...
            'String', '图片导出', ...
            'Position', [12, 30, 110, 22], ...
            'FontSize', 12, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, ...
            'BackgroundColor', C.subpanel_bg, ...
            'HorizontalAlignment', 'left');

        uicontrol('Parent', topCard, 'Style', 'text', ...
            'String', '选择格式、分辨率、保存路径和文件名后，一键导出当前 Fig 图窗。', ...
            'Position', [12, 9, 370, 18], ...
            'FontSize', 8.5, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.subpanel_bg, ...
            'HorizontalAlignment', 'left');

        % =================================================================
        % 导出格式区
        % =================================================================
        fmtCard = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [12, 374, 404, 92], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', ...
            'HighlightColor', C.border, ...
            'ShadowColor', C.border);

        uicontrol('Parent', fmtCard, 'Style', 'text', ...
            'String', '导出格式', ...
            'Position', [12, 63, 90, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        for k = 1:6
            col = mod(k-1, 3);
            row = floor((k-1)/3);
            fmtBtns(k) = uicontrol('Parent', fmtCard, 'Style', 'pushbutton', ...
                'String', fmtNames{k}, ...
                'Position', [12 + col*128, 34 - row*30, 116, 28], ...
                'FontSize', 10.5, 'FontWeight', 'bold', ...
                'BackgroundColor', iff(k==1, C.btn_blue, C.subpanel_bg), ...
                'ForegroundColor', iff(k==1, C.btn_fg, C.label_fg), ...
                'Callback', onSelect(@() selectFmt(k)));
        end

        function selectFmt(k)
            currentFormat = fmtValues{k};
            for j = 1:6
                if j == k
                    set(fmtBtns(j), 'BackgroundColor', C.btn_blue, ...
                        'ForegroundColor', C.btn_fg);
                else
                    set(fmtBtns(j), 'BackgroundColor', C.subpanel_bg, ...
                        'ForegroundColor', C.label_fg);
                end
            end
            updateFormatTip();
        end

        % =================================================================
        % 参数设置区：分辨率、路径、文件名
        % =================================================================
        setCard = uipanel('Parent', bg, 'Units', 'pixels', ...
            'Position', [12, 160, 404, 202], ...
            'BackgroundColor', C.panel_bg, ...
            'BorderType', 'line', ...
            'HighlightColor', C.border, ...
            'ShadowColor', C.border);

        uicontrol('Parent', setCard, 'Style', 'text', ...
            'String', '导出参数', ...
            'Position', [12, 172, 90, 20], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'ForegroundColor', C.title_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        hFmtTip = uicontrol('Parent', setCard, 'Style', 'text', ...
            'String', '当前格式：PNG，适合常规位图导出。', ...
            'Position', [118, 172, 260, 18], ...
            'FontSize', 8.5, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        uicontrol('Parent', setCard, 'Style', 'text', ...
            'String', '分辨率 (DPI)', ...
            'Position', [12, 138, 90, 18], ...
            'FontSize', 9, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        hDpiSlider = uicontrol('Parent', setCard, 'Style', 'slider', ...
            'Min', 72, 'Max', 1200, 'Value', 300, ...
            'Position', [108, 138, 220, 20], ...
            'BackgroundColor', [0.85 0.86 0.88], ...
            'Callback', @(s,~) onDpiSlide(s));

        hDpiVal = uicontrol('Parent', setCard, 'Style', 'edit', ...
            'String', '300', ...
            'Position', [338, 136, 48, 24], ...
            'FontSize', 10, 'FontWeight', 'bold', ...
            'BackgroundColor', C.input_bg, ...
            'ForegroundColor', C.input_fg, ...
            'Callback', @(s,~) onDpiEdit());

        % 常用 DPI 快捷按钮
         uicontrol('Parent', setCard, 'Style', 'pushbutton', ...
            'String', '300', ...
            'Position', [108, 108, 64, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.subpanel_bg, ...
            'ForegroundColor', C.label_fg, ...
            'Callback', on(@() quickDpi(300)));

        uicontrol('Parent', setCard, 'Style', 'pushbutton', ...
            'String', '600', ...
            'Position', [178, 108, 64, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.subpanel_bg, ...
            'ForegroundColor', C.label_fg, ...
            'Callback', on(@() quickDpi(600)));

        uicontrol('Parent', setCard, 'Style', 'pushbutton', ...
            'String', '900', ...
            'Position', [248, 108, 64, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.subpanel_bg, ...
            'ForegroundColor', C.label_fg, ...
            'Callback', on(@() quickDpi(900)));

        uicontrol('Parent', setCard, 'Style', 'pushbutton', ...
            'String', '1200', ...
            'Position', [318, 108, 64, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.subpanel_bg, ...
            'ForegroundColor', C.label_fg, ...
            'Callback', on(@() quickDpi(1200)));

        uicontrol('Parent', setCard, 'Style', 'text', ...
            'String', '保存路径', ...
            'Position', [12, 75, 70, 18], ...
            'FontSize', 9, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        hPath = uicontrol('Parent', setCard, 'Style', 'edit', ...
            'String', defaultExportPath(), ...
            'Position', [82, 72, 246, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.input_bg, ...
            'ForegroundColor', C.input_fg, ...
            'HorizontalAlignment', 'left', ...
            'Tag', 'ExportPath');

        uicontrol('Parent', setCard, 'Style', 'pushbutton', ...
            'String', '浏览', ...
            'Position', [338, 72, 48, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.btn_gray, ...
            'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() browsePath()));

        uicontrol('Parent', setCard, 'Style', 'text', ...
            'String', '文件名', ...
            'Position', [12, 34, 70, 18], ...
            'FontSize', 9, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left');

        hFName = uicontrol('Parent', setCard, 'Style', 'edit', ...
            'String', 'figure_export', ...
            'Position', [82, 30, 304, 24], ...
            'FontSize', 9, ...
            'BackgroundColor', C.input_bg, ...
            'ForegroundColor', C.input_fg, ...
            'HorizontalAlignment', 'left', ...
            'Tag', 'ExportFileName');

        % =================================================================
        % 底部执行区
        % =================================================================
        uicontrol('Parent', bg, 'Style', 'pushbutton', ...
            'String', '导 出 图 片', ...
            'Position', [12, 92, 404, 48], ...
            'FontSize', 15, 'FontWeight', 'bold', ...
            'BackgroundColor', C.btn_orange, ...
            'ForegroundColor', C.btn_fg, ...
            'Callback', on(@() doExport()));

        uicontrol('Parent', bg, 'Style', 'text', ...
            'String', '就绪：将导出当前活动 Fig 图窗。', ...
            'Position', [12, 62, 404, 20], ...
            'FontSize', 9, ...
            'ForegroundColor', C.label_fg, ...
            'BackgroundColor', C.panel_bg, ...
            'HorizontalAlignment', 'left', ...
            'Tag', 'StatusBar');

        function updateFormatTip()
            switch currentFormat
                case 'png'
                    txt = '当前格式：PNG，适合常规位图导出。';
                case 'jpg'
                    txt = '当前格式：JPG，适合体积较小的预览图。';
                case 'tiff'
                    txt = '当前格式：TIFF，适合高质量论文图片。';
                case 'eps'
                    txt = '当前格式：EPS，适合矢量图和 LaTeX 排版。';
                case 'pdf'
                    txt = '当前格式：PDF，适合矢量导出和投稿排版。';
                case 'emf'
                    txt = '当前格式：EMF，适合 Word/PPT 矢量插图。';
                otherwise
                    txt = ['当前格式：' upper(currentFormat)];
            end
            if isgraphics(hFmtTip)
                set(hFmtTip, 'String', txt);
            end
        end

        function quickDpi(v)
            set(hDpiSlider, 'Value', v);
            set(hDpiVal, 'String', num2str(v));
        end

        function onDpiSlide(s)
            try
                set(hDpiVal, 'String', num2str(round(get(s, 'Value'))));
            catch
            end
        end

        function onDpiEdit()
            v = str2double(get(hDpiVal, 'String'));
            if ~isnan(v) && v >= 72 && v <= 1200
                set(hDpiSlider, 'Value', v);
            else
                set(hDpiVal, 'String', num2str(round(get(hDpiSlider, 'Value'))));
            end
        end

        function p = defaultExportPath()
            p = getenv('USERPROFILE');
        
            if isempty(p)
                p = getenv('HOME');
            end
        
            if isempty(p) || ~exist(p, 'dir')
                error('未找到用户目录，无法定位桌面。');
            end
        
            p = fullfile(p, 'Desktop');
        
            if ~exist(p, 'dir')
                error('未找到桌面文件夹：%s', p);
            end
        end

        function browsePath()
            d = uigetdir(get(hPath, 'String'), '选择保存路径');
            if d ~= 0
                set(hPath, 'String', d);
            end
        end

        function doExport()
            hSt = findobj(bg, 'Tag', 'StatusBar');
            set(hSt, 'String', '正在导出...');
            drawnow;

            dpi   = round(get(hDpiSlider, 'Value'));
            fname = strtrim(get(hFName, 'String'));
            fpath = strtrim(get(hPath, 'String'));

            if isempty(fname)
                fname = 'figure_export';
                set(hFName, 'String', fname);
            end

            try
                fb_export('format', currentFormat, 'dpi', dpi, ...
                    'filename', fname, 'path', fpath);
                set(hSt, 'String', ['导出成功: ' fullfile(fpath, [fname '.' currentFormat])]);
            catch ME
                set(hSt, 'String', ['导出失败: ' ME.message]);
            end
        end
    end
end

function P = initFigSProjectPath(showWarn)
%INITFIGSPROJECTPATH 初始化 FigS 项目路径与 templates 路径
% 性能优化版：首次搜索后缓存路径，避免每次按钮回调都扫描 MATLAB path 并 rehash。

    persistent cachedP didRehash

    if nargin < 1
        showWarn = false;
    end

    if ~isempty(cachedP) && isstruct(cachedP)
        P = cachedP;
        if showWarn && (isempty(P.templateDir) || ~exist(P.templateDir, 'dir'))
            warning('FigS:missingTemplates', '未找到 templates 文件夹。请确认 templates 与 FigS.p 位于同一项目目录下，或已加入 MATLAB 路径。');
        end
        return;
    end

    requiredFiles = {'preset_styles.m', 'color_schemes.m', 'user_styles.m', 'common_functions.m'};
    [rootDir, templateDir] = findFigSTemplateDir(requiredFiles);

    if isempty(rootDir) || ~exist(rootDir, 'dir')
        rootDir = pwd;
    end

    pathChanged = false;
    if exist(rootDir, 'dir') && ~figSPathContains(rootDir)
        addpath(rootDir, '-begin');
        pathChanged = true;
    end

    if ~isempty(templateDir) && exist(templateDir, 'dir')
        if ~figSPathContains(templateDir)
            addpath(templateDir, '-begin');
            pathChanged = true;
        end
    elseif showWarn
        warning('FigS:missingTemplates', '未找到 templates 文件夹。请确认 templates 与 FigS.p 位于同一项目目录下，或已加入 MATLAB 路径。');
    end

    % rehash 很慢，只在首次路径初始化时执行一次。
    if pathChanged && (isempty(didRehash) || ~didRehash)
        try rehash; catch, end
        didRehash = true;
    end

    P = struct();
    P.rootDir = rootDir;
    P.templateDir = templateDir;
    cachedP = P;
end

function tf = figSPathContains(folder)
%FIGSPATHCONTAINS 精确判断目录是否已在 MATLAB path 中。

    tf = false;
    try
        entries = strsplit(path, pathsep);
        if ispc
            tf = any(strcmpi(entries, folder));
        else
            tf = any(strcmp(entries, folder));
        end
    catch
    end
end

function [rootDir, templateDir] = findFigSTemplateDir(requiredFiles)
%FINDFIGSTEMPLATEDIR 在多个可能位置搜索 templates 文件夹。

    rootDir = '';
    templateDir = '';
    candidates = {};

    % 1) 当前调用栈位置。pcode 后 dbstack 通常仍能给出所在路径。
    try
        st = dbstack('-completenames');
        for ii = 1:numel(st)
            if isfield(st(ii), 'file') && ~isempty(st(ii).file)
                candidates{end+1} = fileparts(st(ii).file); %#ok<AGROW>
            end
        end
    catch
    end

    % 2) 入口文件与公共工具位置。
    names = {'FigS', 'fb_util', 'fb_apply', 'fb_color'};
    for ii = 1:numel(names)
        try
            f = which(names{ii});
            if ~isempty(f)
                candidates{end+1} = fileparts(f); %#ok<AGROW>
            end
        catch
        end
    end

    % 3) 如果模板函数本身已经能被找到，直接反推 templates 目录。
    for ii = 1:numel(requiredFiles)
        [~, nm] = fileparts(requiredFiles{ii});
        try
            f = which(nm);
            if ~isempty(f)
                candidates{end+1} = fileparts(f); %#ok<AGROW>
            end
        catch
        end
    end

    % 4) 当前目录和 MATLAB 搜索路径。
    candidates{end+1} = pwd;
    try
        pList = strsplit(path, pathsep);
        candidates = [candidates, pList]; %#ok<AGROW>
    catch
    end

    % 去空、去重。
    candidates = candidates(~cellfun('isempty', candidates));
    candidates = unique(candidates, 'stable');

    % 对每个候选目录，向上最多查 5 层，寻找 templates。
    for ii = 1:numel(candidates)
        base = candidates{ii};
        if ~exist(base, 'dir'), continue; end

        cur = base;
        for jj = 1:6
            % 情况 A：当前目录本身就是 templates。
            if isTemplatesDir(cur, requiredFiles)
                templateDir = cur;
                rootDir = fileparts(cur);
                return;
            end

            % 情况 B：当前目录下有 templates。
            tdir = fullfile(cur, 'templates');
            if isTemplatesDir(tdir, requiredFiles)
                templateDir = tdir;
                rootDir = cur;
                return;
            end

            parent = fileparts(cur);
            if isempty(parent) || strcmp(parent, cur)
                break;
            end
            cur = parent;
        end
    end

    % 最后兜底：用 FigS 所在目录。
    try
        f = which('FigS');
        if ~isempty(f)
            rootDir = fileparts(f);
            templateDir = fullfile(rootDir, 'templates');
        end
    catch
    end
end

function tf = isTemplatesDir(tdir, requiredFiles)
%ISTEMPLATESDIR 判断目录是否像一个有效的 templates 文件夹。

    tf = false;
    if isempty(tdir) || ~exist(tdir, 'dir')
        return;
    end

    hit = 0;
    for kk = 1:numel(requiredFiles)
        if exist(fullfile(tdir, requiredFiles{kk}), 'file') == 2
            hit = hit + 1;
        end
    end

    tf = hit == numel(requiredFiles);
end

function varargout = callTemplateFunction(funcName, varargin)
%CALLTYPEMPLATEFUNCTION 调用 templates 文件夹中的模板函数。
% 这样可避免加密后模板路径丢失，也能减少同名函数冲突。

    initFigSProjectPath(false);

    try
        clear(funcName);
    catch
    end

    if exist(funcName, 'file') ~= 2 && exist(funcName, 'file') ~= 6
        P = initFigSProjectPath(true);
        error('未找到模板函数 %s。当前识别的 templates 路径为：%s', funcName, P.templateDir);
    end

    fh = str2func(funcName);
    [varargout{1:nargout}] = fh(varargin{:});
end

%% ==================== UI 控件工厂函数 =====================================
% label(): 创建文本标签控件，自动应用配色和字体样式
function label(parent, C, txt, pos, fs, bold)
    if nargin < 6, bold = false; end
    if nargin < 5, fs = 9; end
    if bold, fw = 'bold'; else, fw = 'normal'; end
    uicontrol('Parent', parent, 'Style', 'text', 'String', txt, ...
        'Position', pos, 'FontSize', fs, 'FontWeight', fw, ...
        'ForegroundColor', C.title_fg, 'BackgroundColor', C.panel_bg, ...
        'HorizontalAlignment', 'left');
end

% listbox(): 创建列表框控件，白底深色文字，默认选中第一项
function h = listbox(parent, C, items, pos)
    h = uicontrol('Parent', parent, 'Style', 'listbox', 'String', items, ...
        'Position', pos, 'FontSize', 9, 'Value', 1, ...
        'BackgroundColor', C.input_bg, 'ForegroundColor', C.input_fg);
end

% put(): 通用控件工厂，支持 'text'/'edit'/'popup'/'btn' 四种类型，统一配色
function put(parent, C, style, content, pos, tag, val)
    switch style
        case 'text'
            uicontrol('Parent', parent, 'Style', 'text', ...
                'String', content, 'Position', pos, 'FontSize', 9, ...
                'ForegroundColor', C.label_fg, ...
                'BackgroundColor', C.subpanel_bg, ...
                'HorizontalAlignment', 'left');
        case 'edit'
            uicontrol('Parent', parent, 'Style', 'edit', ...
                'String', content, 'Position', pos, 'FontSize', 9, ...
                'Tag', tag, 'BackgroundColor', C.input_bg, ...
                'ForegroundColor', C.input_fg);
        case 'popup'
            if nargin < 7, val = 1; end
            uicontrol('Parent', parent, 'Style', 'popupmenu', ...
                'String', content, 'Value', val, 'Position', pos, ...
                'FontSize', 9, 'Tag', tag, ...
                'BackgroundColor', C.input_bg, ...
                'ForegroundColor', C.input_fg);
    end
end
