function fb_inset(mode, varargin)
%FB_INSET 局部放大插图函数（GUI 兼容增强版）。
%
% 用法：
%   fb_inset()
%   fb_inset('interactive')
%   fb_inset('auto')
%   fb_inset('rect', [x1 x2 y1 y2], 'pos', [x1 x2 y1 y2])
%   fb_inset('rect', zoomArea, 'pos', insetPos, 'figure', f, 'axes', ax)
%   fb_inset('magnify', factor)
%
% 说明：
%   1) interactive 模式不再使用 ginput，而是使用目标 Figure 的鼠标回调取点；
%      这样更适合从 FigS GUI 的按钮回调中启动，避免 ginput 被 GUI 回调中断。
%   2) zoomArea 和 insetPos 均使用源坐标轴的数据坐标 [x1 x2 y1 y2]。
%   3) 文件内部包含必要的 Figure/Axes 筛选逻辑，不强依赖 fb_util。

if nargin == 0 || isempty(mode)
    mode = 'interactive';
end
if isstring(mode), mode = char(mode); end

switch lower(mode)
    case {'interactive', 'gui'}
        opts = parseOptions(varargin{:});
        interactiveInset(opts);

    case 'auto'
        opts = parseOptions(varargin{:});
        autoInset(opts);

    case 'rect'
        if numel(varargin) < 3 || ~isnumeric(varargin{1}) || ...
                ~(ischar(varargin{2}) || isstring(varargin{2})) || ...
                ~strcmpi(varargin{2}, 'pos') || ~isnumeric(varargin{3})
            error('fb_inset:rect', '用法：fb_inset(''rect'', zoomArea, ''pos'', insetPos)');
        end
        zoomArea = varargin{1};
        insetPos = varargin{3};
        opts = parseOptions(varargin{4:end});
        f = getTargetFigure(opts);
        if isempty(f), return; end
        ax = getTargetAxes(f, opts);
        if isempty(ax), return; end
        addInsetToAxes(f, ax, zoomArea, insetPos, opts);

    case 'magnify'
        if isempty(varargin)
            factor = 2;
            opts = struct('figure', [], 'axes', [], 'confirm', true);
        else
            factor = varargin{1};
            opts = parseOptions(varargin{2:end});
        end
        magnifyInset(factor, opts);

    otherwise
        error('fb_inset:unknownMode', '未知模式：%s', mode);
end
end

function opts = parseOptions(varargin)
opts.figure  = [];
opts.axes    = [];
opts.confirm = true;
opts.color   = [0.82 0.18 0.18];
opts.lineWidth = 1.2;
opts.blocking = true;     % interactive 模式默认阻塞，直到完成/取消

k = 1;
while k <= numel(varargin)
    key = varargin{k};
    if ~(ischar(key) || isstring(key)) || k == numel(varargin)
        k = k + 1;
        continue;
    end
    key = lower(char(key));
    val = varargin{k+1};
    switch key
        case {'figure','fig','parentfigure'}
            opts.figure = val;
        case {'axes','ax','sourceaxes'}
            opts.axes = val;
        case 'confirm'
            opts.confirm = logical(val);
        case 'color'
            opts.color = val;
        case 'linewidth'
            opts.lineWidth = val;
        case {'blocking','wait'}
            opts.blocking = logical(val);
    end
    k = k + 2;
end
end

function interactiveInset(opts)
f = getTargetFigure(opts);
if isempty(f), return; end
ax = getTargetAxes(f, opts);
if isempty(ax), return; end

% 仅支持常规二维坐标轴。三维图可以复制对象，但交互框选仍按 X-Y 平面处理。
try
    oldFigCB  = get(f, 'WindowButtonDownFcn');
    oldKeyCB  = get(f, 'KeyPressFcn');
    oldClose  = get(f, 'CloseRequestFcn');
    oldPtr    = get(f, 'Pointer');
    oldTitle  = get(get(ax, 'Title'), 'String');
catch ME
    warning('fb_inset:initFailed', '局部放大初始化失败：%s', ME.message);
    return;
end

pts = zeros(0, 2);
hTemp = gobjects(0);
finished = false;
cancelled = false;

