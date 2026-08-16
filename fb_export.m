function fb_export(varargin)
%FB_EXPORT 高质量图窗导出。
%
%   fb_export('format','png','dpi',600,'filename','fig','path',pwd)
%   fb_export('figure', f, ...)
%
%   说明：本版导出默认保留完整 Figure 画布，不再使用 exportgraphics
%   的紧凑边界导出方式，避免导出结果被自动裁剪。

p = inputParser;
p.addParameter('format', 'png', @isTextScalar);
p.addParameter('dpi', 300, @isPositiveScalar);
p.addParameter('width', [], @isOptionalPositiveScalar);
p.addParameter('height', [], @isOptionalPositiveScalar);
p.addParameter('filename', '', @isTextScalar);
p.addParameter('path', '', @isTextScalar);
p.addParameter('figure', []);
p.addParameter('preserveCanvas', true, @isLogicalScalar);   % true：保留完整画布；false：使用 exportgraphics 紧凑导出
p.parse(varargin{:});
opts = p.Results;

fmt = normalizeFormat(opts.format);
opts.dpi = max(72, round(opts.dpi));

if ~isempty(opts.figure)
    targetFigs = opts.figure;
    if any(~isgraphics(targetFigs, 'figure'))
        error('fb_export:badFigure', 'figure 参数不是有效图窗句柄。');
    end
else
    targetFigs = fb_util('targetfigs');
    if isempty(targetFigs), error('fb_export:noFigure', '没有可导出的普通图窗。'); end
end

if isstring(opts.path), opts.path = char(opts.path); end
if isempty(opts.path), opts.path = pwd; end
if ~exist(opts.path, 'dir')
    [ok, msg] = mkdir(opts.path);
    if ~ok, error('fb_export:mkdir', '无法创建目录：%s', msg); end
end

previousFigure = get(groot, 'CurrentFigure');
currentFigureCleanup = onCleanup(@() restoreCurrentFigure(previousFigure)); %#ok<NASGU>

for fi = 1:numel(targetFigs)
    f = targetFigs(fi);
    fname = makeFileName(f, opts.filename, numel(targetFigs) > 1);
    fullPath = fullfile(opts.path, [fname '.' fmt]);

    originalState = captureFigureState(f);
    stateCleanup = onCleanup(@() restoreFigureState(f, originalState));
    prepareFigure(f, opts.width, opts.height, fmt);

    try
        set(f, 'Visible', 'on');
        drawnow;
    catch
    end

    exportOne(f, fullPath, fmt, opts.dpi, opts.preserveCanvas);
    fprintf('已导出：%s (%d DPI)\n', fullPath, opts.dpi);
    clear stateCleanup;  % 每张图导出后立即恢复尺寸、渲染器和可见性
end
end

function tf = isTextScalar(value)
tf = ischar(value) || (isstring(value) && isscalar(value));
end

function tf = isPositiveScalar(value)
tf = isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value) && value > 0;
end

function tf = isOptionalPositiveScalar(value)
tf = isempty(value) || isPositiveScalar(value);
end

function tf = isLogicalScalar(value)
tf = (islogical(value) || isnumeric(value)) && isscalar(value) && ismember(value, [0 1]);
end

function fmt = normalizeFormat(fmt)
if isstring(fmt), fmt = char(fmt); end
fmt = lower(strrep(fmt, '.', ''));
switch fmt
    case 'jpeg', fmt = 'jpg';
    case 'tif',  fmt = 'tiff';
end
valid = {'png','jpg','tiff','bmp','pdf','eps','svg','emf'};
if ~ismember(fmt, valid)
    error('fb_export:format', '不支持的格式：%s', fmt);
end
end

function fname = makeFileName(f, userName, addSuffix)
if isempty(userName)
    fname = get(f, 'Name');
    if isempty(fname)
        try fname = sprintf('Figure_%d', get(f, 'Number')); catch, fname = 'Figure'; end
    end
else
    fname = userName;
end
if isstring(fname), fname = char(fname); end
fname = regexprep(fname, '[<>:"/\\|?*]', '_');
fname = regexprep(strtrim(fname), '\s+', '_');
if isempty(fname), fname = 'figure_export'; end
if addSuffix && ~isempty(userName)
    try fname = sprintf('%s_%d', fname, get(f, 'Number')); catch, fname = sprintf('%s_%d', fname, randi(9999)); end
end
end

function prepareFigure(f, w, h, fmt)
% 关键修改：将 PaperSize 与 Figure 当前画布尺寸保持一致，并采用
% manual PaperPosition，避免 print/export 时按内容紧凑裁剪。
try
    oldUnits = get(f, 'Units');
    set(f, 'Units', 'centimeters');
    pos = get(f, 'Position');

    currentWidth = pos(3);
    currentHeight = pos(4);
    if ~isempty(w) || ~isempty(h)
        if isempty(w)
            w = currentWidth * (h / currentHeight);
        elseif isempty(h)
            h = currentHeight * (w / currentWidth);
        end
        pos(3:4) = [w, h];
        set(f, 'Position', pos);
    else
        w = pos(3);
        h = pos(4);
    end

    % 防止极端情况下尺寸异常
    if isempty(w) || isempty(h) || ~isfinite(w) || ~isfinite(h) || w <= 0 || h <= 0
        w = 16;
        h = 12;
    end

    set(f, 'PaperUnits', 'centimeters');
    set(f, 'PaperSize', [w, h]);
    set(f, 'PaperPositionMode', 'manual');
    set(f, 'PaperPosition', [0, 0, w, h]);
    set(f, 'Units', oldUnits);
