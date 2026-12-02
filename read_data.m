function [dataall,backgroundall] = read_data(temp1)

%%%%%%%%%%temp1为图片路径，注意文件夹中衍射图样文件夹名字应包含数字，而没有其他包含数字的文件夹

% temp1 = dir('E:\刘瑞凡\数据\实验\22.04.14\2\2048');    %%%%设置输入路径
temp2 = length(temp1)-2;     %%%%输入路径文件数
temp3 = 0;
clear temp6
for i = 1:temp2
    temp4 = temp1(i+2).name;    %%%%输入路径中的文件名
    temp5 = sum(isstrprop(temp4,'digit'));    %%%%判断是否为含有数字文件夹
    if temp5 ~= 0  && isfolder([temp1(i+2).folder '\' temp1(i+2).name])  %%%%含有数字的文件夹则保存
        temp3 = temp3 + 1 ;    %%%%数字路径计数
        temp6(temp3,1:2) = [str2double(temp1(i+2).name),i+2];    %%%%保存数字文件名信息
    end
end


temp7 = sortrows(temp6,1);    %%%%按曝光时间排序
[M,N] = size(imread([temp1(temp7(1,2)).folder '\' temp1(temp7(1,2)).name '\Mosaic_1_1.tif']));
dataall = zeros(M,N,temp3);
backgroundall = zeros(M,N,temp3);

for ii = 1:temp3    %%%%将数据进行求和取平均
    for iii = 1:(length(dir([temp1(temp7(ii,2)).folder '\' temp1(temp7(ii,2)).name]))-2)/2    %%%%该路径下的文件数
        dataall(:,:,ii) = dataall(:,:,ii) + double(imread([temp1(temp7(ii,2)).folder '\' temp1(temp7(ii,2)).name '\Mosaic_1_' num2str(iii) '.tif']));
        backgroundall(:,:,ii) = backgroundall(:,:,ii) + double(imread([temp1(temp7(ii,2)).folder '\' temp1(temp7(ii,2)).name '\Mosaic_2_' num2str(iii) '.tif']));
        [ii,iii]
    end
    dataall(:,:,ii) = dataall(:,:,ii)/iii;
    backgroundall(:,:,ii) = backgroundall(:,:,ii)/iii;
end
