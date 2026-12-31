// Übersetzt die Grafikprogramme des Spiels schon während des Herunterladens und auf mehreren Kernen,
// und reicht sie dem Spiel fertig durch. shader.json.gz entsteht mit tools/shader.js.
// Passt etwas nicht (andere Grafikkarte, alter Browser), übersetzt das Spiel wie gewohnt selbst.
(()=>{
 const t0=performance.now(),load=window.fetch;let ready;const done=new Promise(r=>ready=r);setTimeout(ready,30000);
 done.then(()=>console.log('Shader bereit nach',Math.round(performance.now()-t0),'ms'));
 // Das Spielpaket wird erst übergeben, wenn alles übersetzt ist.
 window.fetch=(u,...a)=>{const r=load(u,...a);return /index\.pck/.test(String(u.url||u))?Promise.all([r,done]).then(x=>x[0]):r};
 const start=async()=>{try{
  if(!window.DecompressionStream)return ready();
  const res=await load('shader.json.gz');if(!res.ok)return ready();
  const d=JSON.parse(await new Response(res.body.pipeThrough(new DecompressionStream('gzip'))).text());
  const gl=document.getElementById('canvas').getContext('webgl2',d.context),ext=gl&&gl.getExtension('KHR_parallel_shader_compile');
  if(!ext)return ready();
  for(const e of d.extensions)gl.getExtension(e);
  const texts=d.parts.map(p=>p.map(n=>d.lines[n]).join('\n')),P=WebGL2RenderingContext.prototype,raw={};
  for(const n of Object.getOwnPropertyNames(P)){const q=Object.getOwnPropertyDescriptor(P,n);if(typeof q.value==='function')raw[n]=q.value}
  const call=(n,...a)=>raw[n].apply(gl,a),pool=new Map(),list=[];
  const key=(v,f,a,t)=>v+'\0'+f+'\0'+JSON.stringify(a)+JSON.stringify(t||0);
  let n=0;const next=()=>{const end=Math.min(n+6,d.programs.length);
   for(;n<end;n++){const q=d.programs[n],p=call('createProgram');
    for(const[t,s]of[[gl.VERTEX_SHADER,texts[q.v]],[gl.FRAGMENT_SHADER,texts[q.f]]]){const o=call('createShader',t);call('shaderSource',o,s);call('compileShader',o);call('attachShader',p,o);call('deleteShader',o)}
    for(const[i,a]of q.a)call('bindAttribLocation',p,i,a);
    if(q.t)call('transformFeedbackVaryings',p,q.t[0],q.t[1]);
    call('linkProgram',p);list.push(p);pool.set(key(texts[q.v],texts[q.f],q.a,q.t),p)}
   if(n<d.programs.length)return setTimeout(next,0);
   const wait=()=>list.every(p=>call('getProgramParameter',p,ext.COMPLETION_STATUS_KHR))?ready():setTimeout(wait,50);wait()};next();
  // Ab hier spricht das Spiel mit dem Zeichenfeld: Übersetzen aufschieben, beim Verknüpfen Fertiges einsetzen.
  const shader=new Map(),prog=new Map(),swap=new Map(),of=p=>prog.get(p)||prog.set(p,{s:[],a:[]}).get(p),real=p=>swap.get(p)||p;
  let hits=0,misses=0;window.shaderCount=()=>[hits,misses];
  const compile=s=>{const o=shader.get(s);if(o&&!o.done){o.done=true;call('compileShader',s)}};
  const put=(n,f)=>{gl[n]=f};
  put('createShader',t=>{const s=call('createShader',t);shader.set(s,{t});return s});
  put('shaderSource',(s,x)=>{const o=shader.get(s);o.x=x;o.done=false;call('shaderSource',s,x)});
  put('compileShader',()=>{});
  put('getShaderParameter',(s,q)=>{const o=shader.get(s);return q===gl.COMPILE_STATUS&&o&&!o.done?true:call('getShaderParameter',s,q)});
  put('getShaderInfoLog',s=>{const o=shader.get(s);return o&&!o.done?'':call('getShaderInfoLog',s)});
  put('deleteShader',s=>{const o=shader.get(s);if(o)o.dead=true;call('deleteShader',s)});
  put('attachShader',(p,s)=>{of(p).s.push(s);call('attachShader',p,s)});
  put('bindAttribLocation',(p,i,a)=>{of(p).a.push([i,a]);call('bindAttribLocation',p,i,a)});
  put('transformFeedbackVaryings',(p,v,m)=>{of(p).t=[[...v],m];call('transformFeedbackVaryings',p,v,m)});
  put('linkProgram',p=>{const o=of(p),x=t=>{const s=o.s.find(s=>shader.get(s)?.t===t);return s?shader.get(s).x:''};
   const k=key(x(gl.VERTEX_SHADER),x(gl.FRAGMENT_SHADER),o.a,o.t),r=pool.get(k);
   if(r&&call('getProgramParameter',r,gl.LINK_STATUS)){pool.delete(k);swap.set(p,r);hits++;return}
   misses++;o.s.forEach(compile);call('linkProgram',p)});
  for(const n of['useProgram','getProgramParameter','getProgramInfoLog','getUniformLocation','getUniformBlockIndex','uniformBlockBinding','getAttribLocation','getActiveUniform','getActiveAttrib','getUniformIndices','getActiveUniforms','getActiveUniformBlockParameter','getActiveUniformBlockName','getUniform','validateProgram','getFragDataLocation'])
   put(n,(p,...a)=>call(n,p&&real(p),...a));
  put('deleteProgram',p=>{const r=swap.get(p);if(r){call('deleteProgram',r);swap.delete(p)}prog.delete(p);call('deleteProgram',p)});
 }catch(e){console.log('Shader-Vorbereitung übersprungen',e.message);ready()}};
 document.readyState==='loading'?document.addEventListener('DOMContentLoaded',start):start();
})();
