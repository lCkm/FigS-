function h = fb_errorbar(varargin)
%FB_ERRORBAR 增强误差棒图。
[ax, args] = parseAxes(varargin{:});
h = errorbar(ax, args{:});
try
    if ~hasNameValue(args, 'LineWidth'), set(h, 'LineWidth', 1.5); end
    if ~hasNameValue(args, 'MarkerSize'), set(h, 'MarkerSize', 6); end
    if ~hasNameValue(args, 'MarkerFaceColor'), set(h, 'MarkerFaceColor', 'auto'); end
    if ~hasNameValue(args, 'CapSize'), set(h, 'CapSize', 6); end
catch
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
