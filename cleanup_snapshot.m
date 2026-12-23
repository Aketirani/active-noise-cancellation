addpath(genpath('src'));
set(groot,'DefaultFigureVisible','off');
rng('default');
anc(false,true,true,true);
state = rng;
curves = cell(5,7);
for i=1:5
    f=figure(i);
    lines=flipud(findobj(gca,'Type','line'));
    for j=1:numel(lines)
        curves{i,j} = {lines(j).XData, lines(j).YData};
    end
end
save('cleanup_snapshot.mat','state','curves');
close all;
