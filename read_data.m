function [dataall, backgroundall] = read_data(temp1)
%READ_DATA  Average the empty-beam reference mosaics of every exposure.
%
%   TEMP1 is the output of dir(<dataset>/circ_<suffix>): one sub-folder per
%   exposure (e.g. 0.025, 0.151, 0.751), each holding
%       Mosaic_1_1.tif ... Mosaic_1_k.tif   reference signal
%       Mosaic_2_1.tif ... Mosaic_2_k.tif   reference background
%
%   DATAALL, BACKGROUNDALL are M x N x nExposure arrays.  Every plane is the
%   mean of the k mosaics recorded for that exposure.  Mosaics are read with
%   fullfile(), so the routine is portable across operating systems.

exposure = {};
for i = 1:numel(temp1)
    if ~temp1(i).isdir
        continue
    end
    nm = temp1(i).name;
    if any(strcmp(nm, {'.', '..'})) || ~any(isstrprop(nm, 'digit'))
        continue
    end
    exposure{end+1} = nm; %#ok<AGROW>
end
assert(~isempty(exposure), 'read_data:noExposure', ...
       'No exposure folder found under %s', temp1(1).folder);

[~, order] = sort(cellfun(@str2double, exposure));   % sort by exposure value
exposure = exposure(order);

rootDir = temp1(1).folder;
nExp = numel(exposure);
for ii = 1:nExp
    expDir = fullfile(rootDir, exposure{ii});
    sig = dir(fullfile(expDir, 'Mosaic_1_*.tif'));
    bkg = dir(fullfile(expDir, 'Mosaic_2_*.tif'));
    assert(~isempty(sig), 'read_data:noMosaic', ...
           'No Mosaic_1_*.tif in %s', expDir);
    assert(numel(sig) == numel(bkg), 'read_data:mosaicMismatch', ...
           '%d signal but %d background mosaics in %s', numel(sig), numel(bkg), expDir);

    acc1 = 0;
    acc2 = 0;
    for k = 1:numel(sig)
        acc1 = acc1 + double(imread(fullfile(expDir, sig(k).name)));
        acc2 = acc2 + double(imread(fullfile(expDir, bkg(k).name)));
    end
    if ii == 1
        [M, N] = size(acc1);
        dataall       = zeros(M, N, nExp);
        backgroundall = zeros(M, N, nExp);
    end
    dataall(:,:,ii)       = acc1 / numel(sig);
    backgroundall(:,:,ii) = acc2 / numel(sig);
end
end
