function tests = test_figbest
%TEST_FIGBEST FigBest 核心 API 的无界面回归测试。
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
rootDir = fileparts(fileparts(mfilename('fullpath')));
addpath(rootDir);
addpath(fullfile(rootDir, 'templates'));
testCase.TestData.oldVisible = get(groot, 'DefaultFigureVisible');
set(groot, 'DefaultFigureVisible', 'off');
end

function teardownOnce(testCase)
close(findall(groot, 'Type', 'figure', 'Tag', 'FigBestTest'));
set(groot, 'DefaultFigureVisible', testCase.TestData.oldVisible);
end

function testPlotWrappersRunAndUseAvailablePalette(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
ax = axes('Parent', f);

h = fb_bar(ax, [1 2; 3 4]);
verifyNumElements(testCase, h, 2);
schemes = fb_color('list');
verifyEqual(testCase, get(h(1), 'FaceColor'), schemes.default{1}, 'AbsTol', 1e-12);

cla(ax);
fb_boxplot(ax, randn(20, 1), repelem((1:2)', 10));
verifyGreaterThanOrEqual(testCase, numel(findobj(ax, 'Type', 'patch')), 2);
end

function testWrappersPreserveExplicitProperties(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
ax = axes('Parent', f);

hBar = fb_bar(ax, [1 2 3], 'FaceColor', [0.2 0.3 0.4], 'LineWidth', 2.1);
verifyEqual(testCase, get(hBar, 'FaceColor'), [0.2 0.3 0.4], 'AbsTol', 1e-12);
verifyEqual(testCase, get(hBar, 'LineWidth'), 2.1, 'AbsTol', 1e-12);

hStem = fb_stem(ax, 1:3, 1:3, 'Color', [1 0 0], 'LineWidth', 2.2);
verifyEqual(testCase, get(hStem, 'Color'), [1 0 0], 'AbsTol', 1e-12);
verifyEqual(testCase, get(hStem, 'LineWidth'), 2.2, 'AbsTol', 1e-12);

hErr = fb_errorbar(ax, 1:3, 1:3, 0.1 * ones(1, 3), 'LineWidth', 2.3);
verifyEqual(testCase, get(hErr, 'LineWidth'), 2.3, 'AbsTol', 1e-12);

hSurf = fb_surface(ax, peaks(8), 'EdgeColor', [0.8 0.1 0.2], 'FaceAlpha', 0.4);
verifyEqual(testCase, get(hSurf, 'EdgeColor'), [0.8 0.1 0.2], 'AbsTol', 1e-12);
verifyEqual(testCase, get(hSurf, 'FaceAlpha'), 0.4, 'AbsTol', 1e-12);
end

function testScatterPreservesPositionalColorData(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
ax = axes('Parent', f);
cdata = linspace(0, 1, 6)';
h = fb_scatter(ax, 1:6, 1:6, 30, cdata);

verifyEqual(testCase, get(h, 'CData'), cdata, 'AbsTol', 1e-12);
verifyEqual(testCase, get(h, 'MarkerFaceColor'), 'flat');
end

function testUnifiedColorApplication(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
ax1 = subplot(1, 2, 1, 'Parent', f);
hLine = plot(ax1, 1:4, 1:4);
ax2 = subplot(1, 2, 2, 'Parent', f);
hSurf = surf(ax2, peaks(8));
set(hSurf, 'FaceColor', 'interp');

fb_color('apply', 'coral_blue', f);
schemes = fb_color('list');
verifyEqual(testCase, get(hLine, 'Color'), schemes.coral_blue{1}, 'AbsTol', 1e-12);
verifyEqual(testCase, get(hSurf, 'FaceColor'), 'interp');
cmap = colormap(ax2);
verifySize(testCase, cmap, [256 3]);
verifyEqual(testCase, cmap(1, :), schemes.coral_blue{1}, 'AbsTol', 1e-12);

fb_apply('data', struct('colorScheme', 'purple_blue_rose'));
verifyEqual(testCase, get(hLine, 'Color'), schemes.purple_blue_rose{1}, 'AbsTol', 1e-12);
end

function testTargetFiltering(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
subplot(1, 2, 1, 'Parent', f);
subplot(1, 2, 2, 'Parent', f);
axes('Parent', f, 'Tag', 'FBV2_InsetAxes');

verifyNumElements(testCase, fb_util('targetaxes', f), 2);
verifyNumElements(testCase, fb_util('targetaxes', f, true), 3);

gui = figure('Visible', 'off', 'Tag', 'FBV2_MainFig');
guiCleanup = onCleanup(@() close(gui)); %#ok<NASGU>
verifyFalse(testCase, any(fb_util('targetfigs') == gui));
end

function testAutomaticInsetRunsWithoutDialog(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
ax = axes('Parent', f);
x = linspace(0, 4 * pi, 100);
plot(ax, x, sin(x));

fb_inset('auto', 'figure', f, 'axes', ax, 'confirm', false);
verifyNumElements(testCase, findobj(f, 'Type', 'axes', 'Tag', 'FBV2_InsetAxes'), 1);
end

function testExportRestoresFigureState(testCase)
f = makeFigure(); cleanup = onCleanup(@() close(f)); %#ok<NASGU>
set(f, 'Units', 'pixels', 'Position', [80 90 420 280], 'Visible', 'off');
plot(axes('Parent', f), 1:5, 1:5);
originalPosition = get(f, 'Position');
originalUnits = get(f, 'Units');
originalRenderer = get(f, 'Renderer');
originalVisible = get(f, 'Visible');

previous = makeFigure(); previousCleanup = onCleanup(@() close(previous)); %#ok<NASGU>
set(groot, 'CurrentFigure', previous);
outputDir = tempname;
mkdir(outputDir);
dirCleanup = onCleanup(@() rmdir(outputDir, 's')); %#ok<NASGU>

fb_export('figure', f, 'format', 'png', 'dpi', 72, 'width', 12, ...
    'filename', 'state_test', 'path', outputDir);

verifyEqual(testCase, exist(fullfile(outputDir, 'state_test.png'), 'file'), 2);
verifyEqual(testCase, get(f, 'Units'), originalUnits);
verifyEqual(testCase, get(f, 'Position'), originalPosition, 'AbsTol', 1e-10);
verifyEqual(testCase, get(f, 'Renderer'), originalRenderer);
verifyEqual(testCase, get(f, 'Visible'), originalVisible);
verifyEqual(testCase, get(groot, 'CurrentFigure'), previous);
end

function f = makeFigure()
f = figure('Visible', 'off', 'Tag', 'FigBestTest');
end
