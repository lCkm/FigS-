function h = fb_bar(varargin)
%FB_BAR 增强柱状图。
[ax, args] = parseAxes(varargin{:});
h = bar(ax, args{:});
colors = fb_color('list'); colors = colors.presentation;
if numel(h) > 1
    for i = 1:numel(h)
        c = colors{mod(i-1, numel(colors))+1};
        try set(h(i), 'FaceColor', c, 'EdgeColor', [0.15 0.15 0.15], 'LineWidth', 0.6); catch, end
    end
else
    try
        set(h, 'FaceColor', 'flat', 'EdgeColor', [0.15 0.15 0.15], 'LineWidth', 0.6);
        nBars = numel(h.YData);
        cdata = zeros(nBars, 3);
        for i = 1:nBars, cdata(i,:) = colors{mod(i-1, numel(colors))+1}; end
        h.CData = cdata;
    catch
    end
end
fb_util('styleaxes', ax);
if nargout == 0, clear h; end
end
function [ax, args] = parseAxes(varargin)
if ~isempty(varargin) && isscalar(varargin{1}) && isgraphics(varargin{1}, 'axes')
    ax = varargin{1}; args = varargin(2:end);
else
    ax = gca; args = varargin;
end
end
