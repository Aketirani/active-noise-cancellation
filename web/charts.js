import { FS, METHODS } from './filters.js';
export const COLORS=['#536579','#cf6d39','#7b9b45','#996cc5','#407bc1','#07998b','#c34f79'];
const color=name=>COLORS[Math.max(0,METHODS.indexOf(name))];
export function surface(el){
  const rect=el.getBoundingClientRect(),ratio=window.devicePixelRatio||1,w=rect.width,h=rect.height;
  if(!w||!h)return null;el.width=Math.round(w*ratio);el.height=Math.round(h*ratio);
  const ctx=el.getContext('2d');ctx.scale(ratio,ratio);return {ctx,w,h};
}
export function legend(el, names=METHODS){
  el.replaceChildren(...names.map((name,i)=>{const span=document.createElement('span'),mark=document.createElement('i');mark.style.background=METHODS.includes(name)?color(name):COLORS[i%COLORS.length];span.append(mark,document.createTextNode(name));return span;}));
}
export function lineChart(el, series, {xLabel='Time (s)',xMax=4,yLabel='',selected=null,xTicks=null,envelope=false}={}){
  const c=surface(el);if(!c)return;const {ctx,w,h}=c;
  const valid=series.filter(s=>s.values?.length);
  if(!valid.length)return;
  const left=48,right=w-12,top=12,bottom=h-38,span=right-left;
  let min=Infinity,max=-Infinity;
  for(const s of valid)for(const v of s.values)if(Number.isFinite(v)){min=Math.min(min,v);max=Math.max(max,v);}
  if(!Number.isFinite(min))return;
  if(max===min){max+=1;min-=1;}
  const padding=(max-min)*.05;min-=padding;max+=padding;
  const py=v=>bottom-(v-min)/(max-min)*(bottom-top);
  const fmt=v=>Math.abs(v)>=10?v.toFixed(0):Math.abs(v)>=1?v.toFixed(1):v.toFixed(2);
  ctx.strokeStyle='#e4e9f1';ctx.fillStyle='#718096';ctx.font='10px system-ui';
  for(let i=0;i<=4;i++){const value=max-(max-min)*i/4,y=py(value);ctx.beginPath();ctx.moveTo(left,y);ctx.lineTo(right,y);ctx.stroke();ctx.textAlign='right';ctx.fillText(fmt(value),left-6,y+3);}
  const ticks=xTicks||Array.from({length:5},(_,i)=>({p:i/4,label:String(+(xMax*i/4).toFixed(2))}));
  for(const [i,tick] of ticks.entries()){
    const x=left+span*tick.p;ctx.beginPath();ctx.moveTo(x,top);ctx.lineTo(x,bottom);ctx.stroke();ctx.textAlign=i===0?'left':i===ticks.length-1?'right':'center';ctx.fillText(tick.label,x,bottom+14);
  }
  ctx.textAlign='center';ctx.fillText(xLabel,(left+right)/2,h-5);
  if(yLabel){ctx.save();ctx.translate(10,(top+bottom)/2);ctx.rotate(-Math.PI/2);ctx.fillText(yLabel,0,0);ctx.restore();}
  ctx.save();ctx.beginPath();ctx.rect(left,top,span,bottom-top);ctx.clip();
  const ordered=[...valid].sort((a,b)=>Number(a.name===selected)-Number(b.name===selected));
  for(const s of ordered){
    const values=s.values,n=values.length,count=Math.min(n,Math.max(2,Math.floor(span))),path=new Path2D();let started=false;
    for(let i=0;i<count;i++){const a=Math.floor(i*n/count),b=Math.max(a+1,Math.floor((i+1)*n/count));let sum=0,k=0,lo=Infinity,hi=-Infinity;for(let j=a;j<b;j++)if(Number.isFinite(values[j])){sum+=values[j];k++;lo=Math.min(lo,values[j]);hi=Math.max(hi,values[j]);}
      if(!k){started=false;continue;}const x=left+span*(s.positions?.[i]??i/Math.max(1,count-1)),y=py(sum/k);
      if(envelope){path.moveTo(x,py(lo));path.lineTo(x,py(hi));}else if(!started){path.moveTo(x,y);started=true;}else path.lineTo(x,y);
    }
    ctx.strokeStyle=s.color||color(s.name);ctx.lineWidth=s.name===selected?2:1.3;ctx.globalAlpha=selected&&s.name!==selected?.55:1;ctx.stroke(path);
    if(s.points){for(let i=0;i<n;i++)if(Number.isFinite(values[i])){const x=left+span*(s.positions?.[i]??i/Math.max(1,n-1)),y=py(values[i]);ctx.beginPath();ctx.arc(x,y,3,0,2*Math.PI);ctx.fillStyle=ctx.strokeStyle;ctx.fill();if(i===s.bestIndex){ctx.globalAlpha=1;ctx.beginPath();ctx.arc(x,y,6,0,2*Math.PI);ctx.strokeStyle='#17243a';ctx.lineWidth=2;ctx.stroke();ctx.strokeStyle=s.color||color(s.name);}}}
  }
  ctx.restore();
}
// Hamming-window STFT matching the MATLAB comparison (256 samples, 50 overlap).
export function spectrogram(samples){
  const n=256,hop=206,frames=Math.max(1,1+Math.floor((samples.length-n)/hop)),bins=n/2+1;
  const values=new Float32Array(frames*bins);let peak=-Infinity;
  const window=Float64Array.from({length:n},(_,i)=>.54-.46*Math.cos(2*Math.PI*i/(n-1)));
  const re=new Float64Array(n),im=new Float64Array(n);
  for(let t=0;t<frames;t++){
    for(let i=0;i<n;i++){let j=0,k=i;for(let b=0;b<8;b++){j=(j<<1)|(k&1);k>>=1;}re[j]=(samples[t*hop+i]||0)*window[i];im[j]=0;}
    for(let size=2;size<=n;size*=2)for(let start=0;start<n;start+=size)for(let k=0;k<size/2;k++){
      const angle=-2*Math.PI*k/size,c=Math.cos(angle),s=Math.sin(angle),a=start+k,b=a+size/2;
      const r=re[b]*c-im[b]*s,q=re[b]*s+im[b]*c;
      re[b]=re[a]-r;im[b]=im[a]-q;re[a]+=r;im[a]+=q;
    }
    for(let k=0;k<bins;k++){const v=20*Math.log10(Math.max(1e-12,Math.hypot(re[k],im[k])));values[t*bins+k]=v;peak=Math.max(peak,v);}
  }
  return {values,frames,bins,peak};
}
const palette=[[19,25,66],[42,57,132],[33,114,169],[30,164,154],[111,194,111],[240,218,87]];
function heatColor(t){
  const v=Math.max(0,Math.min(1,t))*(palette.length-1),i=Math.min(palette.length-2,Math.floor(v)),f=v-i;
  return palette[i].map((x,k)=>Math.round(x+(palette[i+1][k]-x)*f));
}
export function heatmap(el,stft,peak){
  const c=surface(el);if(!c)return;const {ctx,w,h}=c;
  if(!stft)return;const {frames,bins,values}=stft,canvas=document.createElement('canvas');canvas.width=frames;canvas.height=bins;
  const cc=canvas.getContext('2d'),image=cc.createImageData(frames,bins);
  for(let x=0;x<frames;x++)for(let y=0;y<bins;y++){const p=(y*frames+x)*4,rgb=heatColor((values[x*bins+(bins-1-y)]-peak+80)/80);image.data.set([...rgb,255],p);}
  cc.putImageData(image,0,0);ctx.imageSmoothingEnabled=false;ctx.drawImage(canvas,34,8,w-44,h-30);ctx.fillStyle='#718096';ctx.font='10px system-ui';ctx.textAlign='right';ctx.fillText('4 kHz',30,13);ctx.fillText('0',30,h-22);ctx.textAlign='left';ctx.fillText('0 s',34,h-5);ctx.textAlign='right';ctx.fillText('4 s',w-10,h-5);
}
