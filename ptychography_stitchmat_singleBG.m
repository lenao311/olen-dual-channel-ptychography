function dataall = ptychography_stitchmat_singleBG(datapath,M,N,maxdata) 

datanumber = dir([datapath(3).folder '\' datapath(3).name '\data']); 
datanumber = length(datanumber) - 2;    %%%%单次曝光文件数
exposurenumber = length(datapath) - 2;    %%%%曝光次数

dataall = zeros(M,N,datanumber);

temp1 = zeros(1,exposurenumber);    %%%%按曝光时间排序，以防读取顺序错误

for j = 1:exposurenumber
    temp1(j) = str2double(datapath(j+2).name);
end

temp1 = sort(temp1);


for i = 1:datanumber

    tempdata = zeros(M,N,exposurenumber);
    tempbackground = zeros(M,N,exposurenumber);

    for ii = 1:exposurenumber
        
        load([datapath(ii+2).folder '\' num2str(temp1(ii)) '\data' '\' num2str(i) '.mat'])
        load([datapath(ii+2).folder '\' num2str(temp1(ii)) '\background' '\' num2str(1) '.mat'])
        tempdata(:,:,ii) = data;
        tempbackground(:,:,ii) = background;

        [i,ii]

    end


    [dataall(:,:,i),~] = stitch_data(maxdata, tempdata, tempbackground);
    dataall(:,:,i) = sqrt(abs(dataall(:,:,i)));

end