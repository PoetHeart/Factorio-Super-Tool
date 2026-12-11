// Reproducible orthographic mesh renderer. Run with Node, no packages or game art.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {deflateSync} from 'node:zlib';
import {podModel} from './pod-model.mjs';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const out=path.join(root,'super-item-pack','graphics','drill'), demo=path.join(root,'preview');
for(const d of [out,demo]) fs.mkdirSync(d,{recursive:true});
const W=256,H=256,N=24,AA=2,PI=Math.PI,TAU=PI*2;
const add=(a,b)=>a.map((v,i)=>v+b[i]),sub=(a,b)=>a.map((v,i)=>v-b[i]),mul=(a,s)=>a.map(v=>v*s);
const dot=(a,b)=>a.reduce((v,x,i)=>v+x*b[i],0),cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const unit=a=>mul(a,1/(Math.sqrt(dot(a,a))||1)),mid=(a,b)=>mul(add(a,b),.5);
const colors={base:[50,63,63],frame:[83,112,112],edge:[157,179,170],shadow:[35,46,46],gear:[128,139,131],steel:[169,177,167],gold:[194,136,52],bright:[244,187,79],dark:[42,48,43],rust:[110,75,47],rubber:[38,43,44],lamp:[117,242,192],copper:[172,103,55],red:[191,75,45]};
let tris=[];
function tr(a,b,c,col){tris.push([a,b,c,colors[col]||col]);}
function quad(a,b,c,d,col){tr(a,b,c,col);tr(a,c,d,col);}
function box(x,y,z,w,d,h,col){
 if(Math.min(w,d,h)>.085){
  const b=Math.min(.038,w*.15,d*.15,h*.23);
  const ring=(zz,inset)=>{
   let a=w/2-inset,c=d/2-inset,k=b*.78;
   return [[-a+k,-c],[a-k,-c],[a,-c+k],[a,c-k],[a-k,c],[-a+k,c],[-a,c-k],[-a,-c+k]]
    .map(p=>[x+p[0],y+p[1],zz]);
  };
  const rings=[ring(z,b*.56),ring(z+b,0),ring(z+h-b,0),ring(z+h,b*.70)];
  for(let j=0;j<3;j++)for(let i=0;i<8;i++){let n=(i+1)%8;quad(rings[j][i],rings[j][n],rings[j+1][n],rings[j+1][i],col);}
  for(let i=1;i<7;i++){tr(rings[3][0],rings[3][i],rings[3][i+1],col);tr(rings[0][0],rings[0][i+1],rings[0][i],col);}return;
 }
 const v=[]; for(const k of [0,h])for(const j of [-d/2,d/2])for(const i of [-w/2,w/2])v.push([x+i,y+j,z+k]);
 for(const [a,b,c,e] of [[0,2,3,1],[4,5,7,6],[0,1,5,4],[2,6,7,3],[0,4,6,2],[1,3,7,5]])quad(v[a],v[b],v[c],v[e],col);
}
function tube(a,b,r,col,n=12,r2=r,offset=0){
 const w=unit(sub(b,a)),u=unit(cross(w,Math.abs(w[2])<.85?[0,0,1]:[0,1,0])),v=cross(w,u);
 let prev; for(let i=0;i<=n;i++){const t=offset+TAU*i/n,dir=add(mul(u,Math.cos(t)),mul(v,Math.sin(t))),p=add(a,mul(dir,r)),q=add(b,mul(dir,r2));
 if(prev){quad(prev[0],p,q,prev[1],col);tr(a,p,prev[0],col);tr(b,prev[1],q,col);}prev=[p,q];}
}
function cyl(x,y,z,h,r,col,n=12,r2=r,off=0){tube([x,y,z],[x,y,z+h],r,col,n,r2,off);}
function bolt(x,y,z){cyl(x,y,z,.035,.042,'steel',6);}
function braces(x){for(const s of [-1,1]){tube([x,s*.96,.28],[x,-s*.73,1.02],.057,'frame',6);}}
function model(frame){
 tris=[]; const t=TAU*frame/N;
 // Paired cast skids, bolted feet and recessed drain pan.
 for(const x of [-1.01,1.01]){
  box(x,0,.07,.44,2.51,.16,'shadow');box(x,0,.18,.40,2.42,.16,'frame');
  for(const y of [-1.04,.99]){box(x,y,.02,.55,.46,.10,'rubber');box(x,y,.28,.53,.34,.085,'edge');bolt(x-.16,y,.369);bolt(x+.16,y,.369);}
  braces(x);box(x,.01,.97,.19,1.82,.11,'frame');
 }
 box(0,-.84,.21,2.02,.25,.18,'frame');box(0,.87,.24,2.15,.21,.20,'frame');
 box(0,.03,.11,1.62,1.49,.075,'dark');
 for(let j=0;j<9;j++)box(0,-.58+j*.14,.186,1.48,.035,.035,'gear');
 // Output chute and returning slats. A small oscillation follows the eccentric drive.
 const pulse=Math.cos(2*t)*.035;
 box(0,-.98+pulse,.38,.82,1.22,.12,'rust');box(0,-.98+pulse,.50,.69,1.25,.05,'rubber');
 for(const x of [-.405,.405]){box(x,-.99+pulse,.49,.08,1.26,.19,'gold');box(x,-1.53+pulse,.66,.095,.17,.04,'bright');}
 for(let j=0;j<8;j++)box(0,-1.52+.15*(j+((frame%6)/6))+pulse,.552,.61,.047,.025,'steel');
 // Two openly visible screw flights. Opposed helical gears run half a stroke apart.
 for(const side of [-1,1]){
  const x=side*.46, y=.19, a=side*t+(side>0?PI:0),z=.13+.105*(1+Math.cos(a));
  cyl(x,y,z-.04,.22,.035,'steel',14,.14,a);
  cyl(x,y,z+.11,.77,.108,'gear',16);
  let prev;for(let i=0;i<=64;i++){
   const h=i/64,th=a+side*h*TAU*2.6,rad=.19+.115*Math.min(1,h*3);
   const pt=(r,dz)=>[x+r*Math.cos(th),y+r*Math.sin(th),z+.105+.72*h+dz];
   const now=[pt(.102,0),pt(rad,0),pt(rad,-.047)];
   if(prev){quad(prev[0],prev[1],now[1],now[0],'steel');quad(prev[1],prev[2],now[2],now[1],'gold');}prev=now;
  }
  cyl(x,y,z+.86,.25,.16,'steel',16);cyl(x,y,1.15,.22,.21,'rust',16);
  cyl(x,y,1.25,.17,.255,'gold',16);cyl(x,y,1.42,.22,.207,'frame',16);
  for(let i=0;i<4;i++)cyl(x,y,1.44+i*.054,.018,.239,'edge',16);
  cyl(x,y,1.67,.05,.224,'gear',16);cyl(x,y,1.72,.045,.175,'dark',16);
  for(let i=0;i<6;i++){let d=i*TAU/6+a;const v=[x+.132*Math.cos(d),y+.132*Math.sin(d),1.776];tube([x,y,1.78],v,.020,'steel',5);}
 }
 // Two portal uprights, diagonal ties and rear gearbox; the front of the head is open.
 for(const x of [-.94,.94]){
  box(x,.64,.36,.23,.26,1.25,'frame');box(x,.64,1.51,.31,.32,.15,'gold');
  tube([x,-.80,.37],[x,.59,1.40],.085,'gear',8);tube([x,-.80,.37],[x,-.24,.785],.112,'gold',8);
  tube([x,.62,1.53],[x*.50,.18,1.38],.095,'frame',6);
  for(const z of [.49,.77,1.05,1.33])box(x,.485,z,.20,.043,.05,'edge');
 }
 box(0,.65,1.44,2.10,.30,.20,'frame');box(0,.47,1.49,1.72,.075,.105,'gold');
 for(let i=0;i<8;i++){const x=-.79+.20*i;quad([x,.429,1.49],[x+.08,.429,1.49],[x+.15,.429,1.598],[x+.07,.429,1.598],'dark');}
 box(0,.96,.48,1.19,.70,.58,'frame');box(0,.96,1.06,1.25,.74,.08,'edge');
 for(let i=0;i<7;i++)box(-.48+i*.16,1.0,1.144,.075,.50,.036,'dark');
 for(const x of [-.91,.91]){box(x,-.65,.34,.32,.63,.20,'gold');for(let i=0;i<3;i++)box(x,-.84+i*.17,.54,.25,.048,.028,'dark');}
 // Supply lines, ceramic collars and twin green run lamps on the back cover.
 for(const x of [-.68,.68]){const v=[[x,1.04,.52],[x,1.02,.98],[x,.9,1.22],[x,.51,1.25],[x*.73,.23,1.43]];
  for(let i=1;i<v.length;i++)tube(v[i-1],v[i],.047,'copper',9);
  cyl(x,1.04,.51,.08,.083,'steel');}
 for(const x of [-.41,.41]){box(x,1.33,.75,.23,.054,.15,'dark');box(x,1.363,.80,.14,.023,.054,'lamp');}
 for(const side of [-1,1]){
  const x=side*.94;
  for(const y of [-.80,.60]){tube([x-.102,y,.48],[x+.102,y,.48],.088,'steel',8);}
  for(const y of [.40,.86])bolt(x,y,1.66);
  // Rubber hydraulic hoses sag from the manifold to each spindle.
  const hose=[[side*.62,.84,1.24],[side*.72,.66,1.34],[side*.72,.40,1.21],
    [side*.67,.22,1.13],[side*.55,.08,1.20]];
  for(let i=1;i<hose.length;i++)tube(hose[i-1],hose[i],.033,'rubber',8);
  for(const p of [hose[0],hose[4]])cyl(p[0],p[1],p[2]-.025,.07,.057,'copper',8);
  for(let n=0;n<5;n++)box(side*.95,-.89+n*.103,.565,.066,.023,.018,'bright');
 }
 for(const x of [-.54,.54])for(const y of [.74,1.19])bolt(x,y,1.146);
 return tris;
}
const light=unit([-.58,-.75,1.25]),view=unit([0,0.84,1]),right=unit(cross([0,0,1],light)),up=cross(light,right);
const shSize=300;
function raster(pts,ww,hh,visit){
 const [a,b,c]=pts;const dx1=b[0]-a[0],dy1=b[1]-a[1],dx2=c[0]-a[0],dy2=c[1]-a[1],det=dx1*dy2-dx2*dy1;
 if(Math.abs(det)<.002)return;
 const l=Math.max(0,Math.floor(Math.min(a[0],b[0],c[0]))),r=Math.min(ww-1,Math.ceil(Math.max(a[0],b[0],c[0])));
 const t=Math.max(0,Math.floor(Math.min(a[1],b[1],c[1]))),bt=Math.min(hh-1,Math.ceil(Math.max(a[1],b[1],c[1])));
 for(let y=t;y<=bt;y++)for(let x=l;x<=r;x++){let px=x+.5-a[0],py=y+.5-a[1],i=(px*dy2-py*dx2)/det,j=(py*dx1-px*dy1)/det;
 if(i>=-.0001&&j>=-.0001&&i+j<=1.0001)visit(x,y,i,j,1-i-j);}
}
function render(mesh,d,groundShadow=true){
 const ang=d*PI/2,co=Math.cos(ang),si=Math.sin(ang),rot=p=>[p[0]*co-p[1]*si,p[0]*si+p[1]*co,p[2]];
 const faces=mesh.map(([a,b,c,m])=>[rot(a),rot(b),rot(c),m]);
 const shadow=new Float32Array(shSize*shSize).fill(-99);
 const sp=p=>[shSize/2+dot(p,right)*55,shSize/2+dot(p,up)*55,dot(p,light)];
 const lit=(x,y,z)=>{const q=sp([x,y,z]),i=Math.floor(q[0]),j=Math.floor(q[1]);return (shadow[j*shSize+i]??-99) <= q[2]+.042;};
 for(const [a,b,c] of faces){const q=[sp(a),sp(b),sp(c)]; raster(q,shSize,shSize,(x,y,i,j,k)=>{let n=y*shSize+x;shadow[n]=Math.max(shadow[n],q[0][2]*k+q[1][2]*i+q[2][2]*j);});}
 const ww=W*AA, hh=H*AA,zbuf=new Float32Array(ww*hh).fill(-99),pix=Buffer.alloc(ww*hh*4);
 const proj=p=>[(128+58*p[0])*AA,(151+55*(p[1]-.84*p[2]))*AA,dot(p,view)];
 // Transparent cast shadows on the ground use the same depth map as self-shadowing.
 for(let y=0;y<hh;y++)for(let x=0;x<ww;x++){let wx=(x/AA-128)/58,wy=(y/AA-151)/55;
 if(groundShadow&&!lit(wx,wy,0)){let n=(y*ww+x)*4;pix[n]=18;pix[n+1]=20;pix[n+2]=18;pix[n+3]=83;}}
 const half=unit(add(light,view));
 for(const [a,b,c,m] of faces){let n=unit(cross(sub(b,a),sub(c,a)));if(dot(n,view)<0)n=mul(n,-1);
 const diff=Math.max(0,dot(n,light)),spec=Math.pow(Math.max(0,dot(n,half)),13)*27;
 const q=[proj(a),proj(b),proj(c)];raster(q,ww,hh,(x,y,i,j,k)=>{
 let dep=q[0][2]*k+q[1][2]*i+q[2][2]*j,idx=y*ww+x;if(dep<zbuf[idx])return;zbuf[idx]=dep;
 let wx=a[0]*k+b[0]*i+c[0]*j,wy=a[1]*k+b[1]*i+c[1]*j,wz=a[2]*k+b[2]*i+c[2]*j, sun=lit(wx,wy,wz)?1:.22;
 const grain=Math.sin(Math.floor(wx*190)*12.9+Math.floor(wy*190)*78.2+Math.floor(wz*190)*43.4)*4327.21;
 let texture=(grain-Math.floor(grain)-.5)*10 + 1.5*Math.sin(wx*168+wy*17+wz*115);
 const grime=.055*Math.sin(wx*8+wy*11+wz*5)*Math.sin(wx*15-wy*7+wz*13);
 let f=.44+.13*n[2]+.53*sun*diff+.055*Math.min(wz,1.5)+grime,b0=idx*4;
 for(let l=0;l<3;l++)pix[b0+l]=Math.min(255,Math.max(0,m[l]*f+spec*sun+texture));pix[b0+3]=255;
 });}
 const dst=Buffer.alloc(W*H*4);
 for(let y=0;y<H;y++)for(let x=0;x<W;x++){let v=[0,0,0,0];
 for(let j=0;j<AA;j++)for(let i=0;i<AA;i++){let h=4*((y*AA+j)*ww+x*AA+i),a=pix[h+3];for(let l=0;l<3;l++)v[l]+=pix[h+l]*a;v[3]+=a;}
 let o=(y*W+x)*4;for(let l=0;l<3;l++)dst[o+l]=Math.round(v[l]/(v[3]||1));dst[o+3]=Math.round(v[3]/(AA*AA));}
 return dst;
}
const crcTable=Uint32Array.from({length:256},(_,i)=>{let c=i;for(let j=0;j<8;j++)c=c&1?0xedb88320^(c>>>1):c>>>1;return c>>>0;});
function u32(n){const b=Buffer.alloc(4);b.writeUInt32BE(n);return b;}
function chunk(t,b){const k=Buffer.from(t);let c=0xffffffff;for(const a of [k,b])for(const v of a)c=crcTable[(c^v)&255]^(c>>>8);return Buffer.concat([u32(b.length),k,b,u32((c^0xffffffff)>>>0)]);}
const sig=Buffer.from([137,80,78,71,13,10,26,10]);
const hdr=(w,h)=>chunk('IHDR',Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])]));
function compressed(p,w,h){const buf=Buffer.alloc(h*(w*4+1));for(let y=0;y<h;y++){let o=y*(w*4+1),s=y*w*4;buf[o]=1;
 for(let i=0;i<w*4;i++)buf[o+1+i]=p[s+i]-(i>=4?p[s+i-4]:0);}return deflateSync(buf,{level:7});}
