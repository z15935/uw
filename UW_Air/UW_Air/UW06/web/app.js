'use strict';
const $=id=>document.getElementById(id);
const icon=name=>'<svg viewBox="0 0 24 24" stroke="currentColor" fill="none" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'+icons[name]+'</svg>';
const esc=x=>String(x??'').replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const label=(id,str)=>$(id).textContent=str;
const qs=args=>new URLSearchParams(args);
const sleep=ms=>new Promise(done=>setTimeout(done,ms));
document.querySelectorAll('[data-i]').forEach(el=>el.insertAdjacentHTML('afterbegin',icon(el.dataset.i)));
let sid='demo', state, audio, gain, position=0, started=0, playing=false;
let live=false, nextStart=0, sources=new Set(), waves=[], total=0, generation=0, replayId=0;
let useAI=true, loading=false, notice, dialogMode='', lastVolume=68, liveUid='', liveStart=0;
let peaks=[], version=-1, serial=0, seen=new Set(), bufferMs=120, output='', changedAt=0;
let refreshId=0;
const format=seconds=>[Math.floor(seconds/60),Math.floor(seconds%60)].map(x=>String(x).padStart(2,'0')).join(':');
const nameOf=s=>s==='demo'?'水下通信演练':s;
const speaker=r=>r.speaker||'身份待确认';
const lineBy=id=>state.rows.find(r=>r.uid===id);
const audioURL=r=>'/audio?'+qs({sid,uid:r.uid});

