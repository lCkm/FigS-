function varargout = fb_color(action, varargin)
%FB_COLOR 配色方案管理。
%
%   schemes = fb_color('list')
%   fb_color('apply', schemeName)
%   fb_color('apply', schemeName, target)  % target 为 figure/axes 句柄
%   fb_color('show')
%   rgb = fb_color('rgb', colorName)
%   cmap = fb_color('colormap', schemeName, n)
%   fb_color('custom', color1, color2, ...)
%
% 说明：
%   旧版本主要给 line/bar/scatter 等对象换颜色。对于 imagesc、heatmap、
%   surf、contourf 等依赖 colormap 的图，普通 Color/FaceColor 修改无效。
%   本版本会自动识别坐标轴中是否存在“色图型对象”，若存在，则将所选
%   颜色模板插值为 256 级 colormap 并应用到该坐标轴，colorbar 会同步更新。

persistent colorSchemes
if isempty(colorSchemes)
    tplPath = fullfile(fileparts(mfilename('fullpath')), 'templates');
    if exist(tplPath, 'dir'), addpath(tplPath); end
    try
        colorSchemes = color_schemes();
    catch ME
        error('fb_color:loadFailed', '无法加载 templates/color_schemes.m：%s', ME.message);
    end
end

if nargin == 0 || isempty(action), action = 'list'; end
if isstring(action), action = char(action); end

switch lower(action)
    case 'list'
        varargout{1} = colorSchemes;

    case 'apply'
        if nargin < 2 || isempty(varargin{1})
            schemeName = 'default';
        else
            schemeName = varargin{1};
        end
        target = [];
        if numel(varargin) >= 2
            target = varargin{2};
        end
        applyScheme(schemeName, target);

    case 'reload'
        % 清空 persistent 缓存，重新读取 templates/color_schemes.m
        clear fb_color;
        varargout{1} = fb_color('list');

    case 'show'
        showAllSchemes();

    case 'rgb'
        if nargin < 2, error('fb_color:rgb', '需要颜色名称。'); end
        varargout{1} = getNamedColor(varargin{1});

    case 'colormap'
        if nargin < 2 || isempty(varargin{1})
            schemeName = 'default';
        else
            schemeName = varargin{1};
        end
        if nargin < 3 || isempty(varargin{2})
            n = 256;
        else
            n = varargin{2};
        end
        varargout{1} = schemeToColormap(schemeName, n);

    case 'custom'
        if isempty(varargin), error('fb_color:custom', '至少需要一个 RGB 颜色。'); end
        colors = varargin;
        for k = 1:numel(colors)
            if ~isnumeric(colors{k}) || numel(colors{k}) ~= 3
                error('fb_color:custom', '第 %d 个颜色不是 1×3 RGB 数组。', k);
            end
            colors{k} = normalizeRGB(reshape(colors{k}, 1, 3));
        end
        colorSchemes.custom = colors;
        fprintf('已创建 custom 配色，共 %d 个颜色。\n', numel(colors));

    otherwise
        error('fb_color:unknownAction', '未知动作：%s', action);
end
end

function applyScheme(schemeName, target)
if nargin < 2, target = []; end
S = fb_color('list');
if isstring(schemeName), schemeName = char(schemeName); end
if ~isfield(S, schemeName)
    warning('fb_color:schemeNotFound', '未找到配色 "%s"，使用 default。', schemeName);
    schemeName = 'default';
end

colors = S.(schemeName);
colors = normalizeColorCell(colors);
nColors = numel(colors);
if nColors == 0, return; end

cmap = schemeToColormap(schemeName, 256);

if isempty(target)
    figs = fb_util('targetfigs');
    axs = gobjects(0);
    for f = figs(:)'
        axs = [axs; fb_util('targetaxes', f)]; %#ok<AGROW>
    end
elseif all(isgraphics(target, 'figure'))
    figs = target(:);
    axs = gobjects(0);
    for f = figs(:)'
        axs = [axs; fb_util('targetaxes', f)]; %#ok<AGROW>
    end
elseif all(isgraphics(target, 'axes'))
    axs = target(:);
    figs = figureAncestors(axs);
else
    error('fb_color:badTarget', 'target 必须是有效的 figure 或 axes 句柄。');
end

for f = figs(:)'
    if ~isgraphics(f, 'figure'), continue; end
    % 同步设置 Figure 的默认 ColorOrder，后续新增曲线也会按模板配色。
    try
        set(f, 'DefaultAxesColorOrder', cell2mat(colors(:)));
    catch
    end
end

