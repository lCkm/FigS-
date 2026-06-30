function presets = fb_presets(action, varargin)
%FB_PRESETS 预设样式定义与应用。
%
%   presets = fb_presets()
%   fb_presets('apply', presetName)
%   names = fb_presets('list')

persistent presetDefs
if isempty(presetDefs)
    tplPath = fullfile(fileparts(mfilename('fullpath')), 'templates');
    if exist(tplPath, 'dir'), addpath(tplPath); end
    try
        presetDefs = preset_styles();
    catch ME
        error('fb_presets:loadFailed', '无法加载 templates/preset_styles.m：%s', ME.message);
    end
end

if nargin == 0
    presets = presetDefs;
    return;
end
if isstring(action), action = char(action); end

switch lower(action)
    case 'list'
        names = fieldnames(presetDefs);
        fprintf('Available presets:\n');
        for i = 1:numel(names)
            desc = '';
            try desc = presetDefs.(names{i}).description; catch, end
            fprintf('  %-15s - %s\n', names{i}, desc);
        end
        presets = names;
    case 'apply'
        if nargin < 2 || isempty(varargin{1}), name = 'default'; else, name = varargin{1}; end
        if isstring(name), name = char(name); end
        if ~isfield(presetDefs, name)
            warning('fb_presets:unknownPreset', '未知预设 "%s"，使用 default。', name);
            name = 'default';
        end
        applyPreset(presetDefs.(name));
        presets = presetDefs;
    otherwise
        error('fb_presets:unknownAction', '未知动作：%s', action);
end
end

function applyPreset(preset)
figs = fb_util('targetfigs');
if isempty(figs)
    warning('fb_presets:noFigure', '没有找到可用图窗。');
    return;
end
for f = figs(:)'
    try
        if isfield(preset, 'figureColor'), set(f, 'Color', preset.figureColor); end
    catch
    end
    axs = fb_util('targetaxes', f);
    for ax = axs(:)'
        try
            applyAxesPreset(ax, preset);
            applyDataPreset(ax, preset);
            if isfield(preset, 'colorScheme')
                applyColorSchemeToAxes(ax, preset.colorScheme);
            end
        catch ME
            warning('fb_presets:applyAxes', '预设应用到坐标轴失败：%s', ME.message);
        end
    end
end
try fprintf('预设 "%s" 已应用。\n', preset.description); catch, fprintf('预设已应用。\n'); end
end

function applyAxesPreset(ax, p)
if isfield(p, 'axesLineWidth'), set(ax, 'LineWidth', p.axesLineWidth); end
if isfield(p, 'box'), set(ax, 'Box', p.box); end
if isfield(p, 'tickDir'), set(ax, 'TickDir', p.tickDir); end
if isfield(p, 'tickLength'), set(ax, 'TickLength', [p.tickLength, p.tickLength*2]); end
if isfield(p, 'grid')
    if strcmpi(p.grid, 'on'), grid(ax, 'on'); else, grid(ax, 'off'); end
end
if isfield(p, 'gridMinor'), fb_util('setminorgrid', ax, p.gridMinor); end
try set(ax, 'GridLineStyle', '-'); catch, end
if isfield(p, 'fontName'), set(ax, 'FontName', p.fontName); end
if isfield(p, 'fontSize'), set(ax, 'FontSize', p.fontSize); end
if isfield(p, 'fontWeight'), try set(ax, 'FontWeight', p.fontWeight); catch, end, end
if isfield(p, 'fontAngle'),  try set(ax, 'FontAngle',  p.fontAngle);  catch, end, end

textHandles = [get(ax, 'Title'), get(ax, 'XLabel'), get(ax, 'YLabel'), get(ax, 'ZLabel')];
for h = textHandles(:)'
    try
        if isfield(p, 'fontName'), set(h, 'FontName', p.fontName); end
        if isfield(p, 'fontSize'), set(h, 'FontSize', p.fontSize); end
        if isfield(p, 'fontWeight'), set(h, 'FontWeight', p.fontWeight); end
    catch
    end
end
if isfield(p, 'titleFontSize')
    try set(get(ax, 'Title'), 'FontSize', p.titleFontSize); catch, end
end
end

function applyDataPreset(ax, p)
children = get(ax, 'Children');
for ch = children(:)'
    try
        ctype = lower(get(ch, 'Type'));
        switch ctype
            case {'line','stair','errorbar'}
                if isfield(p, 'dataLineWidth'), try set(ch, 'LineWidth', p.dataLineWidth); catch, end, end
                if isfield(p, 'markerSize'), try set(ch, 'MarkerSize', p.markerSize); catch, end, end
            case 'scatter'
                if isfield(p, 'markerSize'), try set(ch, 'SizeData', p.markerSize^2); catch, end, end
            case {'bar','histogram','patch'}
                if isfield(p, 'axesLineWidth'), try set(ch, 'LineWidth', p.axesLineWidth); catch, end, end
                if isfield(p, 'faceAlpha'), try set(ch, 'FaceAlpha', p.faceAlpha); catch, end, end
            case 'surface'
                try set(ch, 'LineStyle', 'none'); catch, end
        end
    catch
    end
end
end

function applyColorSchemeToAxes(ax, schemeName)
S = fb_color('list');
if isstring(schemeName), schemeName = char(schemeName); end
if ~isfield(S, schemeName), return; end
colors = S.(schemeName);
if isempty(colors), return; end
children = get(ax, 'Children');
colorIdx = 1;
for ci = numel(children):-1:1
    ch = children(ci);
    try
        ctype = lower(get(ch, 'Type'));
        if ismember(ctype, {'line','stair','errorbar'})
            set(ch, 'Color', colors{colorIdx});
            try set(ch, 'MarkerFaceColor', colors{colorIdx}); catch, end
            try set(ch, 'MarkerEdgeColor', colors{colorIdx}); catch, end
            colorIdx = mod(colorIdx, numel(colors)) + 1;
        elseif ismember(ctype, {'bar','scatter','patch','area'})
            try set(ch, 'FaceColor', colors{colorIdx}); catch, end
            try set(ch, 'CData', colors{colorIdx}); catch, end
            colorIdx = mod(colorIdx, numel(colors)) + 1;
        end
    catch
    end
end
end
