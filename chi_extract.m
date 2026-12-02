%% chi_extract.m
% =========================================================================
% 从叠层(ptychography)重构得到的物函数 O_w / O_qw 反解 q 阶非线性极化率
%
% ---------------------------- 物理模型 -----------------------------------
% 线性通道(透射，光全程在介质内传播):
%       phi_w(r) = k0 * n_w(r) * L
% 非线性通道(q 阶，近共线、平面波泵浦):
%       E_qw(r) = C * E_w(r)^q * [ (1/n_qw) * chi^(q)(r) * F(r) ]
%       F(r)    = ( exp(i*Dk(r)*L) - 1 ) / ( i*Dk(r) )
%       Dk(r)   = q*k0*n_w(r) - k_q0*n_qw(r) = q*k0*( n_w(r) - n_qw(r) )
%
% 本重构已把 E_w^q 归入探针( P_qw = E_w^q，已单独验证 )，因此物函数 O_qw
% 中只剩方括号项：
%       O_qw(r) = C * (1/n_qw) * chi^(q)(r) * F(r)
%
% 反解(相对分布):
%       chi^(q)(r)  ∝  O_qw(r) * n_qw(r) / F(r)
% 说明: 若将来改用"探针未含 E_w^q(常数探针)"的重构结果，需把 useSqNorm 置
%       true，改成 chi ∝ O_qw/O_w^q * n_qw/F
%
% ---------------------------- 已知风险(留档) -------------------------------
% [1] 用 n_w0=1.660, n_q0=1.670, L=200um 时
%         Dk*L = -31.416 rad = -10*pi  (精确)
%     即 F(r) 落在 Maker 条纹零点附近，体项被完全抵消；此时 F 主要由
%     折射率扰动 delta_n 的贡献决定，|F| 数值小、对参数极敏感。
%     本脚本用 Fthr 掩膜掉 |F| 过小的像素并打印告警。
% [2] Dk = q*k0*(n_w - n_qw) 中的 n_qw(r) 由 n_w(r) 代入 Sellmeier 色散关系
%     求得(增量 n^2-1 按同一比例缩放, 无额外缩放因子)。注意 Dk 的常数项
%         Dk0 = q*k0*(n_w0 - n_q0)
%     完全由 n_w0 / n_q0 决定、与 r 无关；若 Dk0*L0 落在 pi 的整数倍上，
%     F(r) 会出现零线(见风险[1])。
% [3] phi_w 只给出 mod (lambda/L) 的折射率；本脚本以图像掩膜区均值为
%     参考，得到"相对扰动" delta_n，绝对 n 由 Sellmeier 名义值给出。
% =========================================================================

if ~exist('CHI_BATCH_MODE','var')
    clear; clc; close all;
end

%% ==================== 1. 配置区 ====================
% ---- 数据来源 ----
% DATA_ROOT / OUT_ROOT / SET_NAME 与 cdi_two.m 保持一致即可；
% 单独运行时用下面的默认值（改这三行）
if ~exist('DATA_ROOT','var'), DATA_ROOT = fullfile(pwd,'results'); end
if ~exist('OUT_ROOT','var'),  OUT_ROOT  = fullfile(pwd,'results'); end
if ~exist('SET_NAME','var'),  SET_NAME  = '20251118_82_focus_4'; end
if ~exist('pathdata','var')
    pathdata = fullfile(DATA_ROOT, SET_NAME);   % 须含 <prefix>_recovered*.mat
end
if ~exist('outDir','var')
    outDir = fullfile(OUT_ROOT, SET_NAME, 'figures');
end
if ~exist(outDir,'dir'), mkdir(outDir); end
outName  = 'chi';                                    % 诊断图输出文件名(保存在 pathdata)


% 相位展开方式(决定 phi_w, 进而影响 n_w / Dk / F)
unwrapMode   = 'sunwrap';% 'none'    : 不展开, 直接用 angle(O_w) 800-400
                          % 'matlab'  : MATLAB 自带 unwrap (二维: 先按列再按行)
                          % 'sunwrap' : sunwrap 整幅展开(幅值排序-多聚类算法) 800-266
                          % 'split'   : sunwrap 左右两半分别展开, 按接缝对齐后拼合
unwrapMagThr = 0;         % 仅 'sunwrap'/'split' 使用: 相对幅值阈值 [0,1], 默认 0
                          %   低幅值区相位不可靠时, 取 0.05~0.1 通常能改善展开
% ---- 波长: 由数据目录名自动判定 ----
%   目录名含 '82_focus_' -> 266nm (熔融石英, q=3, L=100um, 前缀 8582447)
%   其余                  -> 400nm (BBO     , q=2, L=300um, theta=29.2 deg, 前缀 9351870)
%   要强制指定: 把下面 if/else 换成 lambda2 = <值>;
if ~exist('lambda2','var')
    if contains(pathdata,'82_focus_')
        lambda2 = 266e-9;
    else
        lambda2 = 400e-9;
    end
end
lambda = 800e-9;

% ---- 裁剪范围(像素索引): 通用默认值 ----
%   各波长分支 / 各数据集内可覆盖
%   注意: 默认值必须写在分支之前, 否则会把分支内的覆盖值冲掉
if ~exist('x_8_s','var'), x_8_s = 1000; end   % O_w  行
if ~exist('x_8_e','var'), x_8_e = 1300; end
if ~exist('y_8_s','var'), y_8_s = 1000; end   % O_w  列
if ~exist('y_8_e','var'), y_8_e = 1300; end
if ~exist('x_2_s','var'), x_2_s = 1000; end   % O_qw 行
if ~exist('x_2_e','var'), x_2_e = 1600; end
if ~exist('y_2_s','var'), y_2_s = 1000; end   % O_qw 列
if ~exist('y_2_e','var'), y_2_e = 1600; end