async function request(path,body){
  const opts=body?{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(body)}:{};
  const res=await fetch(path,opts);
  const result=await res.json();
  if(!res.ok)throw Error(result.error||'请求失败');
  return result;
}
function toast(msg){
  clearTimeout(notice);
  label('toast',msg); $('toast').hidden=false;
  notice=setTimeout(()=>$('toast').hidden=true,3700);
}
window.addEventListener('unhandledrejection',e=>toast(e.reason.message||'操作失败，请重试'));
function modal(mode,title,html){
  dialogMode=mode;
  label('modalTitle',title);
  $('content').innerHTML=html;
  if(!$('modal').open)$('modal').showModal();
}
const closeModal=()=>$('modal').close();
$('close').onclick=closeModal;
$('modal').onclose=()=>dialogMode='';
function pending(){return state.alerts.filter(a=>!a.ack)}
function alertCard(a){
  const r=lineBy(a.uid);
  return '<div class="alert '+(a.ack?'handled':'')+'"><div class="flex"><b>'+esc(a.tags)+'</b><span class="time">'+r.time+'</span></div><p>'+esc(a.original)+'</p><div class="flex"><span>'+esc(speaker(r))+'</span>'+
  (a.ack?'<span>已确认 · '+esc(a.operator)+' '+esc(a.ack.slice(11))+'</span>':'<button class="ack" data-ack="'+esc(a.uid)+'">人工确认</button>')+'</div></div>';
}
function popup(a){
  $('popup').innerHTML='<div class="flex"><b>收到告警 · 课程演示</b><button data-dismiss="1">'+icon('X')+'</button></div>'+alertCard(a);
  $('popup').dataset.uid=a.uid;
  $('popup').hidden=false;
}
function renderAlerts(){
  const unhandled=pending();
  label('count',unhandled.length||'');
  const a=unhandled[0]||state.alerts[0];
  $('latest').innerHTML=a?alertCard(a):'<div class="muted">当前会话暂无告警</div>';
  const fresh=unhandled.filter(item=>!seen.has(item.uid));
  if(fresh.length)popup(fresh[0]);
  else if(!$('popup').hidden){
    const item=unhandled.find(a=>a.uid===$('popup').dataset.uid);
    if(item)popup(item);else $('popup').hidden=true;
  }
  state.alerts.forEach(a=>seen.add(a.uid));
  if(dialogMode==='alerts')openAlerts();
}
function openAlerts(){
  modal('alerts','告警中心 · '+pending().length+' 条待确认',
    state.alerts.map(alertCard).join('')||'<p>本次会话暂无告警。</p>');
}
$('warnings').onclick=$('all').onclick=openAlerts;
function confirmAlert(id){
  const a=state.alerts.find(a=>a.uid===id);
  modal('confirm','核对原话并确认','<p>'+lineBy(id).time+'　'+esc(speaker(lineBy(id)))+'</p><p>'+esc(a.original)+'</p><form id="ackForm"><label>确认人<input id="operator" class="field" maxlength="32" required value="'+esc(localStorage.operator||'')+'" placeholder="输入姓名或值班编号"></label><button class="primary">确认并记录</button></form>');
  $('ackForm').onsubmit=async e=>{
    e.preventDefault();
    const operator=$('operator').value.trim();
    if(!operator)return;
    await request('/ack',{sid,uid:id,operator});
    localStorage.operator=operator;
    closeModal();$('popup').hidden=true;
    await refresh();toast('已记录确认人和时间');
  };
}
function renderLines(){
  const names=[...new Set(state.rows.map(speaker))];
  const filter=$('person').value;
  $('person').innerHTML='<option value="">全部成员</option>'+names.map(n=>'<option>'+esc(n)+'</option>').join('');
  if(names.includes(filter))$('person').value=filter;
  const query=$('search').value.trim().toLowerCase();
  const rows=state.rows.filter(r=>(!$('person').value||speaker(r)===$('person').value)&&
    (speaker(r)+r.text).toLowerCase().includes(query));
  label('stats',rows.length+' 条记录');
  liveControl()
  const follow=$('lines').scrollHeight-$('lines').scrollTop-$('lines').clientHeight<35;
  $('lines').innerHTML=rows.map(r=>{
    const n=speaker(r);
    const tag=state.alerts.find(a=>a.uid===r.uid);
    return '<div class="line" data-uid="'+esc(r.uid)+'"><div class="face '+(names.indexOf(n)%2?'green':'')+'">'+esc(n[0])+'</div><div><div class="who"><b>'+esc(n)+'</b><span class="time">'+r.time+'</span>'+
      (r.score!=null?'<span class="muted">相似度 '+Number(r.score).toFixed(2)+'</span>':'')+
      (tag?'<span class="warn">'+(tag.ack?'已确认':'告警')+'</span>':'')+'</div><p>'+esc(r.text||'等待字幕')+
      (!r.final&&r.text?' <small class="muted">转写中</small>':'')+'</p></div>'+
      (r.size?'<button data-row="'+esc(r.uid)+'" title="回放这句">'+icon('Play')+'</button>':'')+'</div>';
  }).join('')||'<div class="empty">'+(state.rows.length?'没有匹配的记录':'等待成员 05 发送音频和字幕')+'</div>';
  if(live&&follow)$('lines').scrollTop=$('lines').scrollHeight;
}
$('search').oninput=$('person').onchange=renderLines;
function renderChat(){
  const chatKey=JSON.stringify([sid,state.chats.length,loading,useAI]);
  if($('chat').dataset.key===chatKey)return;
  $('chat').dataset.key=chatKey;
  const log=state.chats.map(c=>'<div class="bubble">'+esc(c.question)+'</div><div class="response">'+esc(c.answer)+'</div><details><summary>'+esc(c.source)+' · '+c.refs.length+' 条原文'+(c.truncated?'（节选）':'')+'</summary><p>'+esc(c.refs.join('\n'))+'</p></details>').join('');
  $('chat').innerHTML=log+(loading?'<p class="muted">正在核对会话原文…</p>':log?'':'<div class="welcome"><strong>想了解哪段通话？</strong><p>可以按人查询位置、追问设备状态，或生成带原话时间的通信摘要。</p></div>');
  $('chat').scrollTop=$('chat').scrollHeight;
  label('engine',useAI?'Qwen2.5 · 本地':'原文检索');
  $('send').disabled=loading;
}
async function ask(question){
  if(!question.trim()||loading)return;
  const current=sid;
  loading=true;$('question').value='';renderChat();
  try{await request('/ask',{sid,question,ai:useAI});}
  finally{loading=false;if(sid===current)await refresh();renderChat();}
}
$('ask').onsubmit=e=>{e.preventDefault();ask($('question').value)};
$('question').onkeydown=e=>{
  if(e.key==='Enter'&&!e.shiftKey&&!e.isComposing){e.preventDefault();ask(e.target.value)}
};
$('engine').onclick=()=>{useAI=!useAI;renderChat();toast(useAI?'已启用本地模型':'已切换为原文检索，告警独立运行')};
function quality(all=false){
  const gaps=state.rows.reduce((n,r)=>n+r.gaps,0);
  const fields=sid==='demo'?state.meta:{'音频包缺口':gaps,'播放缓冲':bufferMs+' ms',...state.meta};
  return Object.entries(fields).slice(0,all?100:3).map(([k,v])=>
    '<div class="flex info"><span class="muted">'+esc(k)+'</span><b>'+esc(typeof v==='object'?JSON.stringify(v):v)+'</b></div>').join('');
}
$('info').onclick=()=>modal('info','接收详情',quality(true)+'<p class="muted">会话编号　'+esc(sid)+'</p>');
function paint(){
  label('sessionTitle',nameOf(sid));
  const entry=state.sessions.find(s=>s.sid===sid);
  label('sub',sid==='demo'?'演示会话　·　合成语音与预置字幕　·　2 位说话人':'本机接入　·　'+entry.created.replace('T',' '));
  $('quality').innerHTML=quality();
  renderAlerts();renderLines();renderChat();
  if(dialogMode==='info')$('info').click();
}
async function refresh(){
  const current=sid;
  const id=++refreshId;
  const data=await request('/state?'+qs({sid}));
  if(sid!==current||id!==refreshId)return;
  state=data;version=data.version;paint();
}
async function switchSession(id,listen=false){
  refreshId++;
  closeModal();stop();$('popup').hidden=true;
  sid=id;generation++;version=-1;position=0;waves=[];peaks=[];total=0;
  const token=generation;
  $('person').value='';$('search').value='';
  const initial=await request('/state?'+qs({sid}));
  if(token!==generation)return;
  state=initial;
  serial=state.serial;version=state.version;
  seen=new Set(state.alerts.map(a=>a.uid));
  paint();updatePlayer();
  if(listen)await startLive();
  else if(state.rows.some(r=>r.size))await buildWave();
  if(token===generation)listenLoop(token);
}
$('desk').onclick=()=>window.scrollTo({top:0,behavior:'smooth'});
$('library').onclick=async()=>{
  await refresh();
  modal('library','会话记录','<input id="find" class="field" placeholder="搜索会话名称或日期">'+state.sessions.map(s=>
    '<button class="item" data-session="'+esc(s.sid)+'"><span>'+esc(nameOf(s.sid))+'<br><small class="muted">'+s.created.replace('T',' ')+'</small></span>'+icon('ArrowRight')+'</button>').join(''));
  $('find').oninput=e=>document.querySelectorAll('.item').forEach(el=>el.style.display=el.textContent.includes(e.target.value.trim())?'flex':'none');
};
$('new').onclick=()=>{
  modal('new','新建接收会话','<form id="create"><label>会话编号<input class="field" id="sid" required maxlength="70" value="RX-'+Date.now().toString().slice(-7)+'"></label><p>把同一编号交给 04 和 05。点击开始后，接收台将播放新到的音频。</p><button class="primary">开始监听</button></form>');
  $('create').onsubmit=async e=>{
    e.preventDefault();const id=$('sid').value.trim();
    if(state.sessions.some(s=>s.sid===id)){toast('编号已存在，请从会话记录中打开');return}
    await enableAudio();await request('/new',{sid:id});await switchSession(id,true);
  };
};
$('export').onclick=async()=>{
  const data=await request('/export?'+qs({sid}));
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([JSON.stringify(data,null,2)],{type:'application/json'}));
  a.download=sid+'-通信记录.json';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),3000);
};
document.addEventListener('click',e=>{
  const el=e.target.closest('button');if(!el)return;
  const d=el.dataset;
  if(d.session)switchSession(d.session);
  if(d.ack)confirmAlert(d.ack);
  if(d.dismiss)$('popup').hidden=true;
  if(d.q)ask(d.q);
  if(d.row)playRow(d.row);
});

