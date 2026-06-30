function h = fb_line(varargin)
%FB_LINE 增强折线图。
%
%   fb_line(Y)
%   fb_line(X, Y)
%   fb_line(ax, X, Y, ...)

[ax, args] = parseAxes(varargin{:});
if isempty(args), error('fb_line:input', '至少需要一个数据输入。'); end
h = plot(ax, args{:});
if ~hasProp(args, 'LineWidth'), try set(h, 'LineWidth', 1.5); catch, end, end
if ~hasProp(args, 'MarkerSize'), try set(h, 'MarkerSize', 6); catch, end, end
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

function tf = hasProp(args, prop)
tf = false;
for k = 1:numel(args)-1
    if (ischar(args{k}) || isstring(args{k})) && strcmpi(args{k}, prop)
        tf = true; return;
    end
end
end