for ax = axs(:)'
    if ~isgraphics(ax, 'axes'), continue; end

    % 对 imagesc / surf / contourf / 热力图类对象，颜色模板应转为 colormap。
    % 这类图修改对象 Color 属性没有效果，必须修改 axes 的 colormap。
    if axesHasColormapData(ax)
        try
            colormap(ax, cmap);
        catch
            try colormap(cmap); catch, end
        end
        refreshColorbar(ax);
    end

    % 对线图、柱状图、散点图等普通对象，继续按离散颜色逐个应用。
    try set(ax, 'ColorOrder', cell2mat(colors(:))); catch, end
    children = get(ax, 'Children');
    colorIdx = 1;
    for ci = numel(children):-1:1
        ch = children(ci);
        try
            if applyColorToObject(ch, colors{colorIdx})
                colorIdx = mod(colorIdx, nColors) + 1;
            end
        catch
        end
    end
end
if isempty(target)
    fprintf('配色方案 "%s" 已应用。\n', schemeName);
end
end

function figs = figureAncestors(axs)
figs = gobjects(0);
for ax = axs(:)'
    try
        f = ancestor(ax, 'figure');
        if isgraphics(f, 'figure') && ~any(figs == f)
            figs(end+1, 1) = f; %#ok<AGROW>
        end
    catch
    end
end
end

function changed = applyColorToObject(ch, c)
changed = false;
if ~ishandle(ch), return; end
ctype = lower(get(ch, 'Type'));

switch ctype
    case {'line','stair','errorbar'}
        try set(ch, 'Color', c); changed = true; catch, end
        try set(ch, 'MarkerEdgeColor', c); catch, end
        try set(ch, 'MarkerFaceColor', c); catch, end

    case {'bar','histogram'}
        % bar 和 histogram 都主要通过 FaceColor 控制填充色。
        try set(ch, 'FaceColor', c); changed = true; catch, end
        try set(ch, 'EdgeColor', [0.15 0.15 0.15]); catch, end

    case 'scatter'
        % 如果 scatter 使用数值 CData 映射 colormap，则不强行覆盖 CData。
        % 否则作为普通散点对象按模板上色。
        if hasMappedCData(ch)
            try
                ax = ancestor(ch, 'axes');
                colormap(ax, ancestorSchemeColormap(ch));
            catch
            end
        else
            try set(ch, 'CData', c); changed = true; catch, end
            try set(ch, 'MarkerEdgeColor', 'flat'); catch, end
            try set(ch, 'MarkerFaceColor', 'flat'); catch, end
        end

    case {'patch','area'}
        if hasMappedCData(ch)
            % patch/area 若正在使用 CData 映射，不破坏其数据颜色。
            changed = false;
        else
            try set(ch, 'FaceColor', c); changed = true; catch, end
            try set(ch, 'EdgeColor', [0.15 0.15 0.15]); catch, end
        end

    case {'image','surface','contour'}
        % image/surface/contour 的颜色由 axes colormap 控制，已在 applyScheme 中处理。
        changed = false;
end
end

function tf = axesHasColormapData(ax)
tf = false;
if ~ishandle(ax), return; end
children = findall(ax);
for k = 1:numel(children)
    ch = children(k);
    if ~ishandle(ch), continue; end
    try ctype = lower(get(ch, 'Type')); catch, continue; end

    switch ctype
        case 'image'
            % imagesc/image 通常依赖 colormap；真彩 RGB 图不处理。
            if ~isTrueColorObject(ch)
                tf = true; return;
            end

        case 'surface'
            % surf、pcolor、mesh、contourf 生成的 surface 多数依赖 colormap。
            if ~isTrueColorObject(ch)
                tf = true; return;
            end

        case 'contour'
            tf = true; return;

        case {'scatter','patch'}
            if hasMappedCData(ch)
                tf = true; return;
            end
    end
end
end

function tf = hasMappedCData(ch)
% 判断对象是否用数值 CData 映射 colormap，而不是单一 RGB 色。
tf = false;
try
    cd = get(ch, 'CData');
catch
    return;
end
if isempty(cd) || ~isnumeric(cd), return; end

% 单个 1×3 RGB 不算 colormap 数据；N×3 真彩 scatter 也不算。
if ismatrix(cd) && size(cd, 2) == 3 && size(cd, 1) >= 1
    vals = cd(:);
    if all(vals >= 0 & vals <= 1)
        return;
    end
end

% M×N 数值矩阵、向量数值、非 RGB 格式均视作映射数据。
tf = true;
end

function tf = isTrueColorObject(ch)
tf = false;
try
    cd = get(ch, 'CData');
catch
    return;
end
if isempty(cd) || ~isnumeric(cd), return; end

