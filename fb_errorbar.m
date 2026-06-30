function h = fb_errorbar(varargin)
%FB_ERRORBAR 增强误差棒图。
[ax, args] = parseAxes(varargin{:});
h = errorbar(ax, args{:});
try set(h, 'LineWidth', 1.5, 'MarkerSize', 6, 'MarkerFaceColor', 'auto', 'CapSize', 6); catch, end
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
