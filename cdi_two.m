%% cdi_two.m - dual-channel rPIE reconstruction (published version, OLEN-D-26-03252)
%
% Usage 1 (recommended):  run_dataset('20251118_82_focus_4')
% Usage 2: set SET_NAME below and run this script directly.
%
% Data layout (after unzipping the ScienceDB record 10.57760/sciencedb.01cuc):
%   DATA_ROOT/SET_NAME/
%       <recon>/                   <- cfg.reconDir : diffraction data
%           <exp>/data/1.mat ...   (variable: data)
%           <exp>/background/1.mat (variable: background)
%       circ_<suffix>/             <- cfg.circDir : empty-beam reference
%           <exp>/Mosaic_1_k.tif, <exp>/Mosaic_2_k.tif
%       <recon>.txt                <- cfg.posFile : one-column scan positions [um],
%                                     N-1 rows (the first scan point is omitted)
% Output: OUT_ROOT/SET_NAME/<prefix>_recoveredobject.mat and 4 more files
% -------------------------------------------------------------------------

if ~exist('SET_NAME','var')
    clear; clc; close all;
    DATA_ROOT = fullfile(pwd,'data');
    OUT_ROOT  = fullfile(pwd,'results');
    SET_NAME  = '20251118_82_focus_4';
end
if ~exist('RECON_LOOP','var'), RECON_LOOP = 100; end
if ~exist('RECON_GPU','var'),  RECON_GPU  = [];  end

cfg = dataset_config(SET_NAME);

% The three paths every dataset needs.  In the original acquisition the
% reference mosaics lived next to the diffraction data; the archived layout
% keeps them side by side at the dataset level.
datasetDir = fullfile(DATA_ROOT, SET_NAME);
reconDir   = fullfile(datasetDir, cfg.reconDir);   % diffraction data  (was: path)
circDir    = fullfile(datasetDir, cfg.circDir);    % empty-beam ref    (was: datapath)
posFile    = fullfile(datasetDir, cfg.posFile);    % scan positions

assert(exist(reconDir,'dir')==7, 'cdi_two:noRecon', 'Diffraction folder not found: %s', reconDir);
assert(exist(circDir,'dir')==7,  'cdi_two:noCirc',  'Reference-beam folder not found: %s', circDir);
assert(exist(posFile,'file')==2, 'cdi_two:noPos',   'Scan-position file not found: %s', posFile);

lambda  = cfg.lambda;
lambda2 = cfg.lambda2;
year    = cfg.year;

%% Geometry (per dataset, see dataset_config.m)
M         = cfg.M;
N         = cfg.N;
pixelsize = cfg.pixelsize;
finallyz  = cfg.finallyz;


%% 折射率与相位失配：仍按倍频波长区分，与几何参数判据无关
if lambda2 == 266e-9
    n_800 = 1.453;
    n_266 = 1.5;
    delta_k = 2*3*pi/lambda*n_800 - 2*pi/lambda2*n_266;

else
    n_800 = 1.66;
    n_400 = 1.67;
    delta_k = 2*2*pi/lambda*n_800 - 2*pi/lambda2*n_400;
end




k0=2*pi/lambda;
resolution = lambda*finallyz/M/pixelsize;
deltx=lambda*finallyz/M/pixelsize;
delty=lambda*finallyz/N/pixelsize;
k1=2*pi/lambda2;
resolution2 = lambda2*finallyz/N/pixelsize;
deltx2=lambda2*finallyz/2048/pixelsize;
delty2=lambda2*finallyz/2048/pixelsize;
    

datapath = dir(circDir);    %%%% empty-beam reference mosaics (<exp>/Mosaic_*.tif)
[dataall1 , backgroundall] = read_data(datapath);
[datafinally,datafinallysave] = stitch_data(63700, dataall1, backgroundall);    %%%%输入最低曝光强度
datafinally = abs(datafinally);
if M == 2040
    data_probe = datafinally(:,1:2040,:) ;
else
    data_probe = datafinally;
end
data_probe=sqrt(data_probe);
% figure;imagesc(log(data_probe));


%% 数据读取
% 
% datapath = dir('F:\YQJ\2023.8.19\1\0.04');    %%%%数据路径
% 
% %dataall = read_ePIEdata(datapath);
% dataall = read_ePIEdataonly(datapath,2040,2048);
% 
% max(max(max(dataall))) %检验是否过曝
% 
% %% 数据存储
% 
% datapath = dir('F:\YQJ\2023.8.19\1');    %%%%数据路径
% ptychography_tomat(datapath);

% %% mat数据读取
% 
% allpath = dir('C:\Users\Administrator\Desktop\image');
% dataall = ptychography_matread(allpath,2048,2048);