% image/surface 的 M×N×3 CData 是 RGB 真彩，不应替换 colormap。
if ndims(cd) == 3 && size(cd, 3) == 3
    tf = true;
    return;
end

% 单个 RGB 或 RGB 列表也不视作 colormap 图。
if ismatrix(cd) && size(cd, 2) == 3 && all(cd(:) >= 0 & cd(:) <= 1)
    tf = true;
end
end

function refreshColorbar(ax)
% 确保已有 colorbar 能刷新显示；没有 colorbar 时不强制创建。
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

function cmap = schemeToColormap(schemeName, n)
S = fb_color('list');
if isstring(schemeName), schemeName = char(schemeName); end
if ~isfield(S, schemeName)
    schemeName = 'default';
end
colors = normalizeColorCell(S.(schemeName));
C = cell2mat(colors(:));

if ~isnumeric(n) || ~isscalar(n) || ~isfinite(n) || n < 1
    error('fb_color:badColormapSize', 'colormap 长度必须是正整数。');
end
n = round(n);

if isempty(C)
    cmap = parulaSafe(n);
    return;
end

if size(C, 1) == 1
    cmap = repmat(C, n, 1);
    return;
end

x  = linspace(0, 1, size(C, 1));
xi = linspace(0, 1, n);
cmap = interp1(x, C, xi, 'linear');
cmap = max(0, min(1, cmap));
end

function cmap = ancestorSchemeColormap(ch)
% 兜底函数，scatter 使用 mapped CData 时尽量保持当前 axes colormap。
try
    ax = ancestor(ch, 'axes');
    cmap = colormap(ax);
catch
    cmap = parulaSafe(256);
end
end

function colors = normalizeColorCell(colors)
if isempty(colors)
    colors = {};
    return;
end

if isnumeric(colors)
    if size(colors, 2) ~= 3
        error('fb_color:badColors', '颜色矩阵必须为 N×3。');
    end
    colors = mat2cell(colors, ones(size(colors,1),1), 3);
elseif ~iscell(colors)
    error('fb_color:badColors', '颜色模板必须是 cell 或 N×3 数值矩阵。');
end

for k = 1:numel(colors)
    colors{k} = normalizeRGB(colors{k});
end
end

function c = normalizeRGB(c)
if ~isnumeric(c) || numel(c) ~= 3
    error('fb_color:badRGB', '颜色必须是 1×3 RGB。');
end
c = double(reshape(c, 1, 3));
if any(c > 1)
    c = c / 255;
end
c = max(0, min(1, c));
end

function cmap = parulaSafe(n)
try
    cmap = parula(n);
catch
    cmap = jet(n);
end
end

function showAllSchemes()
S = fb_color('list');
names = fieldnames(S);
nSchemes = numel(names);
f = figure('Name', 'Color Schemes Preview', 'NumberTitle', 'off', ...
    'IntegerHandle', 'off', 'Color', 'w', ...
    'Position', [100, 100, 860, max(260, 80+nSchemes*58)]);
for i = 1:nSchemes
    name = names{i};
    colors = normalizeColorCell(S.(name));
    y = 0.95 - i * (0.88 / max(nSchemes,1));
    annotation(f, 'textbox', [0.02, y, 0.16, 0.04], 'String', name, ...
        'FontWeight', 'bold', 'FontSize', 10, 'EdgeColor', 'none');
    for j = 1:numel(colors)
        x = 0.20 + (j-1)*0.075;
        annotation(f, 'rectangle', [x, y, 0.055, 0.028], ...
            'FaceColor', colors{j}, 'EdgeColor', [0.45 0.45 0.45]);
    end
end
end

function rgb = getNamedColor(name)
if isstring(name), name = char(name); end
namedColors = struct( ...
    'red',    [1 0 0],       'green',  [0 1 0],       'blue',   [0 0 1], ...
    'cyan',   [0 1 1],       'magenta',[1 0 1],       'yellow', [1 1 0], ...
    'black',  [0 0 0],       'white',  [1 1 1],       'gray',   [0.5 0.5 0.5], ...
    'orange', [1 0.5 0],     'purple', [0.5 0 0.5],   'brown',  [0.6 0.3 0], ...
    'pink',   [1 0.6 0.8],   'navy',   [0 0 0.5],     'teal',   [0 0.5 0.5], ...
    'olive',  [0.5 0.5 0],   'maroon', [0.5 0 0],     'silver', [0.75 0.75 0.75]);
key = lower(name);
if isfield(namedColors, key)
    rgb = namedColors.(key);
else
    error('fb_color:unknownColor', '未知颜色名称：%s', name);
end
end
