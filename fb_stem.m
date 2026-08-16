function h = fb_stem(varargin)
%FB_STEM 增强离散序列图。
[ax, args] = parseAxes(varargin{:});
h = stem(ax, args{:});
defaultColor = [0.00 0.45 0.74];
try
    if ~hasNameValue(args, 'Color'), set(h, 'Color', defaultColor); end
    if ~hasNameValue(args, 'LineWidth'), set(h, 'LineWidth', 1.5); end
    if ~hasNameValue(args, 'MarkerSize'), set(h, 'MarkerSize', 6); end
    if ~hasNameValue(args, 'MarkerFaceColor'), set(h, 'MarkerFaceColor', defaultColor); end
    if ~hasNameValue(args, 'MarkerEdgeColor'), set(h, 'MarkerEdgeColor', defaultColor); end
catch
end
try set(h.BaseLine, 'LineWidth', 0.8, 'Color', [0.35 0.35 0.35]); catch, end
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
