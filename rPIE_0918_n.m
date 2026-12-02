function [gussobject_n,gusslight_n,ESEfinally] = rPIE_0918_n(object_guess,circ_guess,dataall,step_n,loop,a,b,steplength_n,radius_n,phi_n,pos_n,data_probe,resolution_n,lambda_n)

%%%%%%%%%dataall为衍射图样组, steplength为步长, loop为循环次数,a,b为迭代系数，0-1以内
%%%%%%%%%%%%%01分别制定xy移动方向,扫描到头不会立刻返回

dataall = gpuArray(single(dataall));
[~,mode] = size(step_n);
pos_n = gpuArray(pos_n);
data_probe = gpuArray(single(data_probe));
data_probe_n = repmat(data_probe,[1,1,mode]);

% if step2>step1
% steplength=step2*1.1;
% elseif step1>=step2
% steplength=step1*1.1;
% end
steplength = max(step_n)*1.1;

[M,N] = size(dataall(:,:,1));
times = sqrt(size(dataall,3));
M2 = round(M * (1+steplength*(times-1)/M));
N2 = round(N * (1+steplength*(times-1)/N));
% wx=-M/2:M/2-1;
% wy=-N/2:N/2-1;
% [X,Y]=meshgrid(wx,wy);
% gusslight=exp(-4*log(2)*(X.^2+Y.^2)./(2*radius^2));
% gusslight2=exp(-4*log(2)*(X.^2+Y.^2)./(2*radius2^2));
gussobject_n = gpuArray(repmat(single(rand(M2,N2)),[1,1,mode]));
% gussobject_n = repmat(single(rand(M2,N2)),[1,1,mode]);
% 
% gussobject_n(:,:,1) = gpuArray(single(object_guess));
% [xx,~] = size(object_guess(1000:1220,1000:1220));
% [xxx,yyy] = meshgrid(1:xx,1:xx);
% [x_inter,y_inter] = meshgrid(linspace(1,xx,601),linspace(1,xx,601));
% object_guess_inter = interp2(xxx,yyy,object_guess(1000:1220,1000:1220),x_inter,y_inter);
% gussobject_n(1000:1600,1000:1600,2:mode) = gpuArray(repmat(single(object_guess_inter),[1,1,mode-1]));


[xx,yy] = meshgrid(-round(N/2)+1:round(N/2),-round(M/2)+1:round(M/2));
for i = 1:mode
        gusslight_n(:,:,i)  = gpuArray(single(sqrt(xx.^2+yy.^2)<radius_n(i)));   %800nm探针初始猜测c
        % gusslight_n(:,:,i)  = single(sqrt(xx.^2+yy.^2)<radius_n(i));   %800nm探针初始猜测
        % gusslight_n(:,:,i)  = gpuArray(single(sqrt(circ_guess))); 
        %     gusslight=circle_mask2(M1,N1,radius,yy,xx);
        %%%%M1N1为光场尺寸，M2N2为物体尺寸
        pos_n(:,2,i) = pos_n(:,2,i) - min(pos_n(:,2,i)) + 1;
end
% 
% [x1,y1] = meshgrid(1:N,1:N);
% [x2,y2] = meshgrid(linspace(1,N,3*N),linspace(1,N,3*N));
% inter_circ_guess = interp2(x1,y1,circ_guess.^3,x2,y2);
% inter_circ = inter_circ_guess(round(N):round(N)+N -1,round(N):round(N)+N-1);
% 
% for i = 1:mode
%     if i == 1
%         gusslight_n(:,:,i)  = gpuArray(single(sqrt(circ_guess)));   %800nm探针初始猜测
%         %     gusslight=circle_mask2(M1,N1,radius,yy,xx);
%         %%%%M1N1为光场尺寸，M2N2为物体尺寸
%     elseif i ==3
%         gusslight_n(:,:,i)  = gpuArray(single(sqrt(circ_guess.^3*30)));   %800nm探针初始猜测
%         %     gusslight=circle_mask2(M1,N1,radius,yy,xx);
%         %%%%M1N1为光场尺寸，M2N2为物体尺寸
%     else
%         gusslight_n(:,:,i)  = gpuArray(single(sqrt(0.15)*sqrt(xx.^2+yy.^2)<radius_n(i))); 
%     end        
%     pos_n(:,2,i) = pos_n(:,2,i) - min(pos_n(:,2,i)) + 1;
% end
 ESEfinally = single(zeros(1,loop));