async function enableAudio(){
  if(!audio){
    audio=new AudioContext();
    gain=audio.createGain();gain.connect(audio.destination);changeVolume();
    audio.onstatechange=()=>{if(audio.state==='interrupted')toast('音频设备中断，请从设置中重新选择输出')};
  }
  await audio.resume();
}
function changeVolume(){
  const volume=Number($('volume').value);
  if(gain)gain.gain.value=volume/100;
  label('percent',volume+'%');$('mute').innerHTML=icon(volume?'Volume2':'VolumeX');
}
$('volume').oninput=changeVolume;
$('mute').onclick=()=>{const v=Number($('volume').value);if(v)lastVolume=v;$('volume').value=v?0:lastVolume;changeVolume()};
async function devices(){return (await navigator.mediaDevices.enumerateDevices()).filter(d=>d.kind==='audiooutput'&&d.deviceId&&d.deviceId!=='default')}
$('settings').onclick=async()=>{
  await enableAudio();
  const list=await devices();
  modal('settings','播放设置','<label>输出设备<select id="device" class="field"><option value="">系统默认扬声器</option>'+list.map((d,i)=>'<option value="'+esc(d.deviceId)+'">'+esc(d.label||'输出 '+(i+1))+'</option>').join('')+'</select></label>'+
  '<button class="link" id="discover">允许浏览器列出音频设备</button><p class="muted">列出全部设备可能需要浏览器的麦克风权限，授权后立即关闭输入。</p><label>实时播放缓冲（毫秒）<input id="buffer" class="field" type="number" min="40" max="1500" value="'+bufferMs+'"></label><button id="apply" class="primary">保存设置</button>');
  $('device').value=output;
  $('discover').onclick=async()=>{
    try{
      const s=await navigator.mediaDevices.getUserMedia({audio:true});
      s.getTracks().forEach(t=>t.stop());$('settings').click();
    }catch{label('discover','设备权限未开启，请在系统中选择默认输出')}
  };
  $('apply').onclick=async()=>{
    try{
      const target=$('device').value;
      if(target!==output){await audio.setSinkId(target);output=target}
      bufferMs=Math.min(1500,Math.max(40,Number($('buffer').value)||120));
      closeModal();paint();toast('播放设置已保存');
    }catch{label('discover','切换失败，请使用系统默认输出')}
  };
};
navigator.mediaDevices?.addEventListener('devicechange',async()=>{
  if(output&&!(await devices()).some(d=>d.deviceId===output)){
    await audio.setSinkId('');output='';toast('设备已断开，已恢复默认输出');
  }
});
function surface(id){
  const c=$(id),w=c.clientWidth,h=c.clientHeight,d=window.devicePixelRatio||1;
  if(c.width!==Math.round(w*d)||c.height!==Math.round(h*d)){c.width=Math.round(w*d);c.height=Math.round(h*d)}
  const ctx=c.getContext('2d');ctx.setTransform(d,0,0,d,0,0);ctx.clearRect(0,0,w,h);
  return {ctx,w,h};
}
function background(){
  const {ctx,w,h}=surface('water');
  for(let j=0;j<43;j++){
    ctx.beginPath();
    for(let x=0;x<=w;x+=3){
      const y=h*.75+j*3+Math.sin(x/w*5+j*.04)*34-68*Math.exp(-((x/w-.9)**2)/.038);
      if(x===0)ctx.moveTo(x,y);else ctx.lineTo(x,y);
    }
    ctx.lineWidth=.65;ctx.strokeStyle='rgba(64,169,235,.4)';ctx.stroke();
  }
}
function draw(){
  const {ctx,w,h}=surface('wave');
  ctx.strokeStyle='#c5eaff20';ctx.lineWidth=1;
  for(let i=0;i<=6;i++){
    const x=i*(w-1)/6+.5;
    ctx.beginPath();ctx.moveTo(x,0);ctx.lineTo(x,h);ctx.stroke();
  }
  const progress=total?position/total:0;
  for(let x=0;x<w;x+=3.3){
    const a=peaks[Math.floor(x/w*peaks.length)]||0;
    const size=Math.max(1.6,Math.min(1,Math.sqrt(a)*1.22)*h*.9);
    ctx.fillStyle=x/w<progress?'#edffff':(x%17<7?'#67d8fc':'#4cb8f4');
    ctx.fillRect(x,(h-size)/2,2,size);
  }
  if(!live&&total){
    ctx.fillStyle='#57f4d3';ctx.fillRect(progress*(w-2),0,2,h);
  }
}
function compress(samples,count){
  const result=[];
  for(let i=0;i<count;i++){
    let peak=0;
    for(let j=Math.floor(i*samples.length/count);j<(i+1)*samples.length/count;j++)peak=Math.max(peak,Math.abs(samples[j]||0));
    result.push(peak);
  }
  return result;
}
function updatePlayer(){
  const rate=state.rows.find(r=>r.size)?.rate;
  label('rate',rate?(rate/1000)+' kHz　/　16 bit　/　单声道':'PCM　/　单声道');
  label('ptext',live?'实时监听':playing?'正在回放':sid==='demo'?'演示录音':total?'录音回放':'等待接入');
  label('clock',format(position));
  label('duration',live?'':total?'/ '+format(total):'');
  $('play').innerHTML=icon(live?'Square':playing?'Pause':'Play');
  $('play').setAttribute('aria-label',live?'停止监听':playing?'暂停':'播放');
  $('ticks').innerHTML=Array.from({length:7},(_,i)=>'<span>'+(live?(i===6?'现在':(i-6)+'s'):format(total*i/6))+'</span>').join('');
  draw();
}
async function buildWave(){
  const token=generation;
  const list=state.rows.filter(r=>r.size);
  const collected=[];let len=0;
  for(const r of list){
    const res=await fetch(audioURL(r));
    if(!res.ok)throw Error('录音读取失败');
    const data=await res.arrayBuffer();
    if(token!==generation||live)return;
    const pcm=new Int16Array(data,44);
    const duration=pcm.length/r.rate;
    collected.push({uid:r.uid,rate:r.rate,pcm,offset:len,duration});
    len+=duration;
  }
  if(token!==generation||live)return;
  waves=collected;total=len;
  peaks=waves.flatMap(w=>compress(w.pcm,Math.max(1,Math.round(w.duration/len*600))).map(a=>a/32768));
  updatePlayer();
}
function schedule(pcm,rate,at,offset=0){
  const buffer=audio.createBuffer(1,pcm.length,rate);
  const channel=buffer.getChannelData(0);
  for(let i=0;i<pcm.length;i++)channel[i]=pcm[i]/32768;
  const node=audio.createBufferSource();
  node.buffer=buffer;node.connect(gain);sources.add(node);
  node.onended=()=>sources.delete(node);
  node.start(at,offset);
  return at+buffer.duration-offset;
}
function stop(){
  replayId++;live=false;playing=false;nextStart=0;
  for(const node of sources)node.stop();
  sources.clear();
  document.querySelectorAll('.line.active').forEach(el=>el.classList.remove('active'));
  if(state)updatePlayer();
}
function highlight(uid){
  for(const node of document.querySelectorAll('.line'))node.classList.toggle('active',node.dataset.uid===uid);
}
async function playRow(uid=null){
  stop();
  const token=replayId;
  await enableAudio();
  if(!waves.length||sid!=='demo')await buildWave();
  if(token!==replayId)return;
  if(!waves.length)return toast('还没有可回放的音频');
  const only=waves.find(w=>w.uid===uid);
  if(only)position=only.offset;
  if(position>=total-.01)position=0;
  const base=position;
  const until=only?only.offset+only.duration:total;
  started=audio.currentTime+.035;
  for(const w of waves){
    if(w.offset+w.duration>base&&w.offset<until)
      schedule(w.pcm,w.rate,started+Math.max(0,w.offset-base),Math.max(0,base-w.offset));
  }
  playing=true;updatePlayer();
  let prior=null;
  function tick(){
    if(token!==replayId)return;
    position=Math.min(until,base+Math.max(0,audio.currentTime-started));
    const current=waves.find(w=>w.offset<=position&&w.offset+w.duration>position);
    if(current&&prior!==current.uid){
      highlight(current.uid);prior=current.uid;
      const a=pending().find(a=>a.uid===prior);if(a)popup(a);
    }
    label('clock',format(position));draw();
    if(position>=until){stop();return}
    requestAnimationFrame(tick);
  }
  tick();
}
async function startLive(){
  stop();await enableAudio();
  live=true;position=0;total=0;peaks=[];waves=[];nextStart=0;liveStart=audio.currentTime;
  updatePlayer();
}
function playPackets(chunks){
  for(const chunk of chunks){
    const pcm=new Int16Array(Uint8Array.from(atob(chunk.data),x=>x.charCodeAt(0)).buffer);
    if(!nextStart||nextStart<audio.currentTime)nextStart=audio.currentTime+bufferMs/1000;
    nextStart=schedule(pcm,chunk.rate,nextStart);
    peaks=peaks.concat(compress(pcm,Math.max(1,Math.round(60*pcm.length/chunk.rate))).map(a=>a/32768)).slice(-360);
    liveUid=chunk.uid;
  }
  if(chunks.length){
    position=audio.currentTime-liveStart;
    label('clock',format(position));draw();highlight(liveUid);
    label('rate',chunks.at(-1).rate/1000+' kHz　/　16 bit　/　单声道');
  }
}
$('play').onclick=async()=>{
  if(live){stop();position=0;await refresh();await buildWave();return}
  if(playing){stop();return}
  if(sid!=='demo'&&!total){await startLive();return}
  await playRow();
};
$('rewind').onclick=()=>{if(live)return toast('请先停止实时监听');position=0;playRow()};
$('wave').onclick=e=>{
  if(live||!total)return;
  position=e.offsetX/$('wave').clientWidth*total;
  if(playing)playRow();else updatePlayer();
};
function liveControl(){
  if(sid==='demo'||live)return;
  const b=document.createElement('button');b.textContent='实时监听';b.className='link';
  b.onclick=async()=>{if(!live){await startLive();renderLines()}};
  $('stats').append(b);
}
async function listenLoop(token){
  while(token===generation){
    try{
      const data=await request('/listen?'+qs({sid,after:serial,v:version}));
      if(token!==generation)return;
      $('health').innerHTML='<i></i>本机在线';$('health').className='';
      serial=data.n;
      if(live)playPackets(data.chunks);
      if(data.overflow&&live)toast('播放队列已溢出，完整录音可稍后回放');
      if(data.v!==version&&Date.now()-changedAt>230){
        changedAt=Date.now();
        await refresh();
        if(live)highlight(liveUid);
      }else if(data.v!==version)await sleep(24);
    }catch(err){
      $('health').className='off';$('health').innerHTML='<i></i>正在重连';await sleep(900);
    }
  }
}
window.onresize=()=>{background();draw()};
background();
const requestedSession = new URLSearchParams(location.search).get('sid');
switchSession(requestedSession && /^[A-Za-z0-9_-]{1,70}$/.test(requestedSession) ? requestedSession : 'demo');

