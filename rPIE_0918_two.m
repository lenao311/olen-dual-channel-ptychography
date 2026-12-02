function [gussobject,gusslight,gussobject2,gusslight2,ESEfinally] = rPIE_0918_two(dataall,step_1,step_2,step1,step2,loop,a,b,radius,radius2,phi,phi2,pos,pos2,probe,resolution,resolution2,lambda1,lambda2,use_gpu)

%%%%%%%%%dataall为衍射图样组, steplength为步长, loop为循环次数,a,b为迭代系数，0-1以内
%%%%%%%%%%%%%01分别制定xy移动方向,扫描到头不会立刻返回c

%%%% use_gpu 为外部显式开关: 0=使用CPU, 1=使用GPU（不自动探测，完全按此开关）
use_gpu = logical(use_gpu);

if use_gpu
    dataall = gpuArray(single(dataall));
    probe = gpuArray(single(probe));
else
    dataall = single(dataall);
    probe = single(probe);
end
if step2>step1
steplength=step2*1.1;
elseif step1>=step2
steplength=step1*1.1;
end

[M,N] = size(dataall(:,:,1));
times = sqrt(size(dataall,3));
M2 = round(M * (1+steplength*(times-1)/M));
N2 = round(N * (1+steplength*(times-1)/N));
% wx=-M/2:M/2-1;
% wy=-N/2:N/2-1;
% [X,Y]=meshgrid(wx,wy);
% gusslight=exp(-4*log(2)*(X.^2+Y.^2)./(2*radius^2));
% gusslight2=exp(-4*log(2)*(X.^2+Y.^2)./(2*radius2^2));
gussobject = single(rand(M2,N2)) ;       %猜测初始物体分布
gussobject2 = single(rand(M2,N2)) ;  
[xx,yy] = meshgrid(-round(N/2)+1:round(N/2),-round(M/2)+1:round(M/2));
gusslight = single(sqrt(xx.^2+yy.^2)<radius);   %800nm探针初始猜测
gusslight2 = single(sqrt(xx.^2+yy.^2)<radius2); %400nm探针初始猜测
ESEfinally = single(zeros(1,loop));
%%%%M1N1为光场尺寸，M2N2为物体尺寸
pos(:,2) = pos(:,2) - min(pos(:,2)) + 1;
pos2(:,2) = pos2(:,2) - min(pos2(:,2)) + 1;
pos = single(pos);
pos2 = single(pos2);
if use_gpu
    gussobject = gpuArray(gussobject);
    gussobject2 = gpuArray(gussobject2);
    gusslight = gpuArray(gusslight);
    gusslight2 = gpuArray(gusslight2);
    pos = gpuArray(pos);
    pos2 = gpuArray(pos2);
end
ESE = 0 ; 
% dataalltemp=zeros(M,N);
tic;
for i=1:loop
 count = 0;
    for jj=randperm(times^2) 
        
                gussTlight = gussobject(round(1+pos(jj,1)):round(M+pos(jj,1)),round(1+pos(jj,2)):round(N+pos(jj,2))).*gusslight  ;     %猜测分布下的透射光
                gussTlight2 = gussobject2(round(1+pos2(jj,1)):round(M+pos2(jj,1)),round(1+pos2(jj,2)):round(N+pos2(jj,2))).*gusslight2  ;     %猜测分布下的透射光
                gussCCD = fftshift(fft2(gussTlight.*phi))  ;    %%%%猜测的衍射图样
                gussCCD2 = fftshift(fft2(gussTlight2.*phi2))  ;    %%%%猜测的衍射图样
                G=sqrt(abs(gussCCD).^2+abs(gussCCD2).^2);
%                 G=sqrt(abs(gussCCD+gussCCD2).^2);
                dataalltemp = dataall(:,:,jj);
                if use_gpu
                    dataalltemp=gpuArray(single(dataalltemp));
                else
                    dataalltemp=single(dataalltemp);
                end
                gussCCD=gussCCD./(G+eps).*dataalltemp;
                gussCCD2=gussCCD2./(G+eps).*dataalltemp;
%                 gussCCD(dataalltemp~=-1) = dataalltemp(dataalltemp~=-1).*exp(1i.*angle(gussCCD(dataalltemp~=-1)))  ;    %%%%振幅替换
                gussTlightobject = ifft2(ifftshift(gussCCD)).*conj(phi) ;
                gussTlightobject2 = ifft2(ifftshift(gussCCD2)).*conj(phi2) ;
                tempo = gussobject(round(1+pos(jj,1)):round(M+pos(jj,1)),round(1+pos(jj,2)):round(N+pos(jj,2)));
                tempo2 = gussobject2(round(1+pos2(jj,1)):round(M+pos2(jj,1)),round(1+pos2(jj,2)):round(N+pos2(jj,2)));