try
    figure(f);
    axes(ax); %#ok<LAXES>
    set(f, 'Pointer', 'crosshair');
    title(ax, '局部放大：点击 2 点选择放大区域，随后点击 2 点选择插图位置；按 Esc 取消', ...
        'FontWeight', 'normal');

    % 使用 WindowButtonDownFcn 取点，比 ginput 更适合从 GUI 回调启动。
    set(f, 'WindowButtonDownFcn', @onMouseDown);
    set(f, 'KeyPressFcn', @onKeyPress);
    set(f, 'CloseRequestFcn', @onCloseRequest);
    drawnow;

    if opts.blocking
        uiwait(f);
    end
catch ME
    cleanupCallbacks();
    restoreTitle(ax, oldTitle);
    if isgraphics(hTemp), delete(hTemp); end
    rethrow(ME);
end

    function onMouseDown(~, ~)
        if ~isgraphics(f, 'figure') || ~isgraphics(ax, 'axes')
            cancelInset();
            return;
        end

        try
            sel = get(f, 'SelectionType');
        catch
            sel = 'normal';
        end
        % 右键 / 中键取消
        if any(strcmpi(sel, {'alt', 'extend'}))
            cancelInset();
            return;
        end

        [x, y, ok] = readPointFromAxes(ax);
        if ~ok
            return;
        end
        pts(end+1, :) = [x, y]; %#ok<AGROW>

        switch size(pts, 1)
            case 1
                title(ax, '第 1 步：再点击一个点，完成放大区域', 'FontWeight', 'normal');

            case 2
                zoomArea = normalizeRect([pts(1,1), pts(2,1), pts(1,2), pts(2,2)]);
                if isgraphics(hTemp), delete(hTemp); end
                hTemp = rectangle(ax, 'Position', [zoomArea(1), zoomArea(3), ...
                    zoomArea(2)-zoomArea(1), zoomArea(4)-zoomArea(3)], ...
                    'EdgeColor', opts.color, 'LineStyle', '--', 'LineWidth', 1.1, ...
                    'Tag', 'FBV2_TempInsetRect');
                title(ax, '第 2 步：点击 2 点选择局部放大图的放置位置', 'FontWeight', 'normal');

            case 3
                title(ax, '第 2 步：再点击一个点，完成插图位置', 'FontWeight', 'normal');

            otherwise
                zoomArea = normalizeRect([pts(1,1), pts(2,1), pts(1,2), pts(2,2)]);
                insetPos = normalizeRect([pts(3,1), pts(4,1), pts(3,2), pts(4,2)]);
                if isgraphics(hTemp), delete(hTemp); end
                try
                    addInsetToAxes(f, ax, zoomArea, insetPos, opts);
                catch ME2
                    cleanupCallbacks();
                    restoreTitle(ax, oldTitle);
                    if opts.blocking && isgraphics(f, 'figure')
                        try uiresume(f); catch, end
                    end
                    rethrow(ME2);
                end
                finishInset();
        end
    end

    function onKeyPress(~, evt)
        try
            if isfield(evt, 'Key') && strcmpi(evt.Key, 'escape')
                cancelInset();
            end
        catch
        end
    end

    function onCloseRequest(src, evt) %#ok<INUSD>
        cleanupCallbacks();
        try
            if isa(oldClose, 'function_handle')
                oldClose(src, evt);
            elseif ischar(oldClose) || isstring(oldClose)
                eval(char(oldClose));
            else
                delete(src);
            end
        catch
            try delete(src); catch, end
        end
        if opts.blocking
            try uiresume(f); catch, end
        end
    end

    function finishInset()
        finished = true;
        cleanupCallbacks();
        restoreTitle(ax, oldTitle);
        if opts.blocking && isgraphics(f, 'figure')
            try uiresume(f); catch, end
        end
    end

    function cancelInset()
        cancelled = true;
        cleanupCallbacks();
        restoreTitle(ax, oldTitle);
        if isgraphics(hTemp), delete(hTemp); end
        fprintf('局部放大已取消。\n');
        if opts.blocking && isgraphics(f, 'figure')
            try uiresume(f); catch, end
        end
    end

    function cleanupCallbacks()
        if ~isgraphics(f, 'figure'), return; end
        try set(f, 'WindowButtonDownFcn', oldFigCB); catch, end
        try set(f, 'KeyPressFcn', oldKeyCB); catch, end
        try set(f, 'CloseRequestFcn', oldClose); catch, end
        try set(f, 'Pointer', oldPtr); catch, end
    end

% 阻塞返回后兜底恢复，防止异常情况下回调未恢复。
if finished || cancelled || opts.blocking
    cleanupCallbacks();
    restoreTitle(ax, oldTitle);
end
end