catch
    try
        set(f, 'PaperPositionMode', 'auto');
    catch
    end
end

try
    % 保留 Figure 背景色，不让 MATLAB 导出时强制改成白底。
    set(f, 'InvertHardcopy', 'off');
catch
end

try
    if ismember(fmt, {'pdf','eps','svg','emf'})
        set(f, 'Renderer', 'painters');
    else
        set(f, 'Renderer', 'opengl');
    end
catch
end
end

function state = captureFigureState(f)
properties = {'Units','Position','PaperUnits','PaperSize','PaperPositionMode', ...
    'PaperPosition','InvertHardcopy','Renderer','Visible'};
state = struct();
for ii = 1:numel(properties)
    prop = properties{ii};
    try state.(prop) = get(f, prop); catch, end
end
end

function restoreFigureState(f, state)
if ~isgraphics(f, 'figure'), return; end
properties = fieldnames(state);
% Units 必须先恢复，Position 才能按原单位还原。
preferredOrder = {'Units','Position','PaperUnits','PaperSize','PaperPositionMode', ...
    'PaperPosition','InvertHardcopy','Renderer','Visible'};
for ii = 1:numel(preferredOrder)
    prop = preferredOrder{ii};
    if ismember(prop, properties)
        try set(f, prop, state.(prop)); catch, end
    end
end
end

function restoreCurrentFigure(previousFigure)
try
    if isempty(previousFigure) || ~isgraphics(previousFigure, 'figure')
        set(groot, 'CurrentFigure', []);
    else
        set(groot, 'CurrentFigure', previousFigure);
    end
catch
end
end

function exportOne(f, fullPath, fmt, dpi, preserveCanvas)
if preserveCanvas
    exportFullCanvas(f, fullPath, fmt, dpi);
else
    exportTightContent(f, fullPath, fmt, dpi);
end
end

function exportFullCanvas(f, fullPath, fmt, dpi)
% 使用 print 保留完整 Figure 画布。相比 exportgraphics，print 不会
% 自动按坐标轴/图形内容生成紧凑边界，因此不会裁剪画布留白区域。
resOpt = ['-r' num2str(dpi)];

switch fmt
    case 'png'
        print(f, fullPath, '-dpng', resOpt, '-opengl');
    case 'jpg'
        print(f, fullPath, '-djpeg', resOpt, '-opengl');
    case 'tiff'
        print(f, fullPath, '-dtiff', resOpt, '-opengl');
    case 'bmp'
        print(f, fullPath, '-dbmp', resOpt, '-opengl');
    case 'pdf'
        % 不使用 -bestfit，避免根据内容重新缩放或裁切。
        print(f, fullPath, '-dpdf', resOpt, '-painters');
    case 'eps'
        % EPS 使用 -loose，保留较宽边界，避免紧边界裁剪。
        print(f, fullPath, '-depsc', resOpt, '-painters', '-loose');
    case 'svg'
        print(f, fullPath, '-dsvg', resOpt, '-painters');
    case 'emf'
        print(f, fullPath, '-dmeta', resOpt, '-painters');
end
end

function exportTightContent(f, fullPath, fmt, dpi)
% 保留旧逻辑：按图形内容紧凑导出。默认不走这里。
switch fmt
    case {'png','jpg','tiff','bmp'}
        try
            exportgraphics(f, fullPath, 'Resolution', dpi, 'ContentType', 'image');
        catch
            printFallback(f, fullPath, fmt, dpi);
        end
    case 'pdf'
        try
            exportgraphics(f, fullPath, 'ContentType', 'vector');
        catch
            print(f, fullPath, '-dpdf');
        end
    case 'eps'
        try
            exportgraphics(f, fullPath, 'ContentType', 'vector');
        catch
            print(f, fullPath, '-depsc', '-loose');
        end
    case 'svg'
        try
            exportgraphics(f, fullPath, 'ContentType', 'vector');
        catch
            print(f, fullPath, '-dsvg');
        end
    case 'emf'
        try
            exportgraphics(f, fullPath, 'ContentType', 'vector');
        catch
            print(f, fullPath, '-dmeta');
        end
end
end

function printFallback(f, fullPath, fmt, dpi)
switch fmt
    case 'png'
        device = '-dpng';
    case 'jpg'
        device = '-djpeg';
    case 'tiff'
        device = '-dtiff';
    case 'bmp'
        device = '-dbmp';
    otherwise
        device = ['-d' fmt];
end
print(f, fullPath, device, ['-r' num2str(dpi)]);
end
