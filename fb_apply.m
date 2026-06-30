function fb_apply(action, varargin)
%FB_APPLY 核心美化引擎
%
% 用法：
%   fb_apply()                    应用 default 预设
%   fb_apply('default')            应用 default 预设
%   fb_apply('preset', name)       应用指定预设
%   fb_apply('axes', settings)     应用坐标轴设置
%   fb_apply('data', settings)     应用数据对象设置
%   fb_apply('figure', settings)   应用图窗设置
%   fb_apply('all', settings)      同时应用 figure/axes/data 设置
%
% 重点支持：
%   dataLineStyles  多条曲线自动轮换线型，例如 {'--', ':', '-.'}
%   markers         多条曲线自动轮换标记，例如 {'o', 's', '^'}
%   markerFaceColor 标记填充色，支持 'auto' / 'none' / RGB / 颜色字符

if nargin == 0 || isempty(action)
    action = 'default';
end

if isstring(action)
    action = char(action);
end

switch lower(action)
    case 'default'
        applyPresetByName('default');

    case 'preset'
        if nargin < 2 || isempty(varargin{1})
            applyPresetByName('default');
        else
            applyPresetByName(varargin{1});
        end

    case 'axes'
        requireStruct(varargin, 'axes');
        applyAxesSettings(varargin{1});

    case 'data'
        requireStruct(varargin, 'data');
        applyDataSettings(varargin{1});

    case 'figure'
        requireStruct(varargin, 'figure');
        applyFigureSettings(varargin{1});

    case 'all'
        if nargin < 2 || isempty(varargin{1})
            settings = struct();
        else
            settings = varargin{1};
        end

        % 同一次 all 操作中缓存目标 Figure/Axes，避免 figure/axes/data 三轮重复扫描。
        setupApplyCache();
        cleanupObj = onCleanup(@() clearApplyCache()); %#ok<NASGU>
        applyFigureSettings(settings);
        applyAxesSettings(settings);
        applyDataSettings(settings);

    otherwise
        warning('fb_apply:unknownAction', '未知动作：%s', action);
end
end

%% ========================= 读取预设 =========================
function applyPresetByName(name)
if isstring(name)
    name = char(name);
end

presetLoaded = false;

% 优先读取 preset_styles.m：要求返回 defs 或 styles 结构体均可
if exist('preset_styles', 'file') == 2
    try
        out = preset_styles();
        key = matlab.lang.makeValidName(name);

        if isstruct(out)
            if isfield(out, name)
                fb_apply('all', out.(name));
                presetLoaded = true;
            elseif isfield(out, key)
                fb_apply('all', out.(key));
                presetLoaded = true;
            end
        end
    catch ME
        warning('fb_apply:presetStyles', '读取 preset_styles 失败：%s', ME.message);
    end
end

if presetLoaded
    return;
end

% 兼容旧版 fb_presets
if exist('fb_presets', 'file') == 2
    try
        fb_presets('apply', name);
        presetLoaded = true;
    catch ME
        warning('fb_apply:fbPresets', '调用 fb_presets 失败：%s', ME.message);
    end
end

if ~presetLoaded
    warning('fb_apply:presetNotFound', '未找到预设：%s。', name);
end
end

function requireStruct(args, name)
if isempty(args) || ~isstruct(args{1})
    error('fb_apply:badInput', 'fb_apply(''%s'', settings) 需要 settings 结构体。', name);
end
end

%% ========================= Figure 设置 =========================
function applyFigureSettings(s)
s = normalizeFieldNames(s);
figs = getTargetFigures();

for f = figs(:)'
    try
        if ~isgraphics(f, 'figure')
            continue;
        end

        if isfield(s, 'figureColor')
            set(f, 'Color', s.figureColor);
        elseif isfield(s, 'color')
            set(f, 'Color', s.color);
        end

        if isfield(s, 'name')
            try set(f, 'Name', s.name); catch, end
        end

        if isfield(s, 'position')
            try set(f, 'Position', s.position); catch, end
        end

        % 图窗尺寸：figureUnits + figureWidth + figureHeight
        if isfield(s, 'figureUnits')
            try set(f, 'Units', s.figureUnits); catch, end
        end

        if isfield(s, 'figureWidth') && isfield(s, 'figureHeight')
            try
                oldPos = get(f, 'Position');
                oldPos(3) = s.figureWidth;
                oldPos(4) = s.figureHeight;
                set(f, 'Position', oldPos);
            catch
            end

            % 同步导出尺寸
            try
                set(f, 'PaperUnits', 'centimeters');
                set(f, 'PaperPosition', [0 0 s.figureWidth s.figureHeight]);
                set(f, 'PaperSize', [s.figureWidth s.figureHeight]);
            catch
            end
        end

    catch ME
        warning('fb_apply:figure', '图窗设置失败：%s', ME.message);
    end
