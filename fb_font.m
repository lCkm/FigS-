function fb_font(action, varargin)
%FB_FONT 字体管理。
%
%   fb_font('apply', fontName, fontSize, titleSize, fontWeight, fontAngle)
%   fb_font('list')
%   fb_font('scale', factor)

if nargin == 0 || isempty(action), action = 'list'; end
if isstring(action), action = char(action); end

switch lower(action)
    case 'apply'
        if numel(varargin) < 5
            error('fb_font:apply', '需要 fontName, fontSize, titleSize, fontWeight, fontAngle。');
        end
        applyFont(varargin{1}, varargin{2}, varargin{3}, varargin{4}, varargin{5});
    case 'list'
        listFonts();
    case 'scale'
        if isempty(varargin), error('fb_font:scale', '需要缩放因子。'); end
        scaleFonts(varargin{1});
    otherwise
        error('fb_font:unknownAction', '未知动作：%s', action);
end
end

function applyFont(fontName, fontSize, titleSize, fontWeight, fontAngle)
figs = fb_util('targetfigs');
for f = figs(:)'
    axs = fb_util('targetaxes', f);
    for ax = axs(:)'
        try
            set(ax, 'FontName', fontName, 'FontSize', fontSize);
            try set(ax, 'FontWeight', fontWeight); catch, end
            try set(ax, 'FontAngle', fontAngle); catch, end
            set(get(ax, 'Title'), 'FontName', fontName, 'FontSize', titleSize, 'FontWeight', fontWeight);
            labels = [get(ax, 'XLabel'), get(ax, 'YLabel'), get(ax, 'ZLabel')];
            for lbl = labels(:)'
                try set(lbl, 'FontName', fontName, 'FontSize', fontSize, 'FontWeight', fontWeight); catch, end
            end
        catch
        end
    end
    styleTextObjects(findall(f, 'Type', 'legend'), fontName, max(1, fontSize-1));
    styleTextObjects(findall(f, 'Type', 'colorbar'), fontName, max(1, fontSize-1));
end
end

function styleTextObjects(hs, fontName, fontSize)
for h = hs(:)'
    try set(h, 'FontName', fontName, 'FontSize', fontSize); catch, end
end
end

function listFonts()
fonts = listfonts();
fprintf('Available fonts (%d total):\n', numel(fonts));
for i = 1:10:numel(fonts)
    for j = i:min(i+9, numel(fonts))
        fprintf('  %-25s', fonts{j});
    end
    fprintf('\n');
end
end

function scaleFonts(factor)
if isempty(factor) || ~isnumeric(factor) || factor <= 0
    error('fb_font:scale', '缩放因子必须为正数。');
end
figs = fb_util('targetfigs');
for f = figs(:)'
    axs = fb_util('targetaxes', f);
    for ax = axs(:)'
        try set(ax, 'FontSize', max(1, get(ax, 'FontSize') * factor)); catch, end
        scaleTextHandle(get(ax, 'Title'), factor);
        scaleTextHandle(get(ax, 'XLabel'), factor);
        scaleTextHandle(get(ax, 'YLabel'), factor);
        scaleTextHandle(get(ax, 'ZLabel'), factor);
    end
    for leg = findall(f, 'Type', 'legend')'
        scaleTextHandle(leg, factor);
    end
    for cb = findall(f, 'Type', 'colorbar')'
        scaleTextHandle(cb, factor);
    end
end
fprintf('字体大小已按 %.2f 倍缩放。\n', factor);
end

function scaleTextHandle(h, factor)
try set(h, 'FontSize', max(1, get(h, 'FontSize') * factor)); catch, end
end
