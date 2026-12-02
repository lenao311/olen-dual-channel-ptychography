function pos=set_pos(STEP,steplength,times,A)
stepnum=size(STEP,1);
ystep=zeros(1,times-1);        %y轴移动量
xstep=zeros(1,stepnum);        %x轴移动量
if A==1
 xpos=(times-1)*steplength;
elseif A==-1
 xpos=1*steplength;
end
k=1;
kk=1;
  for i=1:stepnum 
    if mod(i,times)~=0
        xstep(1,kk)=STEP(i,1);
        kk=kk+1;
    elseif  mod(i,times)==0
        ystep(1,k)=STEP(i,1);
        xstep(1,kk)=0;
        k=k+1;
        kk=kk+1;
    end    
  end
b=[0];
c=[0];
ystep=[b ystep]; 
xstep=[c xstep]; 

pos=zeros(times^2,2);          %每个位置的位移量
k=0;
    for j=1:times
       k=k+1;
        for i=1:stepnum+1
            
    if i<=times*j && i>times*(j-1) && mod(j,2)==1       
        pos(i,1)=sum(ystep(1,1:j));      
        xpos=xpos-A*xstep(1,i);
        pos(i,2)=xpos;     
    elseif i<=times*j && i>times*(j-1) && mod(j,2)==0     
        pos(i,1)=sum(ystep(1,1:j));
        xpos=xpos+A*xstep(1,i);
        pos(i,2)=xpos;
    end
    
        end
    end
    
    if min(min(pos))<0
pos=pos-min(min(pos));
    end


end