isTHG = (round(lambda2*1e9) == 266);
if isTHG
    q   = 3;
    L0  = 100e-6;                 % 熔融石英厚度
    matName = 'SiO2';
    n_w0 = 1.453;                 % Sellmeier: 1.45332
    n_q0 = 1.500;                 % Sellmeier: 1.49970
    M_ccd = 2048; N_ccd = 2048; pixelsize = 11e-6; finallyz = 0.051;
    filePrefix = '8582447';       % mat 文件名前缀(与 cdi_two.m 读取约定一致)
    % 按具体数据目录覆盖裁剪范围(不同 focus 可不同，兼容 Windows/macOS 路径)
    if endsWith(pathdata,'20251024_82_focus_2_data')
        x_8_s = 1000; x_8_e = 1220;
        y_8_s = x_8_s; y_8_e = x_8_e;
        x_2_s = 1000; x_2_e = 1600;
        y_2_s = x_2_s; y_2_e = x_2_e;
    elseif endsWith(pathdata,'20251025_82_focus_2_data')
        x_8_s = 1000;x_8_e = 1250; 
        y_8_s = x_8_s;y_8_e = x_8_e; 
        x_2_s = 1000;x_2_e = 1600; 
        y_2_s = 1000;y_2_e = 1600; 
    elseif endsWith(pathdata,'20251118_82_focus_4_data')
        x_8_s = 1020;x_8_e = 1230; 
        y_8_s = x_8_s;y_8_e = x_8_e; 
        x_2_s = 1000;x_2_e = 1600; 
        y_2_s = 1000;y_2_e = 1600; 
    elseif endsWith(pathdata,'20251118_82_focus_5_data')
        x_8_s = 990;x_8_e = 1220; 
        y_8_s = x_8_s;y_8_e = x_8_e; 
        x_2_s = 1000;x_2_e = 1600; 
        y_2_s = 1000;y_2_e = 1600; 
    elseif endsWith(pathdata,'20251119_82_focus_1_data')
        x_8_s = 1020;x_8_e = 1240; 
        y_8_s = x_8_s;y_8_e = x_8_e; 
        x_2_s = 1000;x_2_e = 1600; 
        y_2_s = 1000;y_2_e = 1600; 
    elseif endsWith(pathdata,'20251119_82_focus_3_data')
        x_8_s = 1000;x_8_e = 1220; 
        y_8_s = x_8_s;y_8_e = x_8_e; 
        x_2_s = 1000;x_2_e = 1600; 
        y_2_s = x_2_s;y_2_e = x_2_e; 
    end
    profRow    = 430;               % 剖面所在行(像素, y = plot_400(430))
else
    q   = 2;
    L0  = 300e-6;                 % BBO 厚度
    matName = 'BBO';
    unwrapMode = 'none';         % BBO: 不做 sunwrap, 直接用 angle 出图
    thetaPM = 29.2;               % BBO Type-I 相位匹配切割角 (deg)
    n_w0 = idxMaterial('BBO', lambda);      % Eimerl n_o(800nm) = 1.660554
    n_q0 = idxBBO_e(lambda2, thetaPM);      % Eimerl n_e(400nm, 29.2deg) = 1.660510
    M_ccd = 2040; N_ccd = 2048; pixelsize = 6.5e-6; finallyz = 0.065;
    filePrefix = '9351870';       % mat 文件名前缀(与 cdi_two.m 读取约定一致)
if ~exist('x_8_s','var'), x_8_s = 1000; end
    if ~exist('x_8_e','var'), x_8_e = 1300; end
    if ~exist('y_8_s','var'), y_8_s = 1000; end
    if ~exist('y_8_e','var'), y_8_e = 1300; end
    if ~exist('x_2_s','var'), x_2_s = 1000; end
    if ~exist('x_2_e','var'), x_2_e = 1600; end
    if ~exist('y_2_s','var'), y_2_s = 1000; end
    if ~exist('y_2_e','var'), y_2_e = 1600; end
    profRow    = 61;
end



% (裁剪范围已在上面设默认、并在各分支内覆盖; 此处不能再赋值, 否则会冲掉覆盖值)




% 说明: n_qw(r) 不使用线性缩放因子, 而是把 n_w(r) 直接代入 Sellmeier 色散
%       关系求解(见第 5 节)。映射只需材料在两个波长处的名义折射率
%       n_w0 / n_q0, 它们由材料与相位匹配角确定, 不是可调参数。

% ---- 反解与掩膜 ----
useSqNorm = false;     % false: chi ∝ O_qw           (默认; O_qw 已只含方括号项)
                       % true : chi ∝ O_qw / O_w^q   (仅当重构未把 E_w^q 归入探针时)
% 掩膜模式(可选的数据有效性筛选，不是 chi 公式的一部分)：
%   'none' : 不筛选，chi 全图有值 -> 0 个 NaN (默认)
%   'amp'  : 只掩无光区           -> 82667 个 NaN (22.9%)
%   'ampf' : 幅值 + |F| 阈值      -> 84139 个 NaN (23.29%)
maskMode  = 'none';      % 不掩膜(0 个 NaN), 保留 (b) 图全视野结构不缺失
ampThr    = 0.1;       % 幅值掩膜阈值(相对各自最大值)
FthrRel   = 1e-2;      % |F| 掩膜阈值(相对 |F| 中位数)，避免除零/放大噪声



% ---- 绘图参数 ----
plotFont      = 'Arial';
plotFontSize  = 22;      % 坐标轴 label
plotTickSize  = 16;      % 坐标轴刻度
plotCbTick    = 14;      % colorbar 刻度
plotTitleSize = 22;      % 子图标题
plotLineWidth = 1.0;
plotFigWidth  = 34.0;    % 图片宽(cm)
plotFigHeight = 34.0;    % 图片高(cm)

