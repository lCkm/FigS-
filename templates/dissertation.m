function dissertation(ctx)
% dissertation 适用于学位论文绘图的自适应样式回调
%
% 功能：
%   1. 单图保持较大的论文绘图字号；
%   2. 根据子图行列数自动缩小刻度、坐标标签、标题和图例字号；
%   3. 对图窗中的全部坐标轴生效，而不是仅处理第一个坐标轴；
%   4. 多图时不修改 subplot/tiledlayout 的原始布局。
%
% 如需整体增大或缩小字号，只需修改 manualScale。

%% ==================== 可调参数 ====================
baseTickSize   = 24;       % 单图刻度字号
baseLabelSize  = 26.4;     % 单图横纵坐标标签字号
baseTitleSize  = 26.4;     % 单图标题字号
baseLegendSize = 24;       % 单图图例字号
baseColorbarSize = 22;     % 单图色条刻度字号

minTickSize    = 12;       % 多图时刻度字号下限
minLabelSize   = 13;       % 多图时坐标标签字号下限
minTitleSize   = 13;       % 多图时标题字号下限
minLegendSize  = 11;       % 多图时图例字号下限
minColorbarSize = 11;      % 多图时色条字号下限

columnWeight   = 0.30;     % 每增加一列时的字号缩放权重
rowWeight      = 0.18;     % 每增加一行时的字号缩放权重
manualScale    = 1.00;     % 全局字号缩放系数，可改为0.9或1.1

%% ==================== 获取图窗 ====================
fig = [];
axList = [];

if nargin >= 1 && isstruct(ctx)
    try
        fig = ctx.getFigure();
    catch
    end

    if ~isempty(fig) && isgraphics(fig)
        try
            axList = ctx.getAxes(fig);
        catch
        end
    end
end

if isempty(fig) || ~isgraphics(fig)
    fig = gcf;
end

%% ==================== 获取全部有效坐标轴 ====================
if isempty(axList)
    try
        axList = fb_util('targetaxes', fig);
    catch
    end
end

if isempty(axList)
    axList = findall(fig, 'Type', 'axes');
end

if iscell(axList)
    axList = [axList{:}];
end

axList = filterValidAxes(axList);

if isempty(axList)
    return;
end

%% ==================== 判断多图布局 ====================
[nRows, nCols] = estimateAxesLayout(axList);

% 单图时scale=1；子图越多，字号越小。
layoutScale = 1 / (1 + columnWeight * (nCols - 1) ...
                    + rowWeight * (nRows - 1));
layoutScale = min(1, layoutScale) * manualScale;

% 计算最终字号，并设置合理下限。
tickSize     = max(minTickSize,     baseTickSize     * layoutScale);
labelSize    = max(minLabelSize,    baseLabelSize    * layoutScale);
titleSize    = max(minTitleSize,    baseTitleSize    * layoutScale);
legendSize   = max(minLegendSize,   baseLegendSize   * layoutScale);
colorbarSize = max(minColorbarSize, baseColorbarSize * layoutScale);

%% ==================== 应用于全部坐标轴 ====================
for k = 1:numel(axList)
    ax = axList(k);

    try
        set(ax, ...
            'FontSize', tickSize, ...
            'FontWeight', 'normal');
    catch
    end

    setTextStyleSafe(getPropertySafe(ax, 'XLabel'), labelSize);
    setTextStyleSafe(getPropertySafe(ax, 'YLabel'), labelSize);
    setTextStyleSafe(getPropertySafe(ax, 'ZLabel'), labelSize);
    setTextStyleSafe(getPropertySafe(ax, 'Title'),  titleSize);
end

%% ==================== 图例与色条 ====================
lgd = findall(fig, 'Type', 'legend');
for k = 1:numel(lgd)
    try
        set(lgd(k), ...
            'FontSize', legendSize, ...
            'FontWeight', 'normal', ...
            'EdgeColor', 'none', ...
            'Color', 'none');
    catch
    end
end

