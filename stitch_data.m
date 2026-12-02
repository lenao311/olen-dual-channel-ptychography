function [datafinally,datafinallysave] = stitch_data(maxvalue, dataall, backgroundall)

%%%%%%%%%%%maxvalue为最大曝光值，dataall，backgroundall为全部数据和背景

if maxvalue < max(max(dataall(:,:,1)))
    ['最小阈值应为' num2str(max(max(dataall(:,:,1))))]

else
    [M,N] = size(dataall(:,:,1));
    datanumber = size(dataall,3);
    
    mask1 = dataall(:,:,datanumber)<maxvalue;
    datafinally = dataall(:,:,datanumber).*mask1-backgroundall(:,:,datanumber);
    ScaleFactor = zeros(1,datanumber-1);
    datafinallysave = zeros(M,N,datanumber);
    datafinallysave(:,:,datanumber) = datafinally;
    
    for k = fliplr(1:(datanumber-1))  %%%%反向选取由曝光时间长选取至曝光时间短
        minvalue = mean(mean(backgroundall(:,:,k)));    %%%%由背景噪音的平均值决定阈值
        mask2 = dataall(:,:,k)<maxvalue.*(dataall(:,:,k)-backgroundall(:,:,k)>minvalue);  %%%%选中图像支撑部分
        mask3 = mask1.*mask2;  %%%%共同部分
        mask4 = mask2 - mask3;  %%%%选中图像增加的支撑区间
        mask1 = mask1 + mask4;  %%%%更新后的支撑区间
        ScaleFactor(k) = sum(sum((datafinally.*mask3).*(dataall(:,:,k).*mask3)))/sum(sum((dataall(:,:,k).*mask3).^2));
    
        middata = dataall(:,:,k);
        datafinally(mask3==1) = (datafinally(mask3==1)+middata(mask3==1).*ScaleFactor(k))/2;  %%%%共同区域取平均
        datafinally(mask4==1) = middata(mask4==1).*ScaleFactor(k);  %%%%增加区域
        datafinallysave(:,:,k) = datafinally;
    end
end