%% ==================== 2. 读取物函数 ====================
f_w = fullfile(pathdata,[filePrefix,'_recoveredobject.mat']);
if exist(f_w,'file') ~= 2
    f_w = fullfile(pathdata,[filePrefix,'_800_ob.mat']);
end
f_q = fullfile(pathdata,[filePrefix,'_recoveredobject2.mat']);
if exist(f_q,'file') ~= 2
    f_q = fullfile(pathdata,[filePrefix,sprintf('_%d_ob.mat', round(lambda2*1e9))]);
end
assert(exist(f_w,'file')==2, '未找到文件: %s', f_w);
assert(exist(f_q,'file')==2, '未找到文件: %s', f_q);

S1 = load(f_w);  S2 = load(f_q);
o_800_full = pickVar(S1,'recoveredobject');
o_400_full = pickVar(S2,'recoveredobject2');
o_800_full = double(gather(o_800_full));
o_400_full = double(gather(o_400_full));

[nw_r,nw_c] = size(o_800_full);
[nq_r,nq_c] = size(o_400_full);
assert(x_8_e<=nw_r && y_8_e<=nw_c, 'O_w 裁剪范围超界(实际 %dx%d)', nw_r, nw_c);
assert(x_2_e<=nq_r && y_2_e<=nq_c, 'O_qw 裁剪范围超界(实际 %dx%d)', nq_r, nq_c);

o_800 = o_800_full(x_8_s:x_8_e, y_8_s:y_8_e);
o_400 = o_400_full(x_2_s:x_2_e, y_2_s:y_2_e);

%% ==================== 3. 网格与坐标 ====================
resolution  = lambda *finallyz/M_ccd/pixelsize;
resolution2 = lambda2*finallyz/M_ccd/pixelsize;

[n_400_x,~] = size(o_400);
[n_800_x,~] = size(o_800);
plot_400 = linspace(-(n_400_x-1)/2,(n_400_x-1)/2,n_400_x)*resolution2*1e6;  % um
plot_800 = linspace(plot_400(1),plot_400(end),n_800_x);                      % um

[M8x,M8y] = meshgrid(plot_800, plot_800);
[M4x,M4y] = meshgrid(plot_400, plot_400);

% O_w 插值到 O_qw 网格(复数需实部/虚部分别插值)
o8i = interp2(M8x,M8y,real(o_800),M4x,M4y,'linear',0) ...
    + 1i*interp2(M8x,M8y,imag(o_800),M4x,M4y,'linear',0);

% 展开方式由配置区的 unwrapMode / unwrapMagThr 决定(见文件开头"相位展开方式")
% 注：BBO 样品存在不透明分支将透明晶体隔断，直接 sunwrap 会跨越低幅值噪区产生
%     2*pi 跳跃；因此 BBO 分支按透明晶体参考区圆平均居中包裹相位后再线性去斜坡。
if ~isTHG
    unwrapped_800 = angle(o_800);
else
    % 依赖检查: sunwrap.m 是第三方参考实现(见 NOTICE.md), 缺失时给出可操作的提示
    if ~exist('sunwrap', 'file') && any(strcmpi(unwrapMode, {'sunwrap', 'full', 'split'}))
        error('chi_extract:noSunwrap', [ ...
            'unwrapMode = ''%s'' requires sunwrap.m, which is not on the MATLAB path.\n' ...
            'Options: (a) add sunwrap.m from this repository (see NOTICE.md for its\n' ...
            'copyright and the citation to use); (b) set unwrapMode = ''matlab'' to use\n' ...
            'the built-in unwrap (results differ slightly); (c) set unwrapMode = ''none''.'], ...
            unwrapMode);
    end
    switch lower(unwrapMode)
        case 'none'                 % 不展开, 直接用缠绕相位
            unwrapped_800 = angle(o_800);
        case 'matlab'               % MATLAB 自带 unwrap (二维: 先按列再按行)
            unwrapped_800 = unwrap(unwrap(angle(o_800),[],1),[],2);
        case {'sunwrap','full'}     % sunwrap 整幅展开('full' 为兼容别名)
            unwrapped_800 = sunwrap(o_800, unwrapMagThr);
        case 'split'                % sunwrap 左右两半分别展开后拼合
            nHalf = floor(size(o_800,2)/2);
            uL = sunwrap(o_800(:,1:nHalf),     unwrapMagThr);
            uR = sunwrap(o_800(:,nHalf+1:end), unwrapMagThr);
            % 两半各自展开的绝对相位任意(只差整数个 2*pi), 按接缝相邻两列对齐
            dSeam = median(uL(:,end) - uR(:,1));
            kSeam = round(dSeam/(2*pi));
            uR    = uR + kSeam*2*pi;
            unwrapped_800 = [uL, uR];
            fprintf('split 展开: 接缝对齐 %+d * 2*pi (残余 %.3f rad)\n', ...
                    kSeam, dSeam - kSeam*2*pi);
        otherwise
            error('未知 unwrapMode: %s', unwrapMode);
    end
end

phi8i = interp2(M8x,M8y,unwrapped_800,M4x,M4y,'linear');

%% ==================== 4. 掩膜 ====================
aw = abs(o8i);  aq = abs(o_400);
mask = (aw > ampThr*max(aw(:))) & (aq > ampThr*max(aq(:)));

%% ==================== 5. n_w(r) -> n_qw(r) -> Dk(r) ====================
% 采用均匀名义厚度 L_* = L0 作为柱平均等效介质表征：将表面台阶光程变化归入
% n_w(r) 与 n_qw(r)，并在下方与显式局域厚度模型 L_local(r) 做定量一致性自检。
k0 = 2*pi/lambda;

% Sellmeier 名义值(SiO2 采用 Malitson；BBO 采用 Eimerl 1987 Type-I o+o->e)
n_w_sell = idxMaterial(matName, lambda);
if isTHG
    n_q_sell = idxMaterial(matName, lambda2);