cb = findall(fig, 'Type', 'colorbar');
for k = 1:numel(cb)
    try
        set(cb(k), ...
            'FontSize', colorbarSize, ...
            'FontWeight', 'normal');
    catch
    end

    % 色条标签与横纵坐标标签采用相同字号。
    setTextStyleSafe(getPropertySafe(cb(k), 'Label'), labelSize);
end

%% ==================== 单图布局优化 ====================
% 仅在单图时扩展坐标轴；多图时保持subplot/tiledlayout布局不变。
if numel(axList) == 1
    ax = axList(1);
    drawnow;

    try
        set(ax, 'Units', 'normalized');
        set(ax, 'OuterPosition', [0 0 1 1]);

        % 根据标签实际占用空间保留边距，避免大字号被裁切。
        tightInset = get(ax, 'TightInset');
        minInset = [0.02 0.02 0.02 0.02];
        set(ax, 'LooseInset', max(tightInset, minInset));
    catch
    end

    drawnow;
end
end

%% ========================================================================
function axList = filterValidAxes(axList)
% 去除无效、不可见以及旧版MATLAB中由图例/色条伪装的坐标轴。
valid = false(size(axList));

for k = 1:numel(axList)
    ax = axList(k);

    if ~isgraphics(ax)
        continue;
    end

    try
        tag = get(ax, 'Tag');
    catch
        tag = '';
    end

    if any(strcmpi(tag, {'legend', 'Colorbar'}))
        continue;
    end

    try
        visibleState = get(ax, 'Visible');
        if strcmpi(visibleState, 'off')
            continue;
        end
    catch
    end

    valid(k) = true;
end

axList = axList(valid);
end

%% ========================================================================
function [nRows, nCols] = estimateAxesLayout(axList)
% 根据坐标轴中心位置估计subplot/tiledlayout的行列数。
% 对规则和非规则多图布局均比直接使用坐标轴数量更稳健。

nAxes = numel(axList);
if nAxes <= 1
    nRows = 1;
    nCols = 1;
    return;
end

pos = nan(nAxes, 4);

for k = 1:nAxes
    ax = axList(k);

    try
        oldUnits = get(ax, 'Units');
        set(ax, 'Units', 'normalized');
        pos(k, :) = get(ax, 'Position');
        set(ax, 'Units', oldUnits);
    catch
    end
end

pos = pos(all(isfinite(pos), 2), :);

if isempty(pos)
    % 无法读取位置时，采用近似方阵布局。
    nCols = ceil(sqrt(nAxes));
    nRows = ceil(nAxes / nCols);
    return;
end

centerX = pos(:, 1) + pos(:, 3) / 2;
centerY = pos(:, 2) + pos(:, 4) / 2;

medianWidth  = median(pos(:, 3));
medianHeight = median(pos(:, 4));

tolX = max(0.03, 0.25 * medianWidth);
tolY = max(0.03, 0.25 * medianHeight);

nCols = countPositionClusters(centerX, tolX);
nRows = countPositionClusters(centerY, tolY);

nCols = max(1, nCols);
nRows = max(1, nRows);
end

%% ========================================================================
function nClusters = countPositionClusters(values, tolerance)
% 将位置相近的坐标轴归入同一行或同一列。
values = sort(values(:));

if isempty(values)
    nClusters = 1;
    return;
end

nClusters = 1;
clusterCenter = values(1);
clusterCount = 1;

for k = 2:numel(values)
    if abs(values(k) - clusterCenter) > tolerance
        nClusters = nClusters + 1;
        clusterCenter = values(k);
        clusterCount = 1;
    else
        clusterCount = clusterCount + 1;
        clusterCenter = clusterCenter ...
            + (values(k) - clusterCenter) / clusterCount;
    end
end
end

%% ========================================================================
function value = getPropertySafe(obj, propertyName)
value = [];
try
    value = get(obj, propertyName);
catch
end
end

%% ========================================================================
function setTextStyleSafe(textHandle, fontSize)
if isempty(textHandle) || ~isgraphics(textHandle)
    return;
end

try
    set(textHandle, ...
        'FontSize', fontSize, ...
        'FontWeight', 'normal');
catch
end
end
