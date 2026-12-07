function dataall = ptychography_stitchmat_singleBG(datapath,M,N,maxdata)
%PTYCHOGRAPHY_STITCHMAT_SINGLEBG  Read and merge the raw frames of one dataset.
%
%   dataall = ptychography_stitchmat_singleBG(datapath, M, N, maxdata)
%
%   datapath : struct array from dir(DATA_ROOT/SET_NAME); entries that are not
%              directories (e.g. set.txt) are ignored here, so the caller can
%              pass dir(path) unchanged.
%   Structure on disk:  <SET_NAME>/<exposure>/data/<i>.mat       variable: data
%                       <SET_NAME>/<exposure>/background/1.mat   variable: background
%   Each exposure directory holds one background frame, shared by all scan
%   positions of that exposure. Frames of the same position are merged with
%   stitch_data(maxdata, ...) and the square root of the merged intensity is
%   returned, i.e. dataall(:,:,i) is an amplitude, not a count map.

names = {datapath.name};
keep  = [datapath.isdir] & ~ismember(names, {'.', '..'}) & ...
        ~cellfun(@isempty, regexp(names, '^[0-9.]+$', 'once'));
d = datapath(keep);
if isempty(d)
    error('ptychography_stitchmat_singleBG:noExposure', ...
          'No exposure directory (e.g. 0.025) found in %s', datapath(1).folder);
end

exposureNumber = numel(d);
exposureOrder = zeros(1, exposureNumber);
for j = 1:exposureNumber
    exposureOrder(j) = str2double(d(j).name);
end
[~, sortIdx] = sort(exposureOrder);
d = d(sortIdx);

posDir  = fullfile(d(1).folder, d(1).name, 'data');
posList = dir(fullfile(posDir, '*.mat'));
assert(~isempty(posList), 'ptychography_stitchmat_singleBG:noFrames', ...
       'No *.mat frame in %s', posDir);
[~, frameOrder] = sort(cellfun(@(s) str2double(regexp(s, '^\d+', ...
                         'match', 'once')), {posList.name}));
posList    = posList(frameOrder);
dataNumber = numel(posList);

bgList = dir(fullfile(d(1).folder, d(1).name, 'background', '*.mat'));
assert(numel(bgList) == 1, 'ptychography_stitchmat_singleBG:badBackground', ...
       'Expected exactly one background frame in %s', ...
       fullfile(d(1).folder, d(1).name, 'background'));
BACKGROUND_FILE = bgList(1).name;

dataall = zeros(M, N, dataNumber);

for i = 1:dataNumber
    tempdata       = zeros(M, N, exposureNumber);
    tempbackground = zeros(M, N, exposureNumber);

    for j = 1:exposureNumber
        S = load(fullfile(d(j).folder, d(j).name, 'data', posList(i).name));
        frame = S.data;
        B = load(fullfile(d(j).folder, d(j).name, 'background', BACKGROUND_FILE));
        bg = B.background;
        tempdata(:,:,j)       = frame;
        tempbackground(:,:,j) = bg;
    end

    merged = stitch_data(maxdata, tempdata, tempbackground);
    dataall(:,:,i) = sqrt(abs(merged));
end