end
end

%% ========================= Axes 设置 =========================
function applyAxesSettings(s)
s = normalizeFieldNames(s);
figs = getTargetFigures();

for f = figs(:)'
    axs = getTargetAxes(f);
    for ax = axs(:)'
        try
            if ~isgraphics(ax, 'axes')
                continue;
            end

            if isfield(s, 'axesLineWidth')
                try set(ax, 'LineWidth', s.axesLineWidth); catch, end
            end

            if isfield(s, 'grid')
                try grid(ax, s.grid); catch, end
            end

            if isfield(s, 'gridMinor')
                try setMinorGrid(ax, s.gridMinor); catch, end
            end

            if isfield(s, 'gridLineStyle')
                try set(ax, 'GridLineStyle', s.gridLineStyle); catch, end
            end

            if isfield(s, 'minorGridLineStyle')
                try set(ax, 'MinorGridLineStyle', s.minorGridLineStyle); catch, end
            end

            if isfield(s, 'gridAlpha')
                try set(ax, 'GridAlpha', s.gridAlpha); catch, end
                try set(ax, 'MinorGridAlpha', s.gridAlpha); catch, end
            end

            % XYZ 小刻度
            if isfield(s, 'minorTick')
                try set(ax, 'XMinorTick', s.minorTick); catch, end
                try set(ax, 'YMinorTick', s.minorTick); catch, end
                try set(ax, 'ZMinorTick', s.minorTick); catch, end
            end

            if isfield(s, 'box')
                try set(ax, 'Box', s.box); catch, end
            end

            if isfield(s, 'tickDir')
                try set(ax, 'TickDir', s.tickDir); catch, end
            end

            if isfield(s, 'tickLength')
                try set(ax, 'TickLength', [s.tickLength, s.tickLength]); catch, end
            end

            if isfield(s, 'fontName')
                try set(ax, 'FontName', s.fontName); catch, end
            end

            if isfield(s, 'fontSize')
                try set(ax, 'FontSize', s.fontSize); catch, end
            end

            if isfield(s, 'fontWeight')
                try set(ax, 'FontWeight', s.fontWeight); catch, end
            end

            if isfield(s, 'fontAngle')
                try set(ax, 'FontAngle', s.fontAngle); catch, end
            end

            if isfield(s, 'axesColor')
                try set(ax, 'Color', s.axesColor); catch, end
            end

            if isfield(s, 'xColor')
                try set(ax, 'XColor', s.xColor); catch, end
            end

            if isfield(s, 'yColor')
                try set(ax, 'YColor', s.yColor); catch, end
            end

            if isfield(s, 'zColor')
                try set(ax, 'ZColor', s.zColor); catch, end
            end

            if isfield(s, 'tickLabelInterpreter') && isprop(ax, 'TickLabelInterpreter')
                try set(ax, 'TickLabelInterpreter', s.tickLabelInterpreter); catch, end
            end

            applyTextSettings(ax, s);

        catch ME
            warning('fb_apply:axes', '坐标轴设置失败：%s', ME.message);
        end
    end
end
end

function applyTextSettings(ax, s)
% 只有用户明确提供文字时，才修改 xlabel/ylabel/zlabel/title 的内容
try
    if isfield(s, 'xlabel') && ~isempty(s.xlabel)
        set(get(ax, 'XLabel'), 'String', s.xlabel);
    end
    if isfield(s, 'ylabel') && ~isempty(s.ylabel)
        set(get(ax, 'YLabel'), 'String', s.ylabel);
    end
    if isfield(s, 'zlabel') && ~isempty(s.zlabel)
        set(get(ax, 'ZLabel'), 'String', s.zlabel);
    end
    if isfield(s, 'title') && ~isempty(s.title)
        set(get(ax, 'Title'), 'String', s.title);
    end
catch
end

labels = [get(ax, 'XLabel'), get(ax, 'YLabel'), get(ax, 'ZLabel')];
ttl = get(ax, 'Title');

