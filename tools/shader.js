// Zeichnet alle Grafikprogramme auf, die das Spiel beim Start übersetzt: node shader.js <url> <ziel.json.gz>
const pp=require(process.env.PUPPETEER||'puppeteer-core'),z=require('zlib'),fs=require('fs');
(async()=>{const b=await pp.launch({executablePath:process.env.CHROME||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true,args:['--mute-audio'],defaultViewport:{width:1280,height:720}});
const p=await b.newPage();await p.setRequestInterception(true);p.on('request',r=>r.url().endsWith('shader.js')?r.respond({status:200,contentType:'text/javascript',body:''}):r.continue());
await p.evaluateOnNewDocument(()=>{const P=WebGL2RenderingContext.prototype;window.L=[];window.C=null;window.X=[];const gc=HTMLCanvasElement.prototype.getContext;HTMLCanvasElement.prototype.getContext=function(t,a){if(t=='webgl2'&&this.id=='canvas'&&!C)C={...a};return gc.call(this,t,a)};const src=new Map(),q=new Map();const of=x=>q.get(x)||q.set(x,{a:[],s:[]}).get(x);
 const h=(n,f)=>{const o=P[n];P[n]=function(...a){f.apply(this,a);return o.apply(this,a)}};
 h('shaderSource',(s,t)=>src.set(s,t));h('attachShader',(p,s)=>of(p).s.push(s));h('bindAttribLocation',(p,i,n)=>of(p).a.push([i,n]));h('transformFeedbackVaryings',(p,v,m)=>of(p).t=[[...v],m]);
 h('getExtension',n=>X.includes(n)||X.push(n));h('linkProgram',function(p){const o=of(p);L.push({v:src.get(o.s[1]),f:src.get(o.s[0]),a:o.a,t:o.t})})});
const done=new Promise(r=>p.on('console',m=>m.text()=='BEREIT'&&r()));await p.goto(process.argv[2]);await done;const L=await p.evaluate(()=>window.L),context=await p.evaluate(()=>C),extensions=await p.evaluate(()=>X);console.log(JSON.stringify(context),extensions.length);await b.close();
const lines=[],li=new Map(),parts=[],pi=new Map();const put=t=>{if(!pi.has(t)){pi.set(t,parts.length);parts.push(t.split('\n').map(l=>{if(!li.has(l)){li.set(l,lines.length);lines.push(l)}return li.get(l)}))}return pi.get(t)};
const seen=new Set(),programs=[];for(const q of L){const o={v:put(q.v),f:put(q.f),a:q.a,...(q.t?{t:q.t}:{})};const k=JSON.stringify(o);if(!seen.has(k)){seen.add(k);programs.push(o)}}
const out=z.gzipSync(JSON.stringify({context,extensions,lines,parts,programs}),{level:9});fs.writeFileSync(process.argv[3],out);console.log('Programme',programs.length,'von',L.length,'Größe',out.length)})();