% path = 'D:\dym\20230930\48_focus_2';
% datapath = dir(string(path) + '\0.01');    %%%%数据路径 
% 
% %dataall = read_ePIEdata(datapath);
% dataall1 = read_ePIEdataonly_noshutter(datapath,2048,2048);
% 
% max(max(max(dataall1)))


% ptychography_tomat_noshutter(datapath);
% ptychography_tomat_noshutter_singleBG(11,0,dir(path));



path = reconDir;
% mean_background(dir(path))
% dataall = ptychography_stitchmat(dir(path),M,N,65000) ;
dataall = ptychography_stitchmat_singleBG(dir(path),M,N,65000) ;
if M == 2040
    dataall = dataall(:,1:2040,:); 
else
end
[~,~,size_data] = size(dataall);

 
% dataall = dataall(:,1:2048,:);
% for i = 1:size_data
%     imagesc(log(dataall(:,:,i)))
%     title(i)
%      colorbar
%     pause(0.01)
% end
% 
% 
% filename = 'F:\dym\20251025\800_focus_2.gif';
% delayTime = 0.001;
% loopCount = Inf;
% for i = 1:size_data
%     figure(1);clf;
%     imagesc(log(dataall(:,:,i)))
%     title(i)
%     drawnow;
%     frame = getframe(gcf);
%     img = frame2im(frame);
%     [imgInd,cmap] = rgb2ind(img,256);
%     if  i == 1
%         imwrite(imgInd,cmap,filename,'gif','LoopCount',loopCount,'DelayTime',delayTime);
%     else
%         imwrite(imgInd,cmap,filename,'gif','WriteMode','append','DelayTime',delayTime);
%     end
% end

% 


% for i = 1:size_data
%     imagesc(log(dataall(:,:,i)))
%     title(i)
%     pause(0.001)
% end
% l_x = (-M/2:(M/2-1))*pixelsize;
% pic_num = 1;
% for i = 1:size_data
%     imagesc(l_x*1e3,l_x*1e3,log(dataall(:,:,i)))
%     title(i)
%     xlabel('mm')
%     frame = getframe(gcf);
%     im = frame2im(frame);
%     [imInd,cmap] = rgb2ind(im,256);
%     if pic_num == 1
%         imwrite(imInd, cmap,string(path)+'.gif','gif','WriteMode','overwrite','Loopcount',inf,'DelayTime',0.001)
%     else
%         imwrite(imInd, cmap,string(path)+'.gif','gif','WriteMode','append','DelayTime',0.001)
%     end
%     pause(0.001)
%     pic_num = pic_num + 1;
% end

%% probe


%% rPIE算法重构
%%%% 按 年份 + 倍频波长 选择移动步长(微米)与探针半径(像素)
if year == 2023 && round(lambda2*1e9) == 400
    steplength  = 9;    steplength2 = 18;
    radius      = 35;   radius2     = 70;
elseif year == 2025 && round(lambda2*1e9) == 266
    steplength  = 8;    steplength2 = 24;
    radius      = 58;   radius2     = 47;
elseif year == 2025 && round(lambda2*1e9) == 400
    steplength  = 8;    steplength2 = 16;
    radius      = 58;   radius2     = 116;
else
    steplength  = 8;    steplength2 = 24;
    radius      = 58;   radius2     = 47;   %%%%其他年份/波长组合沿用原默认值
end
% radius = 40;
% radius2= 116;
% finallyz_n = [0.051,0.051];
finallyz_n = [finallyz,finallyz];
% finallyz_n = [0.07,0.07];
Step = load(posFile);
STEP=round(Step.*1e-6./deltx) +steplength; %800nm步长
STEP2=round(Step.*1e-6./deltx2) +steplength2;  %400nm步长
step1=max(max(STEP));
step2=max(max(STEP2));
times=sqrt(size_data);
A=1;  %位移台初始移动方向
pos=set_pos(STEP,steplength,times,A);    %800nm坐标
pos2=set_pos(STEP2,steplength2,times,A);   %400nm坐标
[M,N] = size(dataall(:,:,1));
x=-N/2*deltx:deltx:(N/2-1)*deltx;     %800nm对应探测器平面坐标分布
y=-M/2*delty:delty:(M/2-1)*delty;
[X0,Y0]=meshgrid(x,y);
R=X0.^2+Y0.^2;
phi=exp(1i*k0*R/(2*finallyz_n(1)));
x=-N/2*deltx2:deltx2:(N/2-1)*deltx2;     %400nm对应探测器平面坐标分布
y=-M/2*delty2:delty2:(M/2-1)*delty2;
[X2,Y2]=meshgrid(x,y);
R2=X2.^2+Y2.^2;
phi2=exp(1i*k1*R2/(2*finallyz_n(2)));
% phi=1;           %傅里叶区
% phi2=1;
% phi=ones(M,N);
loop = RECON_LOOP ;   %%%% iterations (run_dataset may override)
a = 0.75;    %%%%设置遗忘因子，用以影响迭代速度，0-1之间，过低会增加新预测的重要性，过高会增加当前分布的重要性
b = 0.6;
circleprobe=1;    %%%%猜测探针的半径

