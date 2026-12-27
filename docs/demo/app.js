import { FS, METHODS, DEFAULTS } from './filters.js';
const $=id=>document.getElementById(id);
const ui=Object.fromEntries(['sample','algorithm','noise','length','parameter','parameter-label','parameter-value','parameter-min','parameter-max','parameter-control','noise-value','length-value','description','run','reset','status','error','input-snr','output-snr','metric-method','reduction','mse','chart-method','ranking','wave','chart','playback-state','play','seek','elapsed','duration','audio'].map(id=>[id,$(id)]));
const descriptions={Wiener:'Optimal linear benchmark using the full signal.',LMS:'Updates filter weights using the instantaneous error.',NLMS:'Normalizes the step size by the input power.',RLS:'Uses recursive least squares to adapt rapidly.',FxLMS:'Accounts for the secondary path in the LMS update.',FxNLMS:'Normalized filtered-X adaptation.',FxRLS:'Recursive least squares with secondary-path compensation.'};
const settings={length:10,noise:1,parameters:{...DEFAULTS}};
let output=null, algorithm='FxRLS', signal='filtered', request=0, busy=false, timer, url, currentSamples=null, lastTime=0;
const worker=new Worker(new URL('./worker.js',import.meta.url),{type:'module'});
const db=v=>Number.isFinite(v)?(v>0?'+':'')+v.toFixed(2)+' dB':'—';
const fmt=v=>Number.isFinite(v)?v.toExponential(2):'—';
function setStatus(text,pending=false) {ui.status.textContent=text;ui.status.parentElement.classList.toggle('busy',pending);}
function showError(message) {ui.error.hidden=!message;ui.error.textContent=message||'';}
function controls(){
  ui.description.textContent=descriptions[algorithm];
  ui['parameter-control'].hidden=algorithm==='Wiener';
  if(algorithm==='Wiener')return;
  const rls=algorithm.endsWith('RLS');
  ui['parameter-label'].textContent=rls?'Forgetting factor':'Step size';
  const max=rls?.999:(algorithm==='FxLMS'?.4:.15);
  ui.parameter.min=rls?.99:.01;ui.parameter.max=max;ui.parameter.step=rls?.001:.01;
  ui.parameter.value=settings.parameters[algorithm];
  ui['parameter-min'].textContent=rls?'0.990':'0.01';ui['parameter-max'].textContent=rls?'0.999':max.toFixed(2);
  ui['parameter-value'].textContent=Number(ui.parameter.value).toFixed(rls?3:2);
}
function choose(name){algorithm=name;ui.algorithm.value=name;controls();if(output&&!busy)render();}
function requestRun(){
  clearTimeout(timer);
  settings.length=Number(ui.length.value);settings.noise=Number(ui.noise.value)/100;
  const id=++request;busy=true;ui.run.disabled=true;ui.run.firstChild.textContent='Computing… ';ui.play.disabled=true;ui.seek.disabled=true;ui.audio.pause();showError('');setStatus('Computing filters…',true);
  worker.postMessage({id,sample:ui.sample.value,settings});
}
function queueRun(){clearTimeout(timer);request++;busy=true;ui.audio.pause();ui.play.disabled=true;ui.seek.disabled=true;setStatus('Updating experiment…',true);timer=setTimeout(requestRun,180);}
worker.onmessage=({data:{id,output:result,error}})=>{
  if(id!==request)return;busy=false;ui.run.disabled=false;ui.run.firstChild.textContent='Run comparison ';
  if(error){output=null;currentSamples=null;showError(error);setStatus('Experiment unavailable',true);for(const key of ['input-snr','output-snr','reduction','mse'])ui[key].textContent='—';ui.ranking.replaceChildren();drawWave();drawConvergence();return;}
  output=result;setStatus('Experiment ready');render();
};
worker.onerror=()=>{busy=false;ui.run.disabled=false;ui.run.firstChild.textContent='Run comparison ';showError('The filter worker could not start. Open the demo using HTTPS or a local web server.');setStatus('Experiment unavailable',true);};
ui.algorithm.addEventListener('change',()=>choose(ui.algorithm.value));
ui.sample.addEventListener('change',requestRun);
ui.noise.addEventListener('input',()=>{ui['noise-value'].textContent=ui.noise.value+'%';queueRun();});
ui.length.addEventListener('input',()=>{ui['length-value'].textContent=ui.length.value;queueRun();});
ui.parameter.addEventListener('input',()=>{settings.parameters[algorithm]=Number(ui.parameter.value);ui['parameter-value'].textContent=Number(ui.parameter.value).toFixed(algorithm.endsWith('RLS')?3:2);queueRun();});
ui.run.addEventListener('click',requestRun);
ui.reset.addEventListener('click',()=>{ui.sample.value='speech';ui.algorithm.value='FxRLS';algorithm='FxRLS';ui.noise.value=100;ui.length.value=10;ui['noise-value'].textContent='100%';ui['length-value'].textContent='10';settings.parameters={...DEFAULTS};controls();requestRun();});
for(const button of document.querySelectorAll('[data-signal]'))button.addEventListener('click',()=>{signal=button.dataset.signal;selectSignal();});
function render(){
  const result=output.results[algorithm];ui['input-snr'].textContent=db(output.inputSNR);
  ui['output-snr'].textContent=result.error?'—':db(result.snr);ui.reduction.textContent=result.error?'—':db(result.reduction);
  ui['metric-method'].textContent=algorithm;ui['chart-method'].textContent=algorithm;ui.mse.textContent=result.error?'—':fmt(result.mse);
  showError(result.error);
  const max=Math.max(...METHODS.map(m=>output.results[m].mse||0));
  const order=[...METHODS].sort((a,b)=>(output.results[a].mse??Infinity)-(output.results[b].mse??Infinity));
  ui.ranking.replaceChildren(...order.map(name=>{
    const r=output.results[name],button=document.createElement('button');button.type='button';button.className='rank-row'+(name===algorithm?' selected':'');button.setAttribute('aria-pressed',String(name===algorithm));button.setAttribute('aria-label',name+' residual MSE '+(r.error?'unstable':fmt(r.mse)));
    const label=document.createElement('span');label.className='rank-name';label.textContent=name;
    const track=document.createElement('span');track.className='rank-track';const bar=document.createElement('span');bar.className='rank-bar';bar.style.display='block';bar.style.width=(r.error?0:Math.max(1,100*r.mse/max))+'%';track.append(bar);
    const value=document.createElement('span');value.className='rank-mse';value.textContent=r.error?'Unstable':fmt(r.mse);button.append(label,track,value);button.addEventListener('click',()=>choose(name));return button;
  }));
  drawConvergence();selectSignal();
}
function selectSignal(){
  for(const button of document.querySelectorAll('[data-signal]')){const active=button.dataset.signal===signal;button.classList.toggle('active',active);button.setAttribute('aria-pressed',String(active));}
  if(!output||busy)return;
  currentSamples=signal==='filtered'?output.results[algorithm].filtered:output[signal];
  ui.audio.pause();if(url)URL.revokeObjectURL(url);
  if(!currentSamples){ui.audio.removeAttribute('src');ui.audio.load();ui.play.disabled=true;ui.seek.disabled=true;drawWave();return;}
  url=URL.createObjectURL(wav(currentSamples,output.gain));ui.audio.src=url;ui.audio.load();ui.play.disabled=false;ui.seek.disabled=false;ui.seek.max=currentSamples.length/FS;ui.seek.value=0;ui.elapsed.textContent='0:00';ui.duration.textContent=time(currentSamples.length/FS);lastTime=0;ui['playback-state'].textContent='Ready';drawWave();
}
function wav(samples,gain){
  const buffer=new ArrayBuffer(44+2*samples.length),view=new DataView(buffer);
  const str=(at,s)=>{for(let i=0;i<s.length;i++)view.setUint8(at+i,s.charCodeAt(i));};
  str(0,'RIFF');view.setUint32(4,36+2*samples.length,true);str(8,'WAVE');str(12,'fmt ');view.setUint32(16,16,true);view.setUint16(20,1,true);view.setUint16(22,1,true);view.setUint32(24,FS,true);view.setUint32(28,FS*2,true);view.setUint16(32,2,true);view.setUint16(34,16,true);str(36,'data');view.setUint32(40,2*samples.length,true);
  for(let i=0;i<samples.length;i++)view.setInt16(44+2*i,Math.round(Math.max(-1,Math.min(1,samples[i]*gain))*32767),true);
  return new Blob([buffer],{type:'audio/wav'});
}
const time=x=>Math.floor(x/60)+':'+String(Math.floor(x%60)).padStart(2,'0');
ui.play.addEventListener('click',async()=>{if(ui.audio.paused){try{await ui.audio.play();}catch(e){showError('Audio playback failed: '+e.message);}}else ui.audio.pause();});
ui.audio.addEventListener('play',()=>{ui.play.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M7 5h4v14H7zM14 5h4v14h-4z"/></svg>';ui.play.setAttribute('aria-label','Pause audio');ui['playback-state'].textContent='Playing';requestAnimationFrame(progress);});
function stopped(){ui.play.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5v14l11-7z"/></svg>';ui.play.setAttribute('aria-label','Play audio');ui['playback-state'].textContent=ui.audio.ended?'Finished':'Ready';}
ui.audio.addEventListener('pause',stopped);ui.audio.addEventListener('ended',()=>{stopped();updateTime();});
ui.seek.addEventListener('input',()=>{if(currentSamples){ui.audio.currentTime=Number(ui.seek.value);updateTime();}});
function updateTime(){lastTime=ui.audio.currentTime||0;ui.seek.value=lastTime;ui.elapsed.textContent=time(lastTime);drawWave();}
function progress(){if(!ui.audio.paused){updateTime();requestAnimationFrame(progress);}}
function canvas(el){
  const rect=el.getBoundingClientRect(),ratio=window.devicePixelRatio||1,w=rect.width,h=rect.height;
  if(!w||!h)return null;el.width=Math.round(w*ratio);el.height=Math.round(h*ratio);const ctx=el.getContext('2d');ctx.scale(ratio,ratio);return {ctx,w,h};
}
function drawWave(){
  const c=canvas(ui.wave);if(!c)return;const {ctx,w,h}=c;
  const left=34,right=w-12,top=10,bottom=h-22,span=right-left,mid=(top+bottom)/2;
  ctx.strokeStyle='#e2e8f0';ctx.fillStyle='#758297';ctx.font='10px system-ui';ctx.textAlign='right';
  for(let i=0;i<=4;i++){const x=left+span*i/4;ctx.beginPath();ctx.moveTo(x,top);ctx.lineTo(x,bottom);ctx.stroke();ctx.textAlign=i===0?'left':i===4?'right':'center';ctx.fillText(i+'s',x,h-5);}
  for(let i=0;i<=2;i++){const y=top+(bottom-top)*i/2;ctx.beginPath();ctx.moveTo(left,y);ctx.lineTo(right,y);ctx.stroke();ctx.textAlign='right';ctx.fillText(['1.0','0','−1.0'][i],left-5,y+3);}
  if(!currentSamples)return;
  ctx.strokeStyle=signal==='noisy'?'#d18b52':signal==='clean'?'#4c91a6':'#3979d4';ctx.lineWidth=1;
  ctx.beginPath();const count=Math.max(1,Math.floor(span)),n=currentSamples.length;
  for(let i=0;i<count;i++){let low=0,high=0;const start=Math.floor(i*n/count),end=Math.floor((i+1)*n/count);for(let j=start;j<end;j++){const v=currentSamples[j]*output.gain;low=Math.min(low,v);high=Math.max(high,v);}const x=left+i;ctx.moveTo(x,mid-high*(bottom-top)/2);ctx.lineTo(x,mid-low*(bottom-top)/2);}ctx.stroke();
  const playX=left+span*Math.min(1,lastTime/(n/FS));ctx.strokeStyle='#182a45';ctx.lineWidth=1.5;ctx.beginPath();ctx.moveTo(playX,top);ctx.lineTo(playX,bottom);ctx.stroke();
}
function drawConvergence(){
  const c=canvas(ui.chart);if(!c)return;const {ctx,w,h}=c;
  const result=output?.results[algorithm];if(!result||result.error)return;const values=result.convergence,n=values.length;
  let min=0,max=-120;for(const v of values){min=Math.min(min,v);max=Math.max(max,v);}
  const lower=Math.max(-120,Math.floor(min/10)*10),upper=Math.max(lower+20,Math.ceil(max/10)*10);
  const left=40,right=w-12,top=12,bottom=h-28,span=right-left;
  const py=v=>bottom-(Math.max(lower,Math.min(upper,v))-lower)/(upper-lower)*(bottom-top);
  ctx.strokeStyle='#e4e9f1';ctx.fillStyle='#718096';ctx.font='10px system-ui';
  for(let i=0;i<=4;i++){const v=upper-(upper-lower)*i/4,y=py(v);ctx.beginPath();ctx.moveTo(left,y);ctx.lineTo(right,y);ctx.stroke();ctx.textAlign='right';ctx.fillText(v.toFixed(0),left-6,y+3);}
  for(let i=0;i<=4;i++){const x=left+span*i/4;ctx.beginPath();ctx.moveTo(x,top);ctx.lineTo(x,bottom);ctx.stroke();ctx.textAlign=i===0?'left':i===4?'right':'center';ctx.fillText(i+'s',x,h-8);}
  const path=new Path2D(),count=Math.max(2,Math.floor(span));
  for(let i=0;i<count;i++){const a=Math.floor(i*n/count),b=Math.max(a+1,Math.floor((i+1)*n/count));let v=0;for(let j=a;j<b;j++)v+=values[j];v/=b-a;const x=left+span*i/(count-1),y=py(v);if(i===0)path.moveTo(x,y);else path.lineTo(x,y);}
  ctx.save();ctx.beginPath();ctx.rect(left,top,span,bottom-top);ctx.clip();ctx.strokeStyle='#2763c5';ctx.lineWidth=1.5;ctx.stroke(path);ctx.restore();
}
new ResizeObserver(()=>{drawWave();drawConvergence();}).observe(document.querySelector('.workspace'));
controls();requestRun();