function [x, y, ok] = readPointFromAxes(ax)
ok = false; x = NaN; y = NaN;
try
    cp = get(ax, 'CurrentPoint');
    x = cp(1, 1);
    y = cp(1, 2);
    if ~isfinite(x) || ~isfinite(y), return; end

    xl = get(ax, 'XLim');
    yl = get(ax, 'YLim');
    xmin = min(xl); xmax = max(xl);
    ymin = min(yl); ymax = max(yl);

    % 允许边界外少量点，便于用户把插图放在坐标轴附近。
    padx = 0.10 * max(eps, xmax - xmin);
    pady = 0.10 * max(eps, ymax - ymin);
    if x < xmin-padx || x > xmax+padx || y < ymin-pady || y > ymax+pady
        return;
    end
    ok = true;
catch
end
end

function autoInset(opts)
f = getTargetFigure(opts);
if isempty(f), return; end
ax = getTargetAxes(f, opts);
if isempty(ax), return; end

xl = get(ax, 'XLim');
yl = get(ax, 'YLim');
zoomArea = [xl(1)+diff(xl)*0.375, xl(1)+diff(xl)*0.625, ...
            yl(1)+diff(yl)*0.375, yl(1)+diff(yl)*0.625];
insetPos = [xl(1)+diff(xl)*0.66,  xl(1)+diff(xl)*0.96, ...
            yl(1)+diff(yl)*0.66,  yl(1)+diff(yl)*0.96];
addInsetToAxes(f, ax, zoomArea, insetPos, opts);
end

function f = getTargetFigure(opts)
f = [];
if isfield(opts, 'figure') && ~isempty(opts.figure) && isgraphics(opts.figure, 'figure')
    f = opts.figure;
elseif isfield(opts, 'axes') && ~isempty(opts.axes) && isgraphics(opts.axes, 'axes')
    f = ancestor(opts.axes, 'figure');
else
    cf = get(0, 'CurrentFigure');
    if ~isempty(cf) && isgraphics(cf, 'figure') && ~isGuiFigureLocal(cf)
        f = cf;
    else
        figs = targetFiguresLocal();
        if ~isempty(figs), f = figs(1); end
    end
end
if isempty(f)
    warndlg('没有找到可用的 Fig 图窗！', '局部放大');
end
end

function ax = getTargetAxes(f, opts)
ax = [];
if isfield(opts, 'axes') && ~isempty(opts.axes) && isgraphics(opts.axes, 'axes') && ...
        ~isSpecialAxesLocal(opts.axes)
    ax = opts.axes;
    return;
end
curAx = [];
try curAx = get(f, 'CurrentAxes'); catch, end
if ~isempty(curAx) && isgraphics(curAx, 'axes') && ~isSpecialAxesLocal(curAx)
    ax = curAx;
    return;
end
ax = mainAxesLocal(f);
if isempty(ax)
    warndlg('当前图窗中没有可用的主坐标轴！', '局部放大');
end
end

function addInsetToAxes(f, ax, zoomArea, insetPos, opts)
zoomArea = normalizeRect(zoomArea);
insetPos = normalizeRect(insetPos);
validateRect(zoomArea, 'zoomArea');
validateRect(insetPos, 'insetPos');

oldUnits = get(ax, 'Units');
set(ax, 'Units', 'normalized');
axPos = get(ax, 'Position');
set(ax, 'Units', oldUnits);

xl = get(ax, 'XLim');
yl = get(ax, 'YLim');
zax = sort(dataToNormX(ax, axPos, zoomArea(1:2), xl));
zay = sort(dataToNormY(ax, axPos, zoomArea(3:4), yl));
ipx = sort(dataToNormX(ax, axPos, insetPos(1:2), xl));
ipy = sort(dataToNormY(ax, axPos, insetPos(3:4), yl));

% 限制 annotation/axes 的 normalized 坐标，避免点击过界导致创建失败。
zax = clamp01(zax); zay = clamp01(zay); ipx = clamp01(ipx); ipy = clamp01(ipy);
if abs(diff(ipx)) < 0.02 || abs(diff(ipy)) < 0.02
    error('fb_inset:smallInset', '局部放大图放置区域过小，请重新选择。');
end

hRect = annotation(f, 'rectangle', [zax(1), zay(1), zax(2)-zax(1), zay(2)-zay(1)], ...
    'Color', opts.color, 'LineWidth', opts.lineWidth, 'LineStyle', '-', ...
    'Tag', 'FBV2_InsetAnnotation');

