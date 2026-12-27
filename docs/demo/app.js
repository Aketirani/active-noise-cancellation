import { FS, METHODS, DEFAULTS } from './filters.js';
import { LENGTHS, STEPS, USES_STEP } from './analysis.js';
import { COLORS, legend, lineChart, spectrogram, heatmap } from './charts.js';
const $=id=>document.getElementById(id);
const ui=Object.fromEntries(['sample','algorithm','noise','length','parameter','parameter-label','parameter-value','parameter-min','parameter-max','parameter-control','noise-value','length-value','reset','status','error','input-snr','output-snr','metric-method','reduction','mse','chart-method','ranking','wave','chart','playback-state','play','seek','elapsed','duration','audio'].map(id=>[id,$(id)]));
const settings={length:10,noise:1,parameters:{...DEFAULTS}};
let mode='simulation', noiseStatus={text:'Ready',pending:false}, stfts=null;
let output=null, algorithm='Wiener', signal='filtered', request=0, busy=false, timer, url, currentSamples=null, lastTime=0;
const worker=new Worker(new URL('./worker.js',import.meta.url),{type:'module'});
const db=v=>Number.isFinite(v)?(v>0?'+':'')+v.toFixed(2)+' dB':'—';
const fmt=v=>Number.isFinite(v)?v.toExponential(2):'—';
function displayStatus(text,pending=false) {ui.status.textContent=text;ui.status.parentElement.classList.toggle('busy',pending);}
function setStatus(text,pending=false){noiseStatus={text,pending};if(mode==='noise')displayStatus(text,pending);}
function showError(message) {ui.error.hidden=!message;ui.error.textContent=message||'';}
function controls(){
  ui['parameter-control'].hidden=algorithm==='Wiener';
  if(algorithm==='Wiener')return;
  const rls=algorithm.endsWith('RLS');
  ui['parameter-label'].textContent=rls?'Forgetting Factor':'Step Size';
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
  const id=++request;busy=true;ui.play.disabled=true;ui.seek.disabled=true;ui.audio.pause();showError('');setStatus('Computing Filters…',true);
  worker.postMessage({id,sample:ui.sample.value,settings});
}
function queueRun(){clearTimeout(timer);request++;busy=true;ui.audio.pause();ui.play.disabled=true;ui.seek.disabled=true;setStatus('Updating Experiment…',true);timer=setTimeout(requestRun,180);}
worker.onmessage=({data:{id,output:result,error}})=>{
  if(id!==request)return;busy=false;
  if(error){output=null;currentSamples=null;stfts=null;showError(error);setStatus('Experiment Unavailable',true);for(const key of ['input-snr','output-snr','reduction','mse'])ui[key].textContent='—';ui.ranking.replaceChildren();drawWave();drawNoisePlots();return;}
  output=result;setStatus('Experiment Ready');render();
};
worker.onerror=()=>{busy=false;showError('The filter worker could not start. Open the demo using HTTPS or a local web server.');setStatus('Experiment Unavailable',true);};
ui.algorithm.addEventListener('change',()=>choose(ui.algorithm.value));
ui.sample.addEventListener('change',requestRun);
ui.noise.addEventListener('input',()=>{ui['noise-value'].textContent=ui.noise.value+'%';queueRun();});
ui.length.addEventListener('input',()=>{ui['length-value'].textContent=ui.length.value;queueRun();});
ui.parameter.addEventListener('input',()=>{settings.parameters[algorithm]=Number(ui.parameter.value);ui['parameter-value'].textContent=Number(ui.parameter.value).toFixed(algorithm.endsWith('RLS')?3:2);queueRun();});
ui.reset.addEventListener('click',()=>{ui.sample.value='speech';ui.algorithm.value='Wiener';algorithm='Wiener';ui.noise.value=100;ui.length.value=10;ui['noise-value'].textContent='100%';ui['length-value'].textContent='10';settings.parameters={...DEFAULTS};controls();requestRun();});
for(const button of document.querySelectorAll('[data-signal]'))button.addEventListener('click',()=>{signal=button.dataset.signal;selectSignal();});
function render(){
  const result=output.results[algorithm];ui['input-snr'].textContent=db(output.inputSNR);
  ui['output-snr'].textContent=result.error?'—':db(result.snr);ui.reduction.textContent=result.error?'—':db(result.reduction);
  ui['metric-method'].textContent=algorithm;ui['chart-method'].textContent=algorithm;ui.mse.textContent=result.error?'—':fmt(result.mse);
  showError(result.error);
  renderNoiseRanking();
  prepareSpectrograms();drawNoisePlots();selectSignal();
}
function renderNoiseRanking(){
  if(!output)return;
  const max=Math.max(...METHODS.map(m=>output.results[m].mse||0));
  const order=rankOrder(output.results,$('noise-sort').dataset.order);
  ui.ranking.replaceChildren(...order.map(name=>{
    const r=output.results[name],button=document.createElement('button');button.type='button';button.className='rank-row'+(name===algorithm?' selected':'');button.setAttribute('aria-pressed',String(name===algorithm));button.setAttribute('aria-label',name+' residual MSE '+(r.error?'unstable':fmt(r.mse)));
    const label=document.createElement('span');label.className='rank-name';label.textContent=name;
    const track=document.createElement('span');track.className='rank-track';const bar=document.createElement('span');bar.className='rank-bar';bar.style.display='block';bar.style.width=(r.error?0:Math.max(1,100*r.mse/max))+'%';track.append(bar);
    const value=document.createElement('span');value.className='rank-mse';value.textContent=r.error?'Unstable':fmt(r.mse);button.append(label,track,value);button.addEventListener('click',()=>choose(name));return button;
  }));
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
ui.audio.addEventListener('play',()=>{ui.play.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M7 5h4v14H7zM14 5h4v14h-4z"/></svg>';ui.play.setAttribute('aria-label','Pause Audio');ui['playback-state'].textContent='Playing';requestAnimationFrame(progress);});
function stopped(){ui.play.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5v14l11-7z"/></svg>';ui.play.setAttribute('aria-label','Play Audio');ui['playback-state'].textContent=ui.audio.ended?'Finished':'Ready';}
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
function prepareSpectrograms(){
  if(!output){stfts=null;return;}
  if(stfts?.source===output&&stfts.algorithm===algorithm)return;
  const result=output.results[algorithm];
  const signals={clean:output.clean,noise:output.noise,noisy:output.noisy,filtered:result.filtered};
  const items=Object.fromEntries(Object.entries(signals).map(([name,samples])=>[name,samples?spectrogram(samples):null]));
  const peak=Math.max(...Object.values(items).filter(Boolean).map(s=>s.peak));
  stfts={source:output,algorithm,items,peak};
}
function drawNoisePlots(){
  const convergence=output?METHODS.filter(name=>!output.results[name].error).map(name=>({name,values:output.results[name].residual})):[];
  lineChart(ui.chart,convergence,{xMax:4,xLabel:'Time (s)',yLabel:'Error',selected:algorithm,envelope:true});
  const performance=output?METHODS.filter(name=>!output.results[name].error).map(name=>({name,values:output.results[name].convergence})):[];
  lineChart($('noise-performance'),performance,{xMax:4,xLabel:'Time (s)',yLabel:'MSE (dB)',selected:algorithm});
  $('spec-method').textContent=algorithm;
  $('spec-min').textContent=stfts?(stfts.peak-80).toFixed(1)+' dB':'Low Magnitude';
  $('spec-max').textContent=stfts?stfts.peak.toFixed(1)+' dB':'High Magnitude';
  for(const name of ['clean','noise','noisy','filtered'])heatmap($('spec-'+name),stfts?.items[name],stfts?.peak);
}
legend($('noise-legend'));
legend($('noise-conv-legend'));
const state={
  simulation:{worker:null,output:null,selected:null,status:'Ready',running:false,started:0},
  optimization:{worker:null,output:null,status:'Ready',running:false,started:0}
};
const prefix=name=>name==='simulation'?'sim':'opt';
const elapsedText=start=>((performance.now()-start)/1000).toFixed(2)+' s';
const guides={
  noise:['Choose a speech sample and algorithm, then adjust the noise level and filter parameters. Listen to the four signals to hear how each filter removes noise from speech.',['SNR and Noise Reduction: Higher is better.','Residual MSE: Lower is better.','Convergence: How the residual error changes over time.']],
  simulation:['Choose the number of iterations, experiments and filter taps, then select Run Simulation. The browser generates reference noise and compares all seven filters across repeated experiments.',['Performance: Average squared error at each iteration.','Final MSE: Mean error over the last 100 iterations.','Convergence: Residual error in the last experiment.']],
  optimization:['Choose an algorithm and enter candidate filter lengths and step sizes. Run Optimization to evaluate the grid and identify the combination with the lowest average error.',['Average MSE: Lower is better.','Optimal Parameters: The best tested combination.','Wiener and RLS: Only filter length is optimized.']]
};
function changeMode(name){
  mode=name;ui.audio.pause();
  for(const button of document.querySelectorAll('[data-mode]')){const active=button.dataset.mode===name;button.classList.toggle('active',active);button.setAttribute('aria-pressed',String(active));}
  for(const panel of ['noise','simulation','optimization'])$(panel+'-panel').hidden=panel!==name;
  $('guide-text').textContent=guides[name][0];
  $('guide-metrics').replaceChildren(...guides[name][1].map(text=>{const p=document.createElement('p'),strong=document.createElement('strong'),at=text.indexOf(':');strong.textContent=text.slice(0,at+1);p.append(strong,document.createTextNode(text.slice(at+1)));return p;}));
  if(name==='noise'){displayStatus(noiseStatus.text,noiseStatus.pending);if(!request)requestRun();else{drawWave();drawNoisePlots();}}
  else{displayStatus(state[name].status,state[name].running);drawAnalysis(name);if(!state[name].initialized){state[name].initialized=true;runAnalysis(name);}}
}
for(const button of document.querySelectorAll('[data-mode]'))button.addEventListener('click',()=>changeMode(button.dataset.mode));
function updateAnalysisStatus(name,status,running=false){
  const s=state[name],p=prefix(name);s.status=status;s.running=running;
  $(p+'-run').disabled=running;$(p+'-stop').disabled=!running;
  for(const el of $(name+'-panel').querySelectorAll('aside input, aside select'))el.disabled=running;
  if(mode===name)displayStatus(status,running);
}
function showAnalysisError(name,message){const el=$(prefix(name)+'-error');el.hidden=!message;el.textContent=message||'';}
function stopAnalysis(name,reset=false){
  const s=state[name],p=prefix(name);
  if(s.worker){s.worker.terminate();s.worker=null;}
  updateAnalysisStatus(name,reset?'Ready':'Stopped');$(p+'-progress').hidden=true;
  if(reset){s.output=null;showAnalysisError(name,'');renderAnalysis(name);}
}
const parseList=value=>{const values=value.split(',').map(v=>v.trim());if(values.some(v=>!v))return [];return values.map(Number);};
function readAnalysisSettings(name){
  const p=prefix(name),iterations=Number($(p+'-iterations').value),experiments=Number($(p+'-experiments').value);
  if(name==='simulation')return {iterations,experiments,length:Number($('sim-length').value)};
  return {iterations,experiments,algorithm:$('opt-algorithm').value,lengths:parseList($('opt-lengths').value),steps:parseList($('opt-steps').value)};
}
function runAnalysis(name){
  const s=state[name],p=prefix(name);
  if(s.running)return;
  const controls=[...$(name+'-panel').querySelectorAll('input:not([type=text])')];
  if(controls.some(el=>!el.reportValidity()))return;
  const settings=readAnalysisSettings(name);
  showAnalysisError(name,'');s.started=performance.now();s.output=null;renderAnalysis(name);
  const localWorker=new Worker(new URL('./worker.js',import.meta.url),{type:'module'});
  s.worker=localWorker;updateAnalysisStatus(name,'Running '+(name==='simulation'?'Simulation':'Optimization')+'…',true);
  $(p+'-progress').hidden=false;$(p+'-progress-bar').value=0;$(p+'-progress-label').textContent='0%';
  localWorker.onmessage=({data:{progress,output,error}})=>{
    if(s.worker!==localWorker)return;
    if(progress){const pct=Math.floor(100*progress.completed/progress.total);$(p+'-progress-bar').value=pct;$(p+'-progress-label').textContent=pct+'% ('+progress.completed+'/'+progress.total+')';return;}
    s.worker=null;localWorker.terminate();$(p+'-progress').hidden=true;
    if(error){showAnalysisError(name,error);updateAnalysisStatus(name,'Experiment Unavailable');return;}
    s.output=output;s.duration=elapsedText(s.started);updateAnalysisStatus(name,'Experiment Ready');renderAnalysis(name);
  };
  localWorker.onerror=()=>{localWorker.terminate();s.worker=null;$(p+'-progress').hidden=true;updateAnalysisStatus(name,'Experiment Unavailable');showAnalysisError(name,'Could not start the analysis worker.');};
  localWorker.postMessage({id:1,mode:name,settings});
}
function rankOrder(results,order){
  if(order==='default')return METHODS;
  const valid=name=>!results[name].error&&Number.isFinite(results[name].mse);
  return [...METHODS].sort((a,b)=>{
    if(valid(a)!==valid(b))return valid(a)?-1:1;
    if(!valid(a))return 0;
    return (order==='asc'?1:-1)*(results[a].mse-results[b].mse);
  });
}
function ranking(results,selected,onSelect,order){
  const max=Math.max(...METHODS.map(m=>results[m].mse||0));
  return rankOrder(results,order).map(name=>{
    const r=results[name],button=document.createElement('button');button.type='button';button.className='rank-row'+(selected===name?' selected':'');button.setAttribute('aria-pressed',String(selected===name));
    const label=document.createElement('span');label.className='rank-name';label.textContent=name;
    const track=document.createElement('span');track.className='rank-track';const bar=document.createElement('span');bar.className='rank-bar';bar.style.display='block';bar.style.width=(r.error?0:Math.max(1,100*r.mse/max))+'%';track.append(bar);
    const value=document.createElement('span');value.className='rank-mse';value.textContent=r.error?'Unstable':fmt(r.mse);button.append(label,track,value);button.onclick=()=>onSelect(name);return button;
  });
}
function renderAnalysis(name){
  const s=state[name],o=s.output;
  if(name==='simulation'){
    const best=o?[...METHODS].filter(n=>!o.results[n].error).sort((a,b)=>o.results[a].mse-o.results[b].mse)[0]:null;
    s.selected=o?'Wiener':null;$('sim-best').textContent=best||'—';$('sim-mse').textContent=best?fmt(o.results[best].mse):'—';$('sim-count').textContent=o?o.experiments:'—';$('sim-duration').textContent=o?'Duration: '+s.duration:'Not Run';
    if(o)renderSimulationRanking();
    else $('sim-ranking').innerHTML='<p class="hint">Run a simulation to compare the seven algorithms.</p>';
  }else{
    $('opt-best-length').textContent=o?o.best.length:'—';$('opt-best-step').textContent=o&&o.best.step!==null?o.best.step.toFixed(3).replace(/0+$/,'').replace(/\.$/,''):o?'N/A':'—';$('opt-mse').textContent=o?fmt(o.best.mse):'—';$('opt-duration').textContent=o?'Duration: '+s.duration:'Not Run';$('opt-method').textContent=o?o.algorithm:$('opt-algorithm').value;
    if(o)renderOptimizationTable(o);
    else $('opt-table').innerHTML='<p class="hint">Run optimization to find the best combination.</p>';
  }
  drawAnalysis(name);
}
function renderSimulationRanking(){
  const s=state.simulation;$('sim-ranking').replaceChildren(...ranking(s.output.results,s.selected,name=>{s.selected=name;renderSimulationRanking();drawAnalysis('simulation');},$('sim-sort').dataset.order));
}
function renderOptimizationTable(o){
  const table=document.createElement('table');table.className='result-table';
  const head=document.createElement('thead'),row=document.createElement('tr');
  const cols=o.steps.length?o.steps:[null];
  for(const name of ['Filter Length',...cols.map(v=>v===null?'MSE':String(v))]){const th=document.createElement('th');th.textContent=name;row.append(th);}
  head.append(row);table.append(head);
  const body=document.createElement('tbody');
  for(const L of o.lengths){
    const tr=document.createElement('tr'),label=document.createElement('td');label.textContent=L;tr.append(label);
    for(const mu of cols){const cand=o.candidates.find(c=>c.length===L&&c.step===mu),td=document.createElement('td');td.textContent=cand.error?'Unstable':fmt(cand.mse);if(cand.length===o.best.length&&cand.step===o.best.step)td.className='best-cell';tr.append(td);}
    body.append(tr);
  }
  table.append(body);$('opt-table').replaceChildren(table);
}
function drawAnalysis(name){
  const s=state[name],o=s.output;
  if(name==='simulation'){
    const valid=o?METHODS.filter(n=>!o.results[n].error):[];
    legend($('sim-legend'),valid);legend($('sim-conv-legend'),valid);
    lineChart($('sim-performance'),valid.map(name=>({name,values:o.results[name].performance})),{xMax:o?.iterations||2000,xLabel:'Iterations',yLabel:'MSE (dB)',selected:s.selected});
    lineChart($('sim-convergence'),valid.map(name=>({name,values:o.results[name].residual})),{xMax:o?.iterations||2000,xLabel:'Iterations',yLabel:'Error',selected:s.selected,envelope:true});
  }else{
    if(!o){$('opt-legend').replaceChildren();lineChart($('opt-chart'),[]);return;}
    const uses=o.steps.length>0,axis=uses?[...o.steps].sort((a,b)=>a-b):[...o.lengths].sort((a,b)=>a-b);
    const min=axis[0],max=axis.at(-1),positions=axis.map(v=>max===min?.5:(v-min)/(max-min));
    const series=uses?o.lengths.map((L,i)=>({name:'L = '+L,color:COLORS[i%COLORS.length],values:axis.map(mu=>{const c=o.candidates.find(x=>x.length===L&&x.step===mu);return c.error?NaN:10*Math.log10(Math.max(c.mse,1e-20));}),positions,points:true,bestIndex:L===o.best.length?axis.indexOf(o.best.step):-1})):[{name:'MSE',values:axis.map(L=>{const c=o.candidates.find(x=>x.length===L);return c.error?NaN:10*Math.log10(Math.max(c.mse,1e-20));}),positions,points:true,bestIndex:axis.indexOf(o.best.length)}];
    legend($('opt-legend'),series.map(s=>s.name));lineChart($('opt-chart'),series,{xLabel:uses?'Step Size':'Filter Length',yLabel:'MSE (dB)',xTicks:axis.map((v,i)=>({p:positions[i],label:String(v)}))});
  }
}
function refreshOpt(){
  const uses=USES_STEP($('opt-algorithm').value);$('opt-step-control').hidden=!uses;
  const lengths=parseList($('opt-lengths').value),steps=parseList($('opt-steps').value);
  $('opt-combinations').textContent=lengths.length*(uses?steps.length:1)+' Parameter Combinations';
  if(!state.optimization.output)$('opt-method').textContent=$('opt-algorithm').value;
}
for(const name of ['simulation','optimization']){
  const p=prefix(name);
  for(const el of $(name+'-panel').querySelectorAll('aside input, aside select'))el.addEventListener('input',()=>{if(state[name].output&&!state[name].running)updateAnalysisStatus(name,'Parameters Changed · Run Again');});
  $(p+'-run').addEventListener('click',()=>runAnalysis(name));$(p+'-stop').addEventListener('click',()=>stopAnalysis(name));
  $(p+'-reset').addEventListener('click',()=>{$(p+'-iterations').value=2000;$(p+'-experiments').value=200;if(name==='simulation')$('sim-length').value=10;else{$('opt-algorithm').value='LMS';$('opt-lengths').value=LENGTHS.join(', ');$('opt-steps').value=STEPS.join(', ');refreshOpt();}stopAnalysis(name,true);});
}
for(const id of ['opt-algorithm','opt-lengths','opt-steps'])$(id).addEventListener('input',refreshOpt);
const observer=new ResizeObserver(()=>{if(mode==='noise'){drawWave();drawNoisePlots();}else drawAnalysis(mode);});
for(const el of document.querySelectorAll('.workspace'))observer.observe(el);
for(const [id,render] of [['noise-sort',renderNoiseRanking],['sim-sort',()=>{if(state.simulation.output)renderSimulationRanking();}]]){
  const button=$(id);
  button.addEventListener('click',()=>{
    const order=button.dataset.order==='asc'?'desc':'asc';
    button.dataset.order=order;
    button.textContent=order==='asc'?'↑':'↓';
    button.title=order==='asc'?'Sort MSE High to Low':'Sort MSE Low to High';
    button.setAttribute('aria-label',button.title);
    render();
  });
  $(id+'-reset').addEventListener('click',()=>{
    button.dataset.order='default';button.textContent='↕';button.title='Sort MSE Low to High';button.setAttribute('aria-label',button.title);render();
  });
}
refreshOpt();controls();changeMode('simulation');
