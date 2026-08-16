function h = fb_bar(varargin)
%FB_BAR 增强柱状图。
[ax, args] = parseAxes(varargin{:});
h = bar(ax, args{:});
schemes = fb_color('list');
colors = schemes.default;
if numel(h) > 1
    for i = 1:numel(h)
        c = colors{mod(i-1, numel(colors))+1};
        try
            if ~hasNameValue(args, 'FaceColor'), set(h(i), 'FaceColor', c); end
            if ~hasNameValue(args, 'EdgeColor'), set(h(i), 'EdgeColor', [0.15 0.15 0.15]); end
            if ~hasNameValue(args, 'LineWidth'), set(h(i), 'LineWidth', 0.6); end
        catch
        end
    end
else
    try
        if ~hasNameValue(args, 'FaceColor')
            set(h, 'FaceColor', 'flat');
            nBars = numel(h.YData);
            cdata = zeros(nBars, 3);
            for i = 1:nBars, cdata(i,:) = colors{mod(i-1, numel(colors))+1}; end
            h.CData = cdata;
        end
        if ~hasNameValue(args, 'EdgeColor'), set(h, 'EdgeColor', [0.15 0.15 0.15]); end
        if ~hasNameValue(args, 'LineWidth'), set(h, 'LineWidth', 0.6); end
    catch
    end
end
fb_util('styleaxes', ax);
if nargout == 0, clear h; end
end

function tf = hasNameValue(args, name)
tf = false;
for ii = 1:numel(args)
    if (ischar(args{ii}) || isstring(args{ii})) && strcmpi(char(args{ii}), name)
        tf = true;
        return;
    end
end
end
function [ax, args] = parseAxes(varargin)
if ~isempty(varargin) && isscalar(varargin{1}) && isgraphics(varargin{1}, 'axes')
    ax = varargin{1}; args = varargin(2:end);
else
    ax = gca; args = varargin;
end
end