%                 gussobject(round(1+pos(jj,1)):round(M+pos(jj,1)),round(1+pos(jj,2)):round(N+pos(jj,2))) = tempo + conj(gusslight)./((1-a).*abs(gusslight).^2+a.*max(max(abs(gusslight).^2))).*(gussTlightobject - gussTlight)    ;     %修正物体分布函数
                gussobject(round(1+pos(jj,1)):round(M+pos(jj,1)),round(1+pos(jj,2)):round(N+pos(jj,2))) = tempo + a*conj(gusslight)./(max(max(abs(gusslight).^2))+eps).*(gussTlightobject - gussTlight)    ;  
%                 gussobject2(round(1+pos2(jj,1)):round(M+pos2(jj,1)),round(1+pos2(jj,2)):round(N+pos2(jj,2))) = tempo2 + conj(gusslight2)./((1-a).*abs(gusslight2).^2+a.*max(max(abs(gusslight2).^2))).*(gussTlightobject2 - gussTlight2)    ; 
                gussobject2(round(1+pos2(jj,1)):round(M+pos2(jj,1)),round(1+pos2(jj,2)):round(N+pos2(jj,2))) = tempo2 + a*conj(gusslight2)./(max(max(abs(gusslight2).^2))+eps).*(gussTlightobject2 - gussTlight2)    ; 
%                 gusslight = gusslight + conj(tempo)./((1-b).*abs(tempo).^2+b.*max(max(abs(tempo).^2))).*(gussTlightobject - gussTlight)    ;     %修正光强分布
                gusslight = gusslight + b*conj(tempo)./(max(max(abs(tempo).^2))+eps).*(gussTlightobject - gussTlight)    ; 
%                 gusslight2 = gusslight2 + conj(tempo2)./((1-b).*abs(tempo2).^2+b.*max(max(abs(tempo2).^2))).*(gussTlightobject2 - gussTlight2)    ;     %修正光强分布
                gusslight2 = gusslight2 + b*conj(tempo2)./(max(max(abs(tempo2).^2))+eps).*(gussTlightobject2 - gussTlight2)    ;  
                
%                 light_CCD=abs(fftshift(fft2(gusslight))+fftshift(fft2(gusslight2)));
                
                if i<=20
                    light_CCD=sqrt(abs(fftshift(fft2(gusslight))).^2+abs(fftshift(fft2(gusslight2))).^2);
                    guesslight_CCD=fftshift(fft2(gusslight));
                    G1=guesslight_CCD./(light_CCD+eps).*probe;
                    gusslight=ifft2(ifftshift(G1));
                    guesslight_CCD2=fftshift(fft2(gusslight2));
                    G2=guesslight_CCD2./(light_CCD+eps).*probe;
                    gusslight2=ifft2(ifftshift(G2));
                end
                distemp = abs(abs(G).^2 - dataalltemp.^2)  ;
                ESE = ESE + sum(sum(distemp)) ;
                count = count+1;
                [i,count]
                [toc]
%     

    end
        ESEfinally(i) = sqrt(ESE/times^2/M/N);
        ESE=0;
        [i,ESEfinally(i)]
        [toc]
        [n_x,n_y] = size(gussobject);
        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution*1e6;
        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution*1e6;
         subplot(2,2,1);imagesc(plot_x,plot_y,abs(gussobject));
                  xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
title(['loop=',num2str(i),' ',num2str(round(lambda1*1e9)),'nm'])
colorbar

                 [n_x,n_y] = size(gusslight);
        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution*1e6;
        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution*1e6;
        subplot(2,2,2);imagesc(plot_x,plot_y,abs(gusslight));
                 xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
title(['step=', num2str(step_1),' radus=',num2str(radius)]);

   

                [n_x,n_y] = size(gussobject2);
        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution2*1e6;
        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution2*1e6;
        subplot(2,2,3);imagesc(plot_x,plot_y,abs(gussobject2));
                 xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
title([num2str(round(lambda2*1e9)),'nm'])

colorbar

                         [n_x,n_y] = size(gusslight2);
        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution2*1e6;
        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution2*1e6;
        subplot(2,2,4);imagesc(plot_x,plot_y,abs(gusslight2));
                 xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',20,'FontWeight','b')
title(['step=', num2str(step_2),' radus=',num2str(radius2)]);
  
        drawnow

end