if isfield(s, 'fontName')
    try set([labels, ttl], 'FontName', s.fontName); catch, end
end

if isfield(s, 'fontWeight')
    try set([labels, ttl], 'FontWeight', s.fontWeight); catch, end
end

if isfield(s, 'fontAngle')
    try set([labels, ttl], 'FontAngle', s.fontAngle); catch, end
end

if isfield(s, 'fontSize')
    try set(labels, 'FontSize', s.fontSize); catch, end
end

if isfield(s, 'titleFontSize')
    try set(ttl, 'FontSize', s.titleFontSize); catch, end
end
end

%% ========================= Data 设置 =========================
function applyDataSettings(s)
s = normalizeFieldNames(s);
figs = getTargetFigures();

for f = figs(:)'
    axs = getTargetAxes(f);
    for ax = axs(:)'
        try
            if ~isgraphics(ax, 'axes')
                continue;
            end

            if isfield(s, 'colorScheme')
                applyColorScheme(ax, s.colorScheme);
            end

            applyLineObjects(ax, s);
            applyOtherDataObjects(ax, s);

        catch ME
            warning('fb_apply:data', '数据对象设置失败：%s', ME.message);
        end
    end
end
end

function applyLineObjects(ax, s)
% 处理 plot 生成的 Line 对象。多条曲线会自动轮换 dataLineStyles 和 markers。
lines = findobj(ax, 'Type', 'Line');
lines = flipud(lines(:));   % 尽量恢复绘图顺序

lineStyles = getCellField(s, 'dataLineStyles');
markers    = getCellField(s, 'markers');

for i = 1:numel(lines)
    ch = lines(i);
    if ~isgraphics(ch)
        continue;
    end

    % 线宽：如果模板不写 dataLineWidth，就保持原线宽
    if isfield(s, 'dataLineWidth')
        try set(ch, 'LineWidth', s.dataLineWidth); catch, end
    end

    % 单一线型：dataLineStyle = '--'
    if isfield(s, 'dataLineStyle')
        try set(ch, 'LineStyle', s.dataLineStyle); catch, end
    end

    % 多线型轮换：dataLineStyles = {'--', ':', '-.'}
    if ~isempty(lineStyles)
        idx = mod(i - 1, numel(lineStyles)) + 1;
        try set(ch, 'LineStyle', lineStyles{idx}); catch, end
    end

    % 单一标记：marker = 'o'
    if isfield(s, 'marker') && ~strcmpi(string(s.marker), "保持")
        try set(ch, 'Marker', s.marker); catch, end
    end

    % 多标记轮换：markers = {'o', 's', '^'}
    if ~isempty(markers)
        idx = mod(i - 1, numel(markers)) + 1;
        try set(ch, 'Marker', markers{idx}); catch, end
    end

    if isfield(s, 'markerSize')
        try set(ch, 'MarkerSize', s.markerSize); catch, end
    end

    if isfield(s, 'markerFaceColor')
        try
            if strcmpi(string(s.markerFaceColor), "auto")
                set(ch, 'MarkerFaceColor', get(ch, 'Color'));
            else
                set(ch, 'MarkerFaceColor', s.markerFaceColor);
            end
        catch
        end
    end

    if isfield(s, 'markerEdgeColor')
        try set(ch, 'MarkerEdgeColor', s.markerEdgeColor); catch, end
    end
end
end

function applyOtherDataObjects(ax, s)
% 处理 scatter、bar、patch、area、histogram 等对象
children = get(ax, 'Children');