% pos_n = gpuArray(single(pos_n));
ESE = 0 ; 
% eps_val = gpuArray(single(eps));
% dataalltemp=zeros(M,N);
tic;
% [~,temp1] = size(round(1+pos_n(1,1,1)):round(M+pos_n(1,1,1)));
% [~,temp2] = size(round(1+pos_n(1,2,1)):round(M+pos_n(1,2,1)));
% gussTlight_n = zeros(temp1,temp2,mode);
% tempo_n = zeros(temp1,temp2,mode);
for i=1:loop
    count = 1;
    for jj = randperm(times^2) 
                % dataalltemp_n = repmat(dataall(:,:,jj),[1,1,mode]);
                dataalltemp_n = dataall(:,:,jj);
                I = 0;
                    for k =1:mode
                        r1 = round(1+pos_n(jj,1,k));
                        r2 = round(M+pos_n(jj,1,k));
                        c1 = round(1+pos_n(jj,2,k));
                        c2 = round(N+pos_n(jj,2,k));
                        % gussTlight_n = gussobject_n(r1:r2,c1:c2,k).*gusslight_n(:,:,k);     %猜测分布下的透射              
                        gussTlight(:,:,k) = gussobject_n(r1:r2,c1:c2,k).*gusslight_n(:,:,k); 
                         % tempo_n = gussobject_n(r1:r2,c1:c2,k);
                         % gussCCD_n = fftshift(fft2(gussTlight_n)); 
                         % gussCCD(:,:,k) = fftshift(fft2(gussTlight(:,:,k).*phi_n(:,:,k)))  ;    %%%%猜测的衍射图样
                        % I = I + abs(gussCCD_n).^2;
                    end
                    % gussCCD = fftshift(fftshift(fft2(gussTlight),1),2);    %%%%猜测的衍射图样
                     gussCCD = fftshift(fftshift(fft2(gussTlight.*phi_n) ,1),2)  ;    %%%%猜测的衍射图样
                    G_n = sqrt(sum(abs(gussCCD).^2,3));
                    % G_n = sqrt(I);

                    for k = 1:mode
                        r1 = round(1+pos_n(jj,1,k));
                        r2 = round(M+pos_n(jj,1,k));
                        c1 = round(1+pos_n(jj,2,k));
                        c2 = round(N+pos_n(jj,2,k));
                        % gussTlight_n =
                        % gussobject_n(r1:r2,c1:c2,k).*gusslight_n(:,:,k);     %猜测分布下的透射c
                        % gussCCD_n = fftshift(fft2(gussTlight_n));              
                         tempo_n = gussobject_n(r1:r2,c1:c2,k);
                         gussTlight_n = gussTlight(:,:,k);
                         gussCCD_n = gussCCD(:,:,k);
                    gussCCD_n = gussCCD_n./(G_n+eps).*dataalltemp_n;
                    % gussTlightobject_n = ifft2(ifftshift(gussCCD_n));
                    gussTlightobject_n = ifft2(ifftshift(gussCCD_n)).*conj(phi_n(:,:,k)) ; 
                    
                    conj_light = conj(gusslight_n(:,:,k));
                    max_gusslight = max(max(abs(gusslight_n(:,:,k)).^2,[],1),[],2);
                    update_factor = a*conj_light./(max_gusslight + eps);
                    
                    % for k = 1:mode
                        r1 = round(1+pos_n(jj,1,k));
                        r2 = round(M+pos_n(jj,1,k));
                        c1 = round(1+pos_n(jj,2,k));
                        c2 = round(N+pos_n(jj,2,k));
    %                 gussCCD(dataalltemp~=-1) = dataalltemp(dataalltemp~=-1).*exp(1i.*angle(gussCCD(dataalltemp~=-1)))  ;    %%%%振幅替换
    %                 gussobject(round(1+pos(jj,1)):round(M+pos(jj,1)),round(1+pos(jj,2)):round(N+pos(jj,2))) = tempo + conj(gusslight)./((1-a).*abs(gusslight).^2+a.*max(max(abs(gusslight).^2))).*(gussTlightobject - gussTlight)    ;     %修正物体分布函数
                        % gussobject_n(r1:r2,c1:c2,k) = tempo_n(:,:,k) +update_factor(:,:,k).*(gussTlightobject_n(:,:,k) - gussTlight_n(:,:,k))    ;  
                        gussobject_n(r1:r2,c1:c2,k) = tempo_n +update_factor.*(gussTlightobject_n - gussTlight_n)    ;  
    %                 gussobject2(round(1+pos2(jj,1)):round(M+pos2(jj,1)),round(1+pos2(jj,2)):round(N+pos2(jj,2))) = tempo2 + conj(gusslight2)./((1-a).*abs(gusslight2).^2+a.*max(max(abs(gusslight2).^2))).*(gussTlightobject2 - gussTlight2)    ; 
    %                 light_CCD=abs(fftshift(fft2(gusslight))+fftshift(fft2(gusslight2)));
                    % end
                    
                    conj_tempo_n = conj(tempo_n);
                    max_tempo_n = max(max(tempo_n,[],1),[],2);
                    gusslight_n(:,:,k) = gusslight_n(:,:,k) + b*conj_tempo_n./(max_tempo_n+eps).*(gussTlightobject_n - gussTlight_n)    ; 
                    end
                
                     if i<=20
                            light_CCD = sqrt(sum(abs(fftshift(fftshift(fft2(gusslight_n),1),2)).^2,3));
                            guesslight_CCD_n = fftshift(fftshift(fft2(gusslight_n),1),2);
                            G1 = guesslight_CCD_n./(repmat(light_CCD,[1,1,mode])+eps).*data_probe_n;
                            gusslight_n = ifft2(ifftshift(G1));
                    end

                    % 
                    % distemp = abs(sum(abs(G_n).^2,3)/mode - dataalltemp_n.^2)  ;
                    % ESE = ESE + sum(sum(distemp)) ;
                    % endtime = toc;
                   [i,count]
                   [toc]
                    count = count + 1;
    end
        % ESEfinally(i) = sqrt(ESE/times^2/M/N);
        ESE=0;
        % [i,ESEfinally(i)]
        
   for k = 1:mode
                        [n_x,n_y] = size(gussobject_n(:,:,k));
                        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution_n(k)*1e6;
                        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution_n(k)*1e6;
                        % title(i)
                         subplot(round(mode/2),4,(k-1)*2+1);imagesc(plot_x,plot_y,abs(gather(gussobject_n(:,:,k))));
                         colorbar;
                          xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',15,'FontWeight','b')
                        ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',15,'FontWeight','b')
                        if k == 1 
                        title(['loop=',num2str(i),' ',num2str(round(lambda_n(k)*1e9)),'nm'])
                        else
                        title([num2str(round(lambda_n(k)*1e9)),'nm'])
                        end
                
                                 [n_x,n_y] = size(gusslight_n(:,:,k));
                        plot_x = linspace(-(n_x - 1)/2,(n_x-1)/2,n_x)*resolution_n(k)*1e6;
                        plot_y = linspace(-(n_y - 1)/2,(n_y-1)/2,n_y)*resolution_n(k)*1e6;
                        subplot(round(mode/2),4,(k-1)*2+2);imagesc(plot_x,plot_y,abs(gather(gusslight_n(:,:,k))));
                                 xlabel('$\mathbf{x\ (\mu m)}$','Interpreter','latex','Fontsize',15,'FontWeight','b')
                         ylabel('$\mathbf{y\ (\mu m)}$','Interpreter','latex','Fontsize',15,'FontWeight','b')
                        title(['step=', num2str(steplength_n(k)),' radus=',num2str(radius_n(k))])
   end

        drawnow

end