else
    n_q_sell = idxBBO_e(lambda2, thetaPM);
end
n_w0 = n_w_sell;
n_q0 = n_q_sell;

% 从 O_w 展开相位去除平坦基底/透明晶体线性斜坡并锚定至参考平面
if isTHG
    refMask = ((M4x >= 60 & M4x <= 160 & M4y >= -70 & M4y <= 30) | ...
               (M4x >= -155 & M4x <= -100 & M4y >= 30 & M4y <= 95)) & mask;
else
    refMask = ((M4x >=  100 & M4x <=  450 & M4y >= -500 & M4y <= -250) | ...
               (M4x >=  200 & M4x <=  500 & M4y >=  150 & M4y <=  450) | ...
               (M4x >= -500 & M4x <= -250 & M4y >= -150 & M4y <=  100) | ...
               (M4x >= -500 & M4x <= -250 & M4y >=  320 & M4y <=  520)) & mask;
end
if nnz(refMask) < 100
    refMask = mask;
end
if ~isTHG
    % BBO 透明晶体参考区圆平均居中，避开 ±pi 割线
    phi8_ref0 = angle(mean(exp(1i * angle(o8i(refMask)))));
    phi8i     = angle(o8i .* exp(-1i * phi8_ref0));
end
A_tilt      = [ones(nnz(refMask),1), M4x(refMask), M4y(refMask)];
c_tilt      = A_tilt \ phi8i(refMask);
phi_plane   = c_tilt(1) + c_tilt(2)*M4x + c_tilt(3)*M4y;
phi8_detilt = phi8i - phi_plane;

dn_w = phi8_detilt / (k0*L0);
n_w  = n_w0 + dn_w;

% 由 n_w(r) 按 Sellmeier 色散关系计算 n_qw(r)：
%   折射率增量 (n^2-1) 正比于极化率密度, 设它在两个波长上按同一比例变化, 则
%       (n_qw^2-1)/(n_q0^2-1) = (n_w^2-1)/(n_w0^2-1)
%   反解即得 n_qw(r), 不需要额外的缩放因子。
n_q = sqrt( 1 + (n_q0^2-1).*(n_w.^2-1)/(n_w0^2-1) );
dispRatio = n_w0*(n_q0^2-1)/(n_q0*(n_w0^2-1));   % 等效斜率, 仅供打印参考

Dk = q*k0*(n_w - n_q);                       % rad/m
% 无 Dk->0 除零奇点的等价解析形式: (exp(i*Dk*L)-1)/(i*Dk) = L * exp(i*Dk*L/2) * sinc(Dk*L/2)
F  = L0 * exp(1i*Dk*L0/2) .* sinc_rad(Dk*L0/2);

% 与显式局域厚度表面浮雕模型 L_local(r) = L0 + dh(r) 的交叉自检
if isTHG
    dh_local     = phi8_detilt / (k0 * (n_w0 - 1));
    L_local      = L0 + dh_local;
    Dk_nom       = q * k0 * (n_w0 - n_q0);
    F_local      = L_local .* exp(1i * Dk_nom * L_local / 2) .* sinc_rad(Dk_nom * L_local / 2);
    dargF_models = angle(F ./ F_local);
    dargF_models = angle(exp(1i * (dargF_models - median(dargF_models(mask)))));
end

%% ==================== 6. 反解 chi^(q)(r) ====================
if useSqNorm
    base = o_400./(o8i.^q);
else
    base = o_400;
end
chi = base .* n_q ./ F;

Fmed = median(abs(F(mask)));
switch lower(maskMode)
    case 'none', good = true(size(mask));                    % 不掩膜
    case 'amp',  good = mask;                                % 只掩无光区
    case 'ampf', good = mask & (abs(F) > FthrRel*Fmed);      % 幅值 + |F| 阈值
    otherwise,   error('未知 maskMode: %s', maskMode);
end

% 全局常数相位规范化：将平坦基底参考区的圆平均相位归零 (吸收进未定常数 C_q)
refGauge = refMask & good;
if ~any(refGauge(:)), refGauge = refMask; end
phiChiRef = angle(mean(exp(1i * angle(chi(refGauge))), 'omitnan'));
chi = chi * exp(-1i * phiChiRef);
chi(~good) = NaN;

% 额外相位(与 F 为常数时的 arg(chi) 等价)：arg O_qw - q*arg O_w
extraPh = angle(o_400) - q*angle(o8i);
extraPh(~good) = NaN;

%% ==================== 7. 诊断输出 ====================
fprintf('\n================ chi 反解诊断 ================\n');
fprintf('数据目录: %s\n', pathdata);
fprintf('材料: %s | q = %d | lambda2 = %g nm | L0 = %.1f um\n', ...
        matName, q, lambda2*1e9, L0*1e6);
fprintf('名义折射率(代码): n_w0 = %.6f, n_q0 = %.6f\n', n_w0, n_q0);
fprintf('Sellmeier 计算值 : n_w  = %.6f, n_q  = %.6f\n', n_w_sell, n_q_sell);
fprintf('Sellmeier 映射等效斜率 = %.5f\n', dispRatio);
fprintf('---------------------------------------------\n');
Dk_nom = q*k0*(n_w0 - n_q0);
fprintf('Dk 名义值     = %.4e rad/m\n', Dk_nom);
fprintf('Dk*L0 名义值  = %.3f rad = %.4f * pi ; |sin(DkL/2)| = %.3f ; |F0|/L0 = %.4f\n', ...
        Dk_nom*L0, Dk_nom*L0/pi, abs(sin(Dk_nom*L0/2)), abs(sinc_rad(Dk_nom*L0/2)));
if abs(Dk_nom) > 1e-6
    fprintf('相干长度      = %.2f um\n', pi/abs(Dk_nom)*1e6);