for ch = children(:)'
    try
        if ~isgraphics(ch)
            continue;
        end

        ctype = lower(get(ch, 'Type'));

        if ~strcmp(ctype, 'line') && isfield(s, 'dataLineWidth') && isprop(ch, 'LineWidth')
            try set(ch, 'LineWidth', s.dataLineWidth); catch, end
        end

        if ~strcmp(ctype, 'line') && isfield(s, 'marker') && isprop(ch, 'Marker')
            try set(ch, 'Marker', s.marker); catch, end
        end

        if ~strcmp(ctype, 'line') && isfield(s, 'markerSize')
            if isprop(ch, 'MarkerSize')
                try set(ch, 'MarkerSize', s.markerSize); catch, end
            end
            if strcmp(ctype, 'scatter') && isprop(ch, 'SizeData')
                try set(ch, 'SizeData', s.markerSize ^ 2); catch, end
            end
        end

        if isfield(s, 'markerFaceColor') && isprop(ch, 'MarkerFaceColor')
            try
                if strcmpi(string(s.markerFaceColor), "auto")
                    if isprop(ch, 'Color')
                        set(ch, 'MarkerFaceColor', get(ch, 'Color'));
                    end
                else
                    set(ch, 'MarkerFaceColor', s.markerFaceColor);
                end
            catch
            end
        end

        if isfield(s, 'faceAlpha') && isprop(ch, 'FaceAlpha')
            try set(ch, 'FaceAlpha', s.faceAlpha); catch, end
        end

        if isfield(s, 'edgeColor') && isprop(ch, 'EdgeColor')
            try set(ch, 'EdgeColor', s.edgeColor); catch, end
        end

        if isfield(s, 'barWidth') && strcmp(ctype, 'bar') && isprop(ch, 'BarWidth')
            try set(ch, 'BarWidth', s.barWidth); catch, end
        end

    catch
    end
end
end

%% ========================= 配色 =========================
function applyColorScheme(ax, scheme)
if isstring(scheme)
    scheme = char(scheme);
end

if isempty(scheme) || strcmpi(scheme, 'default') || strcmpi(scheme, '保持')
    return;
end

colors = getColorScheme(scheme);
if isempty(colors)
    return;
end

try set(ax, 'ColorOrder', colors); catch, end

objs = findall(ax);
objs = flipud(objs(:));

k = 1;
for i = 1:numel(objs)
    try
        obj = objs(i);
        if ~isgraphics(obj) || isequal(obj, ax)
            continue;
        end
        typ = lower(string(get(obj, 'Type')));
        if typ == "text" || typ == "axes" || contains(typ, "legend") || contains(typ, "colorbar")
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
    catch
    end
end
end

function colors = getColorScheme(scheme)
switch lower(strtrim(scheme))
    case {'lines', 'matlab'}
        colors = lines(7);

    case {'paper', 'classic'}
        colors = [0.0000 0.4470 0.7410;
                  0.8500 0.3250 0.0980;
                  0.9290 0.6940 0.1250;
                  0.4940 0.1840 0.5560;
                  0.4660 0.6740 0.1880;
                  0.3010 0.7450 0.9330;
                  0.6350 0.0780 0.1840];

    case {'nature', 'npg'}
        colors = [0.9020 0.2941 0.2078;
                  0.3020 0.7333 0.8353;
                  0.0000 0.6275 0.5294;
                  0.2353 0.3294 0.5333;
                  0.9529 0.6078 0.4980;
                  0.5176 0.5686 0.7059;
                  0.5686 0.8196 0.7608];

    case {'muted', 'soft'}
        colors = [0.3686 0.5060 0.7098;
                  0.8804 0.6118 0.1429;
                  0.5608 0.6922 0.1941;
                  0.9220 0.3860 0.2090;
                  0.5280 0.4710 0.7010;
                  0.7725 0.4314 0.1020;
                  0.3630 0.6196 0.7820];

    otherwise
        colors = [];
end
end

%% ========================= 工具函数 =========================
function s = normalizeFieldNames(s)
% 兼容旧字段名
if isfield(s, 'axesLW') && ~isfield(s, 'axesLineWidth')
    s.axesLineWidth = s.axesLW;
end

if isfield(s, 'dataLW') && ~isfield(s, 'dataLineWidth')
    s.dataLineWidth = s.dataLW;
end

if isfield(s, 'titleFS') && ~isfield(s, 'titleFontSize')
    s.titleFontSize = s.titleFS;
end

if isfield(s, 'lineStyles') && ~isfield(s, 'dataLineStyles')
    s.dataLineStyles = s.lineStyles;
end
end

function vals = getCellField(s, fieldName)
vals = {};

if ~isfield(s, fieldName)
    return;
end

v = s.(fieldName);

if isempty(v)
    return;
end

if ischar(v) || isstring(v)
    vals = cellstr(v);
elseif iscell(v)
    vals = v;
end
end

function setupApplyCache()
try
    figs = getTargetFiguresRaw();
    setappdata(0, 'FB_APPLY_TARGET_FIGS_CACHE', figs);
    setappdata(0, 'FB_APPLY_TARGET_AXES_CACHE', struct());
catch
end
end

