function h = fb_hist(varargin)
%FB_HIST 增强直方图。
[ax, args] = parseAxes(varargin{:});
try
    h = histogram(ax, args{:});
    % 只补默认样式；如果用户在 fb_hist(...,'FaceColor',...) 中已指定，则不覆盖。
    try
        if ~hasNameValue(args, 'FaceColor'), set(h, 'FaceColor', [0.00 0.45 0.74]); end
        if ~hasNameValue(args, 'EdgeColor'), set(h, 'EdgeColor', [0.15 0.15 0.15]); end
        if ~hasNameValue(args, 'FaceAlpha'), set(h, 'FaceAlpha', 0.70); end
        if ~hasNameValue(args, 'LineWidth'), set(h, 'LineWidth', 0.6); end
    catch
    end
catch
    oldAx = gca;
    axes(ax); %#ok<LAXES>
    h = hist(args{:});
    try axes(oldAx); catch, end %#ok<LAXES>
    patches = findobj(ax, 'Type', 'patch');
    for p = patches(:)'
        try set(p, 'FaceColor', [0.00 0.45 0.74], 'EdgeColor', [0.15 0.15 0.15], 'FaceAlpha', 0.70, 'LineWidth', 0.6); catch, end
    end
end
fb_util('styleaxes', ax);
if isempty(get(get(ax, 'YLabel'), 'String')), ylabel(ax, '频数'); end
if nargout == 0, clear h; end
end
function [ax, args] = parseAxes(varargin)
if ~isempty(varargin) && isscalar(varargin{1}) && isgraphics(varargin{1}, 'axes')
    ax = varargin{1}; args = varargin(2:end);
else
    ax = gca; args = varargin;
end
end

function tf = hasNameValue(args, name)
%HASNAMEVALUE 判断用户是否在参数中显式传入某个 Name-Value 属性。
tf = false;
for ii = 1:numel(args)
    a = args{ii};
    if (ischar(a) || isstring(a)) && strcmpi(char(a), name)
        tf = true;
        return;
    end
end
end