else
    fprintf('相干长度      = Inf (精确相位匹配)\n');
end
if isTHG
    topMask = (M4x >= -140 & M4x <= 140 & M4y >= -155 & M4y <= -115) & mask;
    armMask = (M4x >= -55  & M4x <= -15 & M4y >= -60  & M4y <= 100)  & mask;
    if nnz(topMask) > 50 && nnz(armMask) > 50
        fprintf('去斜坡后反演台阶高度: cross-top = %.1f nm | cross-arm = %.1f nm\n', ...
                median(dh_local(topMask))*1e9, median(dh_local(armMask))*1e9);
    end
    fprintf('均匀 L_* vs 局域 L_local(r) arg(F) 全视野残差 RMS = %.4f rad\n', ...
            std(dargF_models(mask)));
end
fprintf('---------------------------------------------\n');
fprintf('Dk(r) 范围    = [%.4e, %.4e] rad/m (扰动幅度 %.3e)\n', ...
        min(Dk(mask)), max(Dk(mask)), max(Dk(mask))-min(Dk(mask)));
fprintf('|F| 中位数    = %.4f um ; 范围 = [%.4f, %.4f] um\n', ...
        Fmed*1e6, min(abs(F(mask)))*1e6, max(abs(F(mask)))*1e6);
fprintf('掩膜(幅值)    = %d / %d (%.1f%%)\n', nnz(mask), numel(mask), 100*nnz(mask)/numel(mask));
fprintf('有效像素      = %d / %d (maskMode = %s)\n', nnz(good), numel(good), maskMode);
if abs(Dk_nom*L0) >= pi && abs(sin(Dk_nom*L0/2)) < 0.15
    fprintf(['[告警] |sin(Dk*L0/2)| < 0.15, 工作点接近 Maker 零点 -> 体项被抵消,\n' ...
             '       F 由 delta_n 主导, 结果对 n 取值极敏感(见文件头风险[1])\n']);
end
fprintf('---------------------------------------------\n');
fprintf('|chi| 均值 = %.4e ; 变异系数 std/mean = %.4f\n', ...
        mean(abs(chi(good))), std(abs(chi(good)))/mean(abs(chi(good))));
fprintf('chi 相位范围 = [%.3f, %.3f] rad\n', ...
        min(angle(chi(good))), max(angle(chi(good))));
fprintf('=============================================\n\n');

%% ==================== 8. 绘图 ====================
% 量级换算：把 10^n 并进标题，避免 colorbar 指数标与相邻面板标题重叠
FScale = 1e6;                                   % m -> um
chiMed = median(abs(chi(good)));                % |chi| 归一化参考(rel.)

% 面板定义：{数据, 标题}，按物理链条排列
%   第一行 基频通道  : |O_w| -> arg O_w -> n_w
%   第二行 谐波通道  : |O_qw| -> arg O_qw -> n_qw
%   第三行 调制与结果: |F| -> |chi| -> arg chi
P = { ...
    abs(o8i),              '$|O_{\omega}|$'; ...
    phi8i,                 '$\varphi_{\omega}$ (rad)'; ...
    n_w,                   '$n_{\omega}$'; ...
    abs(o_400),            sprintf('$|O_{%d\\omega}|$', q); ...
    angle(o_400),          sprintf('$\\arg O_{%d\\omega}$ (rad)', q); ...
    abs(n_q),              sprintf('$n_{%d\\omega}$', q); ...
    abs(F)*FScale,         '$|F|$ ($\mu$m)'; ...
    abs(chi),              sprintf('$|\\chi^{(%d)}|$ (rel.)', q); ...
    angle(chi),            sprintf('$\\arg\\chi^{(%d)}$ (rad)', q)};

figure
set(gcf,'Units','centimeters','Position',[2 2 plotFigWidth plotFigHeight],'Color','w');
tiledlayout(3,3,'TileSpacing','compact','Padding','compact');
colormap(jet);

for ii = 1:9
    nexttile;
    imagesc(plot_400,plot_400,P{ii,1}); axis image;
    set(gca,'FontName',plotFont,'FontSize',plotTickSize, ...
            'LineWidth',plotLineWidth,'TickDir','out','Box','on');
    cb = colorbar;
    set(cb,'FontName',plotFont,'FontSize',plotCbTick,'LineWidth',plotLineWidth);
    row = ceil(ii/3);  col = mod(ii-1,3)+1;
    % 只在左列加 ylabel、底行加 xlabel，其余仅保留刻度线(节省版面)
    if col == 1
        ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
    else
        set(gca,'YTickLabel',[]);
    end
    if row == 3
        xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
    else
        set(gca,'XTickLabel',[]);
    end
    title(P{ii,2},'Interpreter','latex','FontSize',plotTitleSize);
end

%% ==================== 9. 保存 ====================
% save(fullfile(pathdata,[outName,'.mat']), ...
%      'chi','Dk','F','n_w','n_q','dn_w','phi8i','o8i','o_400', ...
%      'plot_400','plot_800','q','L0','n_w0','n_q0','dispRatio','mask','good');
% savefig(gcf,fullfile(pathdata,[outName,'.fig']));
set(findall(gcf,'Type','Axes'),'Toolbar',[]);
exportgraphics(gcf,fullfile(pathdata,[outName,'.png']),'Resolution',300,'ContentType','image');
% exportgraphics(gcf,fullfile(pathdata,[outName,'.pdf']),'ContentType','vector');
% print(gcf,fullfile(pathdata,outName),'-depsc2','-vector');
% fprintf('已保存: %s\n', fullfile(pathdata,[outName,'.mat']));
% fprintf('已保存: %s\n', fullfile(pathdata,[outName,'.png / .pdf / .eps / .fig']));

