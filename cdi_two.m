%% cdi_two.m - 双通道 rPIE 重建（论文公开版，OLEN-D-26-03252）
%
% 用法一（推荐）：run_dataset('20251118_82_focus_4')
% 用法二：改下面 SET_NAME 后直接运行本脚本
%
% 输入：DATA_ROOT/SET_NAME/{set.txt, <k>/data/*.mat, <k>/background/*.mat}
% 输出：OUT_ROOT/SET_NAME/<prefix>_recoveredobject.mat 等 5 个文件
% -------------------------------------------------------------------------
if ~exist('SET_NAME','var')
    clear; clc; close all;
    DATA_ROOT = fullfile(pwd,'data');
    OUT_ROOT  = fullfile(pwd,'results');
    SET_NAME  = '20251118_82_focus_4';
end
if ~exist('RECON_LOOP','var'), RECON_LOOP = 100; end
if ~exist('RECON_GPU','var'),  RECON_GPU  = [];  end

path = fullfile(DATA_ROOT, SET_NAME);
assert(exist(path,'dir')==7, 'cdi_two:noData', '数据目录不存在: %s', path);
assert(exist(fullfile(path,'set.txt'),'file')==2, 'cdi_two:noSet', ...
       '缺少扫描位置文件: %s', fullfile(path,'set.txt'));

cfg = dataset_config(SET_NAME);
lambda  = cfg.lambda;
lambda2 = cfg.lambda2;
year    = cfg.year;

%% 几何参数（逐数据集查表，见 dataset_config.m）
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
resolution2 = lambda2*finallyz/2048/pixelsize;
deltx2=lambda2*finallyz/2048/pixelsize;
delty2=lambda2*finallyz/2048/pixelsize;
    

datapath = dir(path);    %%%%参考光斑与衍射图在同一目录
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


%% 数据读取与拼接
%%%% 逐曝光读取 data/ 与 background/，拼接到 M x N 探测器面
dataall = ptychography_stitchmat_singleBG(dir(path),M,N,65000) ;
if M == 2040
    dataall = dataall(:,1:2040,:); 
else
end
[~,~,size_data] = size(dataall);

 
% dataall = dataall(:,1:2048,:);
%%%% 重建前不逐帧显示（调试时可打开下面注释掉的循环）
% for i = 1:size_data
%     imagesc(log(dataall(:,:,i))); title(i); colorbar; pause(0.01)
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
Step = load(fullfile(path,'set.txt'));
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
loop = RECON_LOOP ;   %%%%迭代次数（run_dataset 可覆盖）
a = 0.75;    %%%%设置遗忘因子，用以影响迭代速度，0-1之间，过低会增加新预测的重要性，过高会增加当前分布的重要性
b = 0.6;
circleprobe=1;    %%%%猜测探针的半径

%%%%判断GPU是否可用
if isempty(RECON_GPU)
    use_gpu = exist('gpuDeviceCount','file') == 2 && gpuDeviceCount() > 0;
else
    use_gpu = logical(RECON_GPU);
end
fprintf('[cdi_two] %s: %dx%d, lambda %.0f/%.0f nm, GPU=%d, loop=%d\n', ...
        SET_NAME, M, N, lambda*1e9, lambda2*1e9, use_gpu, loop);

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
% 保存到 OUT_ROOT/SET_NAME/ 下，文件名前缀 = steplength+radius+steplength2+radius2
filePrefix = sprintf('%d%d%d%d', steplength, radius, steplength2, radius2);
[pathParent, pathName] = fileparts(path);
[~, dateName] = fileparts(pathParent);    % 日期文件夹名, 如 20251103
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
