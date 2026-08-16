function h = fb_surface(varargin)
%FB_SURFACE 增强曲面图。
[ax, args] = parseAxes(varargin{:});
if numel(args) >= 3 && isnumeric(args{1}) && isnumeric(args{2}) && isnumeric(args{3})
    X = args{1}; Y = args{2}; Z = args{3}; extra = args(4:end);
elseif ~isempty(args) && isnumeric(args{1})
    Z = args{1}; [m, n] = size(Z); [X, Y] = meshgrid(1:n, 1:m); extra = args(2:end);
else
    error('fb_surface:input', '输入应为 Z 或 X,Y,Z。');
end
h = surf(ax, X, Y, Z, extra{:});
if ~hasNameValue(extra, 'EdgeColor') && ~hasNameValue(extra, 'FaceColor')
    try shading(ax, 'interp'); catch, end
end
try
    if ~hasNameValue(extra, 'EdgeColor'), set(h, 'EdgeColor', 'none'); end
    if ~hasNameValue(extra, 'FaceAlpha'), set(h, 'FaceAlpha', 0.90); end
catch
end
try lighting(ax, 'gouraud'); camlight(ax, 'headlight'); catch, end
fb_util('styleaxes', ax);
try view(ax, 3); axis(ax, 'tight'); catch, end
setDefaultLabel(ax, 'XLabel', 'X');
setDefaultLabel(ax, 'YLabel', 'Y');
setDefaultLabel(ax, 'ZLabel', 'Z');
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
function setDefaultLabel(ax, whichLabel, str)
h = get(ax, whichLabel);
try
    if isempty(get(h, 'String')), set(h, 'String', str); end
catch
end
end