%% ==================== 10. 图4: n_qw / arg(chi) 空间分布 + 同位置剖面 + CNR ====================
% (a) n_qw 空间分布        (b) arg(chi) 空间分布      —— 同一视野、同一坐标
% (c) 同一行(默认第 430 行)的剖面对比: 左轴 n_qw(平滑), 右轴 arg(chi)(圆平均平滑)
% (d) 对称无缠绕局部偏离度 CNR:
%       标量 n_qw : d = |n_qw - mu_B|
%       相位 arg  : d = |wrap(arg - circmean_B)|
%       CNR_dev   = |mu_D(d) - mu_B(d)| / sigma_B(d)
outName4   = 'Fig5_nq_chi_compare';        % 输出文件名
fig4Width  = 28.0;              % 图宽 (cm)
fig4Height = 24.0;              % 图高 (cm)

smoothSpan = 5;                 % 剖面平滑窗口(像素, 移动平均)
profLineWidth = 2.0;            % 剖面曲线线宽(比色图边框粗, 便于看清)
profLineColor = [0.85 0.85 0.85];  % (a) 图剖面切线的颜色(偏灰白, 模拟半透明)
cnrPrintDetail = false;         % CNR 打印开关

% ---- 两张待比较的参数图 ----
Xn    = n_q;                    % 有效折射率(实)
Xc    = angle(chi);             % 相对非线性极化率相位 arg(chi)
valid = isfinite(Xn) & isfinite(Xc);

% ---- 定义代表性缺陷 ROI 与附近平坦基底背景 ROI (远离刻蚀陡壁 / 不透明分支) ----
defectBoxes = [];
bgBoxesPrim = [];
if isTHG
    defectBoxes = [ ...
        24,   42, -50, -24; ... % D1: 右上 V 形斜划痕
        32,   52,  70,  90; ... % D2: 右下圆缺陷 1 (穿过 y=77.7 um 剖面)
       114,  136,  58,  80; ... % D3: 右下圆缺陷 2 (靠近 y=77.7 um 剖面)
        90,  108, 130, 148; ... % D4: 右下角圆缺陷 3
      -142, -104, 116, 130  ... % D5: 左下弧形划痕
    ];
    bgReplicates = { ...
        [  65,  95, -55, -25;   85, 115, -55, -25;   65,  95, -35,  -5;   85, 115, -35,  -5;   75, 105, -70, -40], ...
        [  68,  98,  65,  95;   68,  98,  45,  75;   68,  98,  85, 115;   78, 108,  25,  55;   58,  88,  25,  55], ...
        [ 108, 138,  15,  45;   72, 102,  45,  75;   72, 102,  75, 105;  112, 142,  95, 125;  138, 168,  15,  45], ...
        [  52,  82, 125, 155;   52,  82, 105, 135;  120, 150, 125, 155;  120, 150, 105, 135;   60,  90,  95, 125], ...
        [-155,-115,  68,  98; -155,-115,  50,  80; -145,-105,  62,  92; -165,-125,  68,  98; -135,-100,  72, 102]  ...
    };
else
    defectBoxes = [ ...
       346,  382, -496, -460; ... % D1: 右上透明晶体点缺陷 (靠近 y=-470.6 um 剖面)
       512,  548,  -28,   10; ... % D2: 右侧透明晶体点缺陷
       124,  158,  394,  428; ... % D3: 右下斜划痕/分支延伸缺陷
       338,  376,  486,  522; ... % D4: 右下角透明晶体点缺陷
      -432, -398,   20,   54  ... % D5: 左侧透明晶体点缺陷
    ];
    bgReplicates = { ...
        [ 260, 315, -510, -455;  260, 315, -450, -395;  420, 475, -510, -455;  420, 475, -450, -395;  340, 395, -430, -375], ...
        [ 420, 475,  -40,   15;  420, 475,   25,   80;  440, 495,  -95,  -40;  380, 435,   15,   70;  455, 510,   40,   95], ...
        [ 195, 250,  380,  435;  195, 250,  320,  375;  195, 250,  440,  495;  255, 310,  380,  435;  255, 310,  320,  375], ...
        [ 250, 305,  470,  525;  250, 305,  410,  465;  415, 470,  470,  525;  415, 470,  410,  465;  335, 390,  415,  470], ...
        [-515,-460,   10,   65; -515,-460,  -50,    5; -515,-460,   70,  125; -445,-390,  -65,  -10; -375,-320,  -45,   10]  ...
    };
end

nC = size(defectBoxes, 1);
cnrN = nan(nC, 1);  cnrN_sd = nan(nC, 1);
cnrC = nan(nC, 1);  cnrC_sd = nan(nC, 1);
bgBoxesPrim = nan(nC, 4);
for k = 1:nC
    D = boxMask(M4x, M4y, defectBoxes(k,:)) & valid;
    reps = bgReplicates{k};
    bgBoxesPrim(k,:) = reps(1,:);
    cN_rep = nan(size(reps,1), 1);
    cC_rep = nan(size(reps,1), 1);
    for j = 1:size(reps,1)
        B = boxMask(M4x, M4y, reps(j,:)) & valid;
        if nnz(D) < 5 || nnz(B) < 20, continue; end
        cN_rep(j) = devCnrScalar(Xn, D, B);
        cC_rep(j) = devCnrPhase(Xc, D, B);
    end
    cnrN(k)    = mean(cN_rep, 'omitnan');
    cnrN_sd(k) = std(cN_rep, 0, 'omitnan');
    cnrC(k)    = mean(cC_rep, 'omitnan');
    cnrC_sd(k) = std(cC_rep, 0, 'omitnan');
end

okC = isfinite(cnrN) & isfinite(cnrC);
defectBoxes = defectBoxes(okC,:);
if ~isempty(bgBoxesPrim), bgBoxesPrim = bgBoxesPrim(okC,:); end
cnrN = cnrN(okC);   cnrN_sd = cnrN_sd(okC);
cnrC = cnrC(okC);   cnrC_sd = cnrC_sd(okC);
nC = numel(cnrN);