%%%%判断GPU是否可用
if isempty(RECON_GPU)
    use_gpu = exist('gpuDeviceCount','file') == 2 && gpuDeviceCount() > 0;
else
    use_gpu = logical(RECON_GPU);
end

[recoveredobject,recoveredlight,recoveredobject2,recoveredlight2,ESE] = rPIE_0918_two(dataall,steplength,steplength2,step1,step2,loop,a,b,radius,radius2,phi,phi2,pos,pos2,data_probe,resolution,resolution2,lambda,lambda2,use_gpu);
if use_gpu
    recoveredobject = gather(recoveredobject);
    recoveredlight=gather(recoveredlight);
    recoveredobject2=gather(recoveredobject2);
    recoveredlight2=gather(recoveredlight2);
    ESE = gather(ESE);
end
% [recoveredobject,recoveredlight,recoveredobject2,recoveredlight2,ESE] =rPIE_0926_two(dataall,step1,step2,loop,a,b,radius,radius2,phi,phi2,pos,pos2,data_probe,resolution,resolution2);
% 文件名前缀：由 steplength,radius,steplength2,radius2 四参数拼接(当前为 8,58,24,47 -> 8582447)
% 保存到 F:\dym\data\<日期>_<focus>_data\ 下，文件名为 8582447_recoveredobject.mat 等
filePrefix = sprintf('%d%d%d%d', steplength, radius, steplength2, radius2);
saveDataDir = fullfile(OUT_ROOT, SET_NAME);
if ~exist(saveDataDir,'dir'), mkdir(saveDataDir); end
save(fullfile(saveDataDir,[filePrefix,'_recoveredobject.mat']),'recoveredobject')
save(fullfile(saveDataDir,[filePrefix,'_recoveredlight.mat']),'recoveredlight')
save(fullfile(saveDataDir,[filePrefix,'_recoveredobject2.mat']),'recoveredobject2')
save(fullfile(saveDataDir,[filePrefix,'_recoveredlight2.mat']),'recoveredlight2')
save(fullfile(saveDataDir,[filePrefix,'_ESE.mat']),'ESE')

% ==================== ESE 收敛曲线: 画图 + 保存 ====================
% 美学参数与下方"期刊发表图参数集中配置区"(约第 407 行)同值; 该配置区在本段之后才执行,
% 所以这里先就地定义一份, 后面再赋值也是同样的数值, 不冲突。
plotFont      = 'Arial';
plotFontSize  = 25;      % 坐标轴 label
plotTickSize  = 12;      % 刻度 + legend
plotLineWidth = 1.0;
eseFigW = 20.0;          % 单面板画布(cm); 想与 30x24 大图同比例可改成 30/24
eseFigH = 15.0;

ese_v = double(ESE(:));  % 逐次迭代的平方误差
ese_x = (1:numel(ese_v))';

hESE = figure;
set(hESE,'Units','centimeters','Position',[2 2 eseFigW eseFigH],'Color','w');
hold on; grid on
hLine = plot(ese_x, ese_v, 'o-', 'LineWidth', plotLineWidth, 'MarkerSize', 3);
set(gca,'FontName',plotFont,'FontSize',plotTickSize,'LineWidth',plotLineWidth, ...
        'TickDir','out','Box','on');
% label 必须写在 set(gca,'FontSize',...) 之后, 否则字号会被坐标区字号覆盖
xlabel('Iteration','FontName',plotFont,'FontSize',plotFontSize);
ylabel('ESE','FontName',plotFont,'FontSize',plotFontSize);
xlim([ese_x(1) ese_x(end)]);
hold off

savefig(hESE, fullfile(saveDataDir,[filePrefix,'_ESE.fig']));
exportgraphics(hESE, fullfile(saveDataDir,[filePrefix,'_ESE.png']), ...
               'Resolution',300,'ContentType','image');
exportgraphics(hESE, fullfile(saveDataDir,[filePrefix,'_ESE.pdf']), ...
               'ContentType','vector');
fprintf('ESE: %d 次迭代, %.4f -> %.4f (降幅 %.1f%%), 已保存 %s\n', ...
        numel(ese_v), ese_v(1), ese_v(end), ...
        100*(ese_v(1)-ese_v(end))/ese_v(1), ...
        fullfile(saveDataDir,[filePrefix,'_ESE.png']));
