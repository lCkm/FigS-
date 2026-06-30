function h = fb_scatter(varargin)
%FB_SCATTER 增强散点图。
%
%   fb_scatter(X, Y)
%   fb_scatter(X, Y, S)
%   fb_scatter(X, Y, S, C)
%   fb_scatter(ax, ...)
[ax, args] = parseAxes(varargin{:});
if numel(args) < 2, error('fb_scatter:input', '至少需要 X 和 Y。'); end
if numel(args) == 2 || (numel(args) > 2 && ischarOrString(args{3}))
    args = [args(1:2), {36}, args(3:end)];
end
h = scatter(ax, args{:});
try
    if ~hasProp(args, 'MarkerFaceColor') && ~hasProp(args, 'CData')
        set(h, 'MarkerEdgeColor', [0.00 0.45 0.74], 'MarkerFaceColor', [0.00 0.45 0.74], ...
            'MarkerFaceAlpha', 0.60, 'MarkerEdgeAlpha', 0.85);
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
function tf = ischarOrString(x), tf = ischar(x) || isstring(x); end
function tf = hasProp(args, prop)
tf = false;
for k = 1:numel(args)-1
    if ischarOrString(args{k}) && strcmpi(args{k}, prop), tf = true; return; end
end
end