fprintf('\n---- 图5 对称局部偏离度 CNR (均值 +- 标准差) ----\n');
fprintf('%5s | %16s | %16s\n', '缺陷', 'CNR(n_qw)', 'CNR(arg chi)');
for k = 1:nC
    fprintf('%5d | %7.3f +- %5.3f | %7.3f +- %5.3f\n', ...
            k, cnrN(k), cnrN_sd(k), cnrC(k), cnrC_sd(k));
end
if ~isempty(cnrN)
    fprintf('均值: n_qw %.3f | arg(chi) %.3f ; arg(chi) 更高的缺陷 %d / %d\n', ...
            mean(cnrN), mean(cnrC), nnz(cnrC > cnrN), numel(cnrN));
end

% ---- 出图 ----
% (a)/(b) 的 title 与 (d) 的 legend 共用同一组标签, 保证两者一致;
lblN   = sprintf('$n_{%d\\omega}^{\\mathrm{eff}}$', q);
lblChi = sprintf('$\\arg \\widetilde{\\chi}^{(%d)}$', q);

hFig5 = figure;
set(hFig5,'Units','centimeters','Position',[2 2 fig4Width fig4Height],'Color','w');
colormap(hFig5, jet);

% (a) n_qw
axA = subplot(2,2,1);
imagesc(plot_400,plot_400,Xn); axis image;
clim(prctile(Xn(valid), [1, 99.5]));
set(gca,'FontName',plotFont,'FontSize',plotTickSize,'LineWidth',plotLineWidth, ...
        'TickDir','out','Box','on');
cb = colorbar; set(cb,'FontName',plotFont,'FontSize',plotCbTick,'LineWidth',plotLineWidth);
xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
title(lblN,'Interpreter','latex','FontSize',plotTitleSize);
text(axA, -0.16, 1.05, '(a)', 'Units','normalized', 'FontName',plotFont, 'FontSize',18, 'FontWeight','bold');
hold on
plot(plot_400,ones(n_400_x)*plot_400(profRow),'k--','LineWidth',2)

% (b) arg(chi)
axB = subplot(2,2,2);
imagesc(plot_400,plot_400,Xc); axis image;
clim([-pi, pi]);
set(gca,'FontName',plotFont,'FontSize',plotTickSize,'LineWidth',plotLineWidth, ...
        'TickDir','out','Box','on');
cb = colorbar; set(cb,'FontName',plotFont,'FontSize',plotCbTick,'LineWidth',plotLineWidth);
xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','FontSize',plotFontSize);
title(lblChi,'Interpreter','latex','FontSize',plotTitleSize);
text(axB, -0.16, 1.05, '(b)', 'Units','normalized', 'FontName',plotFont, 'FontSize',18, 'FontWeight','bold');

% ---- (b) 绘制白色虚线缺陷 ROI 框 (1--5) 与黑色点线代表性背景框 (B1--B5) ----
hold(axB,'on');
spanFOV = plot_400(end) - plot_400(1);
offD = 0.012 * spanFOV;
for k = 1:nC
    lims = defectBoxes(k,:);
    drawRectBox(axB, lims, 'w', '--', 1.5);
    % 若主背景框紧邻当前缺陷正上方(如 D3/B3, D5/B5), 则将缺陷编号放于框下侧避让
    if ~isempty(bgBoxesPrim) && abs(0.5*(bgBoxesPrim(k,1)+bgBoxesPrim(k,2)) - 0.5*(lims(1)+lims(2))) < 25 ...
            && bgBoxesPrim(k,4) <= lims(3) && (lims(3) - bgBoxesPrim(k,4)) < 25
        ty = lims(4) + offD;  va = 'top';
    elseif lims(3) - offD < plot_400(1) + 0.08 * spanFOV
        ty = lims(4) + offD;  va = 'top';
    else
        ty = lims(3) - offD;  va = 'bottom';
    end
    text(axB, 0.5*(lims(1)+lims(2)), ty, num2str(k), 'FontName',plotFont, ...
         'FontSize',plotTickSize-1,'FontWeight','bold','Color','k','BackgroundColor','w', ...
         'HorizontalAlignment','center','VerticalAlignment',va,'Margin',1);
    if ~isempty(bgBoxesPrim)
        blims = bgBoxesPrim(k,:);
        drawRectBox(axB, blims, 'k', ':', 1.4);
        if blims(3) - offD < plot_400(1) + 0.08 * spanFOV
            bty = blims(4) + offD; bva = 'top';
        else
            bty = blims(3) - offD; bva = 'bottom';
        end
        text(axB, 0.5*(blims(1)+blims(2)), bty, sprintf('B%d', k), 'FontName',plotFont, ...
             'FontSize',plotTickSize-4,'FontWeight','bold','Color','k','BackgroundColor','w', ...
             'HorizontalAlignment','center','VerticalAlignment',bva,'Margin',1);
    end
end
hold(axB,'off');

% (c) 同一条剖面对比(左轴 n_qw, 右轴 arg chi; SiO2 取负号对齐变化方向, BBO 不取负)
axC = subplot(2,2,3); hold on
yyaxis left
plot(plot_400, movmean(Xn(profRow,:),smoothSpan,'omitnan'), '-', 'LineWidth',profLineWidth);
yyaxis right
if isTHG
    plot(plot_400, -movmean(Xc(profRow,:),smoothSpan,'omitnan'), '-', 'LineWidth',profLineWidth);
else
    plot(plot_400, movmean(Xc(profRow,:),smoothSpan,'omitnan'), '-', 'LineWidth',profLineWidth);
end
set(gca,'FontName',plotFont,'FontSize',plotTickSize,'LineWidth',plotLineWidth, ...
        'TickDir','out','Box','on');
