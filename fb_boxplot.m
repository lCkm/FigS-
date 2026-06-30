function h = fb_boxplot(varargin)
%FB_BOXPLOT 增强箱线图。
[ax, args] = parseAxes(varargin{:});
oldAx = gca;
axes(ax); %#ok<LAXES>
h = boxplot(args{:});
try axes(oldAx); catch, end %#ok<LAXES>
try
    if ~isempty(h)
        set(h(5,:), 'LineWidth', 1.2);
        set(h(1,:), 'LineWidth', 1.0);
        set(h(2,:), 'LineWidth', 1.0);
        set(h(6,:), 'LineWidth', 1.5, 'Color', [0.80 0.20 0.20]);
    end
catch
end
try
    colors = fb_color('list'); colors = colors.presentation;
    boxes = findobj(ax, 'Tag', 'Box');
    for i = 1:numel(boxes)
        x = get(boxes(i), 'XData'); y = get(boxes(i), 'YData');
        hp = patch(x, y, colors{mod(i-1,numel(colors))+1}, 'Parent', ax, ...
            'FaceAlpha', 0.18, 'EdgeColor', 'none');
        try uistack(hp, 'bottom'); catch, end
    end
catch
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