hLines = gobjects(2, 1);
lx = [zax(1), ipx(1); zax(2), ipx(2)];
ly = [zay(2), ipy(2); zay(1), ipy(1)];
for ii = 1:2
    hLines(ii) = annotation(f, 'line', lx(ii,:), ly(ii,:), ...
        'Color', opts.color, 'LineWidth', max(0.6, opts.lineWidth*0.7), ...
        'LineStyle', ':', 'Tag', 'FBV2_InsetAnnotation');
end

insetAx = axes('Parent', f, 'Units', 'normalized', ...
    'Position', [ipx(1), ipy(1), ipx(2)-ipx(1), ipy(2)-ipy(1)], ...
    'Tag', 'FBV2_InsetAxes');

copyDataObjects(ax, insetAx);
setInsetStyle(ax, insetAx, zoomArea);

try uistack(insetAx, 'top'); catch, end
drawnow;

if opts.confirm
    choice = questdlg('保留局部放大视图？', '确认', '保留', '取消', '保留');
    if strcmp(choice, '取消')
        safeDelete(insetAx);
        safeDelete(hRect);
        for ii = 1:numel(hLines), safeDelete(hLines(ii)); end
        return;
    end
end
fprintf('局部放大视图已添加。\n');
try uistack(insetAx, 'top'); catch, end
try figure(f); catch, end
end

function copyDataObjects(ax, insetAx)
children = get(ax, 'Children');
keep = false(size(children));
for ii = 1:numel(children)
    try
        tag = safeGetTagLocal(children(ii));
        keep(ii) = isempty(strfind(lower(tag), 'fbv2_tempinsetrect')) && ...
                   isempty(strfind(lower(tag), 'fbv2_inset'));
    catch
        keep(ii) = true;
    end
end
children = children(keep);
try
    copyobj(flipud(children(:)), insetAx);
catch
    copyobj(children, insetAx);
end
end

function setInsetStyle(ax, insetAx, zoomArea)
set(insetAx, 'XLim', zoomArea(1:2), 'YLim', zoomArea(3:4), ...
    'Box', 'on', 'LineWidth', 0.8, ...
    'FontSize', max(6, get(ax, 'FontSize') * 0.70), ...
    'FontName', get(ax, 'FontName'), ...
    'XScale', get(ax, 'XScale'), 'YScale', get(ax, 'YScale'), ...
    'XDir', get(ax, 'XDir'), 'YDir', get(ax, 'YDir'));
try set(insetAx, 'Color', get(ax, 'Color')); catch, end
try set(insetAx, 'XGrid', get(ax, 'XGrid'), 'YGrid', get(ax, 'YGrid')); catch, end
try set(insetAx, 'XMinorGrid', get(ax, 'XMinorGrid'), 'YMinorGrid', get(ax, 'YMinorGrid')); catch, end
try set(insetAx, 'XMinorTick', get(ax, 'XMinorTick'), 'YMinorTick', get(ax, 'YMinorTick')); catch, end
try set(insetAx, 'GridLineStyle', get(ax, 'GridLineStyle')); catch, end
try set(insetAx, 'GridAlpha', get(ax, 'GridAlpha')); catch, end
try set(insetAx, 'TickDir', get(ax, 'TickDir')); catch, end
try set(insetAx, 'Layer', 'top'); catch, end
end

function rect = normalizeRect(rect)
rect = rect(:).';
if numel(rect) == 4
    rect = [min(rect(1), rect(2)), max(rect(1), rect(2)), ...
            min(rect(3), rect(4)), max(rect(3), rect(4))];
elseif numel(rect) >= 4
    rect = [min(rect(1:2)), max(rect(1:2)), min(rect(3:4)), max(rect(3:4))];
else
    error('fb_inset:badRect', '矩形区域必须为 [x1 x2 y1 y2]。');
end
end

function validateRect(rect, name)
if numel(rect) ~= 4 || any(~isfinite(rect))
    error('fb_inset:badRect', '%s 必须为有限数值 [x1 x2 y1 y2]。', name);
end
if rect(1) == rect(2) || rect(3) == rect(4)
    error('fb_inset:zeroRect', '%s 的宽度或高度不能为 0。', name);
end
end

function xn = dataToNormX(ax, axPos, x, xl)
if strcmp(get(ax, 'XScale'), 'log')
    x = log10(x); xl = log10(xl);