function clearApplyCache()
try
    if isappdata(0, 'FB_APPLY_TARGET_FIGS_CACHE')
        rmappdata(0, 'FB_APPLY_TARGET_FIGS_CACHE');
    end
    if isappdata(0, 'FB_APPLY_TARGET_AXES_CACHE')
        rmappdata(0, 'FB_APPLY_TARGET_AXES_CACHE');
    end
catch
end
end

function key = cacheKey(h)
try
    key = matlab.lang.makeValidName(sprintf('fig_%0.15g', double(h)));
catch
    key = matlab.lang.makeValidName(sprintf('fig_%s', char(string(h))));
end
end

function figs = getTargetFigures()
% 获取需要美化的普通绘图窗口，禁止在无图时回退到 GUI
try
    if isappdata(0, 'FB_APPLY_TARGET_FIGS_CACHE')
        figs = getappdata(0, 'FB_APPLY_TARGET_FIGS_CACHE');
        figs = validateFigures(figs);
        return;
    end
catch
end
figs = getTargetFiguresRaw();
end

function figs = getTargetFiguresRaw()
figs = [];

try
    if exist('fb_util', 'file') == 2
        figs = fb_util('targetfigs');
    else
        cf = get(0, 'CurrentFigure');
        if ~isempty(cf) && isgraphics(cf, 'figure')
            tag = '';
            try tag = get(cf, 'Tag'); catch, end
            if ~strcmpi(tag, 'FBV2_MainFig')
                figs = cf;
            end
        end
    end
catch
    figs = [];
end

figs = validateFigures(figs);
end

function figs = validateFigures(figs)
figs = figs(:);
if isempty(figs), return; end
valid = false(size(figs));
for i = 1:numel(figs)
    try
        tag = get(figs(i), 'Tag');
        valid(i) = isgraphics(figs(i), 'figure') && ~strcmpi(tag, 'FBV2_MainFig');
    catch
        valid(i) = false;
    end
end
figs = figs(valid);
end

function axs = getTargetAxes(fig)
% 返回 Fig 内全部普通绘图坐标轴，兼容 subplot/tiledlayout。
try
    if isappdata(0, 'FB_APPLY_TARGET_AXES_CACHE')
        cache = getappdata(0, 'FB_APPLY_TARGET_AXES_CACHE');
        key = cacheKey(fig);
        if isstruct(cache) && isfield(cache, key)
            axs = cache.(key);
            axs = validateAxes(axs);
            return;
        end
    end
catch
end

axs = getTargetAxesRaw(fig);

try
    if isappdata(0, 'FB_APPLY_TARGET_AXES_CACHE')
        cache = getappdata(0, 'FB_APPLY_TARGET_AXES_CACHE');
        key = cacheKey(fig);
        cache.(key) = axs;
        setappdata(0, 'FB_APPLY_TARGET_AXES_CACHE', cache);
    end
catch
end
end

function axs = getTargetAxesRaw(fig)
try
    if exist('fb_util', 'file') == 2
        axs = fb_util('targetaxes', fig);
    else
        try
            axs = findall(fig, '-isa', 'matlab.graphics.axis.Axes');
        catch
            axs = findall(fig, 'Type', 'axes');
        end
    end
catch
    try
        axs = findall(fig, '-isa', 'matlab.graphics.axis.Axes');
    catch
        axs = findall(fig, 'Type', 'axes');
    end
end
axs = validateAxes(axs);
try
    axs = flipud(axs(:));
catch
    axs = axs(:);
end
end

function axs = validateAxes(axs)
axs = axs(:);
if isempty(axs), return; end
valid = false(size(axs));
for i = 1:numel(axs)
    try
        tag = lower(string(get(axs(i), 'Tag')));
        cls = lower(string(class(axs(i))));
        valid(i) = isgraphics(axs(i), 'axes') && ...
                   ~contains(tag, 'legend') && ...
                   ~contains(tag, 'colorbar') && ...
                   ~contains(cls, 'legend') && ...
                   ~contains(cls, 'colorbar') && ...
                   ~strcmpi(char(tag), 'FBV2_ColorPreviewAxes') && ...
                   ~strcmpi(char(tag), 'FBV2_InsetAxes');
    catch
        valid(i) = false;
    end
end
axs = axs(valid);
end

function setMinorGrid(ax, value)
try set(ax, 'XMinorGrid', value); catch, end
try set(ax, 'YMinorGrid', value); catch, end
try set(ax, 'ZMinorGrid', value); catch, end
end