grid on; hold off
xlim([plot_400(1),plot_400(end)])
% 注意: xlabel 必须写在 set(gca,'FontSize',...) 之后, 否则字号会被坐标区字号覆盖(变小)
xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','FontSize',25);
% SiO2 左轴 3 位小数(1.503 量级, 避免顶行与 (c) 重叠) / BBO 4 位小数(1.6605 量级)
yyaxis left;
if isTHG
    ytickformat('%.3f');
else
    ytickformat('%.4f');
end
yyaxis right; ytickformat('%.1f');
yyaxis left;
text(axC, -0.14, 1.08, '(c)', 'Units','normalized', 'FontName',plotFont, 'FontSize',18, 'FontWeight','bold');

% (d) CNR (+-1 std across nearby clean flat-substrate background ROIs)
axD = subplot(2,2,4);
hBar = bar([cnrN cnrC]);
hold on
if any(cnrN_sd > 0) || any(cnrC_sd > 0)
    errorbar(hBar(1).XEndPoints, cnrN, cnrN_sd, 'k', 'LineStyle','none', 'LineWidth',1.3, 'CapSize',4);
    errorbar(hBar(2).XEndPoints, cnrC, cnrC_sd, 'k', 'LineStyle','none', 'LineWidth',1.3, 'CapSize',4);
end
hold off
set(gca,'FontName',plotFont,'FontSize',plotTickSize,'LineWidth',plotLineWidth, ...
        'TickDir','out','Box','on','XTick',1:numel(cnrN));
ymaxD = max([cnrN + cnrN_sd; cnrC + cnrC_sd]);
ylim([0, ymaxD * 1.15]);
xlabel('defect index','FontName',plotFont,'FontSize',plotFontSize);
ylabel('CNR','FontName',plotFont,'FontSize',plotFontSize);
lgD = legend({lblN, lblChi}, 'Interpreter','latex', ...
       'FontName',plotFont,'FontSize',plotTickSize,'Location','northeast');
lgD.ItemTokenSize = [28, 14];
text(axD, -0.16, 1.05, '(d)', 'Units','normalized', 'FontName',plotFont, 'FontSize',18, 'FontWeight','bold');
grid on

% ---- 保存 ----
if ~exist('outPdf4_path','var')
    outPdf4_path = fullfile(outDir, [outName4, '.pdf']);
end
set(findall(hFig5,'Type','Axes'),'Toolbar',[]);
drawnow;
exportgraphics(hFig5, outPdf4_path, 'Resolution', 300);
savefig(hFig5, fullfile(outDir, [outName4, '.fig']));
fprintf('已保存: %s (.fig / .pdf)\n', fullfile(outDir, outName4));

%% ==================== 局部函数 ====================
function m = boxMask(Xgrid, Ygrid, lims)
    m = (Xgrid >= lims(1)) & (Xgrid <= lims(2)) & (Ygrid >= lims(3)) & (Ygrid <= lims(4));
end

function cnr = devCnrScalar(Z, D, B)
    d = abs(Z - mean(Z(B)));
    cnr = abs(mean(d(D)) - mean(d(B))) / std(d(B), 0);
end

function cnr = devCnrPhase(ph, D, B)
    ref = angle(mean(exp(1i * ph(B))));
    d   = abs(angle(exp(1i * (ph - ref))));
    cnr = abs(mean(d(D)) - mean(d(B))) / std(d(B), 0);
end

function v = pickVar(S,name)
    if isfield(S,name)
        v = S.(name);
    else
        fns = fieldnames(S);
        warning('mat 中未找到 %s，改用第一个变量 %s', name, fns{1});
        v = S.(fns{1});
    end
end

function n = idxMaterial(name, lam)
% 材料折射率(波长单位 m)，用于自检打印
    l2 = (lam*1e6)^2;    % -> um^2
    switch upper(name)
        case 'BBO'   % Eimerl et al., n_o
            n = sqrt(2.7359 + 0.01878/(l2-0.01822) - 0.01354*l2);
        case 'SIO2'  % Malitson
            n = sqrt(1 + 0.6961663*l2/(l2-0.0684043^2) ...
                       + 0.4079426*l2/(l2-0.1162414^2) ...
                       + 0.8974794*l2/(l2-9.896161^2));
        otherwise
            n = NaN;
    end
end

function ne_th = idxBBO_e(lam, theta_deg)
% BBO Type-I 非寻常光折射率 n_e(lam, theta), Eimerl et al. (1987)
    l2 = (lam*1e6)^2;
    no = sqrt(2.7359 + 0.01878/(l2-0.01822) - 0.01354*l2);
    ne = sqrt(2.3753 + 0.01224/(l2-0.01667) - 0.01516*l2);
    th = deg2rad(theta_deg);
    ne_th = 1 ./ sqrt((cos(th)./no).^2 + (sin(th)./ne).^2);
end

function y = sinc_rad(x)
% 无除零奇点的 sin(x)/x
    y = ones(size(x), 'like', x);
    nz = (x ~= 0);
    y(nz) = sin(x(nz)) ./ x(nz);
end

function drawRectBox(ax, lims, edgeCol, ls, lw)
% 在坐标区 ax 上按 [x1 x2 y1 y2] 绘制矩形框
    pos = [lims(1), lims(3), lims(2)-lims(1), lims(4)-lims(3)];
    rectangle(ax,'Position',pos,'LineStyle',ls, ...
              'LineWidth',lw,'EdgeColor',edgeCol);
end

function drawBoxDash(ax, xc, yc, half_um, ls, lw)
% 在坐标区 ax 上以 (xc,yc) 为中心画 half_um 半宽的亮白色虚线方框(无描边)
    pos = [xc-half_um, yc-half_um, 2*half_um, 2*half_um];
    rectangle(ax,'Position',pos,'LineStyle',ls, ...
              'LineWidth',lw,'EdgeColor','w');
end