end
if strcmp(get(ax, 'XDir'), 'reverse')
    xn = axPos(1) + axPos(3) * (xl(2) - x) / (xl(2) - xl(1));
else
    xn = axPos(1) + axPos(3) * (x - xl(1)) / (xl(2) - xl(1));
end
end

function yn = dataToNormY(ax, axPos, y, yl)
if strcmp(get(ax, 'YScale'), 'log')
    y = log10(y); yl = log10(yl);
end
if strcmp(get(ax, 'YDir'), 'reverse')
    yn = axPos(2) + axPos(4) * (yl(2) - y) / (yl(2) - yl(1));
else
    yn = axPos(2) + axPos(4) * (y - yl(1)) / (yl(2) - yl(1));
end
end

function v = clamp01(v)
v = max(0.001, min(0.999, v));
end

function restoreTitle(ax, oldTitle)
if isgraphics(ax, 'axes')
    try title(ax, oldTitle); catch, end
end
end

function safeDelete(h)
try
    if isgraphics(h), delete(h); end
catch
end
end

function magnifyInset(factor, opts)
if isempty(factor) || ~isnumeric(factor) || factor <= 0
    factor = 2;
end
f = getTargetFigure(opts);
if isempty(f), return; end
ax = getTargetAxes(f, opts);
if isempty(ax), return; end
xl = get(ax, 'XLim'); yl = get(ax, 'YLim');
xc = mean(xl); yc = mean(yl);
xh = diff(xl) / (2*factor); yh = diff(yl) / (2*factor);
xlim(ax, [xc-xh, xc+xh]);
ylim(ax, [yc-yh, yc+yh]);
fprintf('坐标轴已放大 %.2f 倍。\n', factor);
end

%% ==================== Local utility functions ====================
function figs = targetFiguresLocal()
figs = findall(0, 'Type', 'figure');
if isempty(figs), return; end
keep = false(size(figs));
for k = 1:numel(figs)
    keep(k) = isgraphics(figs(k), 'figure') && ~isGuiFigureLocal(figs(k));
end
figs = figs(keep);
try
    nums = arrayfun(@(h) getFigureNumberSafe(h), figs);
    [~, idx] = sort(nums, 'descend');
    figs = figs(idx);
catch
end
end

function tf = isGuiFigureLocal(f)
tf = false;
try
    tag = get(f, 'Tag');
    name = get(f, 'Name');
    tf = strcmpi(tag, 'FBV2_MainFig') || ...
         contains(lower(tag), 'fbv2_main') || ...
         contains(lower(name), 'plot style studio') || ...
         contains(lower(name), 'figure beautifier') || ...
         contains(lower(name), 'function panel');
catch
end
end

function n = getFigureNumberSafe(f)
try
    n = get(f, 'Number');
    if isempty(n), n = -inf; end
catch
    n = -inf;
end
end

function ax = mainAxesLocal(f)
ax = [];
try
    axs = findall(f, 'Type', 'axes');
catch
    return;
end
if isempty(axs), return; end
keep = false(size(axs));
for k = 1:numel(axs)
    keep(k) = isgraphics(axs(k), 'axes') && ~isSpecialAxesLocal(axs(k));
end
axs = axs(keep);
if isempty(axs), return; end
% 优先选择面积最大的坐标轴，通常为主图。
areas = zeros(size(axs));
for k = 1:numel(axs)
    try
        oldUnits = get(axs(k), 'Units');
        set(axs(k), 'Units', 'normalized');
        pos = get(axs(k), 'Position');
        set(axs(k), 'Units', oldUnits);
        areas(k) = pos(3) * pos(4);
    catch
        areas(k) = 0;
    end
end
[~, idx] = max(areas);
ax = axs(idx);
end

function tf = isSpecialAxesLocal(ax)
tf = true;
if ~isgraphics(ax, 'axes'), return; end
try
    tag = lower(safeGetTagLocal(ax));
    tf = contains(tag, 'legend') || contains(tag, 'colorbar') || ...
         contains(tag, 'fbv2_inset') || contains(tag, 'inset') || ...
         contains(tag, 'scribe');
    if tf, return; end
catch
end
try
    cls = lower(class(ax));
    tf = contains(cls, 'legend') || contains(cls, 'colorbar');
catch
    tf = false;
end
end

function tag = safeGetTagLocal(h)
tag = '';
try
    tag = get(h, 'Tag');
    if isstring(tag), tag = char(tag); end
catch
end
end