function png(p,w,h){return Buffer.concat([sig,hdr(w,h),chunk('IDAT',compressed(p,w,h)),chunk('IEND',Buffer.alloc(0))]);}
if(process.argv.includes('--pods')){
 const dir=path.join(root,'super-item-pack','graphics','orbit');fs.mkdirSync(dir,{recursive:true});
 tris=[];podModel({box,tube,cyl,quad});
 const atlas=Buffer.alloc(512*512*4);
 for(let i=0;i<16;i++){
  const frame=render(tris,i/4,false);
  for(let y=0;y<128;y++)for(let x=0;x<128;x++){
   const from=((Math.floor(y*1.45)+52)*256+Math.floor(x*1.45)+35)*4,to=((Math.floor(i/4)*128+y)*512+(i%4)*128+x)*4;
   frame.copy(atlas,to,from,from+4);
  }
  if(i===6){
   const icon=Buffer.alloc(64*64*4);
   for(let y=0;y<64;y++)for(let x=0;x<64;x++){
    const from=((47+Math.floor(y*2.9))*256+35+Math.floor(x*2.9))*4;frame.copy(icon,(y*64+x)*4,from,from+4);
   }
   fs.writeFileSync(path.join(dir,'icon.png'),png(icon,64,64));
  }
 }
 fs.writeFileSync(path.join(dir,'pods.png'),png(atlas,512,512));
 for(const kind of ['shadow','flare']){
  const pixels=Buffer.alloc(64*64*4);
  for(let y=0;y<64;y++)for(let x=0;x<64;x++){
   const dx=(x-31.5)/31.5,dy=(y-31.5)/31.5,dist=Math.hypot(dx,kind==='shadow'?dy*1.6:dy);
   const light=Math.exp(-4.4*dist),base=4*(y*64+x);
   const rgb=kind==='shadow'?[26,29,25]:[Math.min(255,68+760*light),253,219];
   for(let c=0;c<3;c++)pixels[base+c]=rgb[c];
   pixels[base+3]=kind==='shadow'?Math.round(95*Math.max(0,1-dist)**1.07):Math.round(255*Math.max(0,(light-.016)/.7));
  }
  fs.writeFileSync(path.join(dir,kind+'.png'),png(pixels,64,64));
 }
 process.exit(0);
}
const sheet=Array.from({length:4},()=>Buffer.alloc(W*6*H*4*4)),names=['north','east','south','west'];
const pw=2*W,ph=2*H,anim=[sig,hdr(pw,ph),chunk('acTL',Buffer.concat([u32(N),u32(0)]))];let seq=0;
for(let f=0;f<N;f++){
 const mesh=model(f),gallery=Buffer.alloc(pw*ph*4);
 for(let d=0;d<4;d++){
  const b=render(mesh,d);
  if(f===0&&d===2){let small=Buffer.alloc(64*64*4);for(let y=0;y<64;y++)for(let x=0;x<64;x++){let v=[0,0,0,0];for(let j=0;j<4;j++)for(let i=0;i<4;i++){let k=((y*4+j)*W+x*4+i)*4,a=b[k+3];for(let l=0;l<3;l++)v[l]+=b[k+l]*a;v[3]+=a;}let k=(y*64+x)*4;for(let l=0;l<3;l++)small[k+l]=Math.round(v[l]/(v[3]||1));small[k+3]=Math.round(v[3]/16);}fs.writeFileSync(path.join(out,'icon.png'),png(small,64,64));}
  for(let y=0;y<H;y++){
   b.copy(sheet[d],((Math.floor(f/6)*H+y)*W*6+f%6*W)*4,y*W*4,(y+1)*W*4);
   for(let x=0;x<W;x++){const j=(y*W+x)*4,k=((Math.floor(d/2)*H+y)*pw+d%2*W+x)*4,a=b[j+3]/255;
    const grid=(Math.abs((x+16)%44-22)<.8||Math.abs((y+12)%41-20)<.8)?5:0;
    const n=4*(1-Math.hypot((x-128)/160,(y-128)/160))+grid;
    for(let c=0;c<3;c++)gallery[k+c]=Math.round(b[j+c]*a+([40,48,48][c]+n)*(1-a));gallery[k+3]=255;}
  }
 }
 const ctl=Buffer.alloc(26);ctl.writeUInt32BE(seq++,0);ctl.writeUInt32BE(pw,4);ctl.writeUInt32BE(ph,8);ctl.writeUInt16BE(1,20);ctl.writeUInt16BE(20,22);
 anim.push(chunk('fcTL',ctl));const bytes=compressed(gallery,pw,ph);anim.push(f?chunk('fdAT',Buffer.concat([u32(seq++),bytes])):chunk('IDAT',bytes));
 if(!f)fs.writeFileSync(path.join(demo,'drill-still.png'),png(gallery,pw,ph));
}
for(let d=0;d<4;d++)fs.writeFileSync(path.join(out,names[d]+'.png'),png(sheet[d],W*6,H*4));
anim.push(chunk('IEND',Buffer.alloc(0)));fs.writeFileSync(path.join(demo,'twin-drill.png'),Buffer.concat(anim));
console.log('Rendered four 24-frame drill sheets, icon and animated PNG preview.');
