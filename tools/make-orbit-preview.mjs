// Encode successive Factorio screenshots as a lossless animated PNG with cropped delta frames.
import fs from 'node:fs';
import path from 'node:path';
import {inflateSync, deflateSync} from 'node:zlib';

const [directory, output] = process.argv.slice(2);
const files = fs.readdirSync(directory).filter(name => /^frame-\d+\.png$/.test(name)).sort();
if(files.length < 30) throw Error('Expected at least 30 graphical frames');
const crcTable = Array.from({length:256}, (_,i) => {
  for(let j=0;j<8;j++) i = i&1 ? 0xedb88320^(i>>>1) : i>>>1;
  return i>>>0;
});
const signature = Buffer.from([137,80,78,71,13,10,26,10]);
function u32(n){const bytes=Buffer.alloc(4);bytes.writeUInt32BE(n);return bytes;}
function chunk(name,payload){
  const raw = Buffer.concat([Buffer.from(name), payload]);
  let crc=0xffffffff;
  for(const byte of raw) crc=crcTable[(crc^byte)&255]^(crc>>>8);
  return Buffer.concat([u32(payload.length),raw,u32((crc^0xffffffff)>>>0)]);
}
function paeth(a,b,c){
  const p=a+b-c, da=Math.abs(p-a),db=Math.abs(p-b),dc=Math.abs(p-c);
  return da<=db && da<=dc ? a : db<=dc ? b : c;
}
function readFrame(name){
  const file=fs.readFileSync(path.join(directory,name)), data=[];
  const width=file.readUInt32BE(16),height=file.readUInt32BE(20);
  const bpp=file[25]===2 ? 3 : file[25]===6 ? 4 : 0;
  if(file[24]!==8 || !bpp || file[28]!==0) throw Error('Unsupported screenshot format');
  for(let i=8;i<file.length;){
    const size=file.readUInt32BE(i);
    if(file.toString('ascii',i+4,i+8)==='IDAT') data.push(file.subarray(i+8,i+8+size));
    i+=12+size;
  }
  const packed=inflateSync(Buffer.concat(data)),row=width*bpp,pixels=Buffer.alloc(row*height);
  for(let y=0;y<height;y++){
    const filter=packed[y*(row+1)];
    for(let i=0;i<row;i++) {
      const at=y*row+i,a=i>=bpp?pixels[at-bpp]:0,b=y?pixels[at-row]:0,c=y&&i>=bpp?pixels[at-row-bpp]:0;
      const prediction=filter===1?a:filter===2?b:filter===3?(a+b)>>1:filter===4?paeth(a,b,c):0;
      pixels[at]=packed[y*(row+1)+1+i]+prediction;
    }
  }
  return {width,height,pixels,bpp};
}
let previous,seq=0,changedFrames=0;
const parts=[signature];
for(const name of files){
  const {width,height,pixels,bpp}=readFrame(name);
  let left=width,top=height,right=-1,bottom=-1;
  const different = k => !previous || pixels[k]!==previous[k] || pixels[k+1]!==previous[k+1] || pixels[k+2]!==previous[k+2];
  if(!previous){
    parts.push(chunk('IHDR',Buffer.concat([u32(width),u32(height),Buffer.from([8,6,0,0,0])])),
      chunk('acTL',Buffer.concat([u32(files.length),u32(0)])));
    left=top=0;right=width-1;bottom=height-1;
  } else {
    for(let y=0;y<height;y++)for(let x=0;x<width;x++)if(different((y*width+x)*bpp)){
      if(x<left)left=x;if(x>right)right=x;if(y<top)top=y;if(y>bottom)bottom=y;
    }
    if(right<0){left=top=right=bottom=0;} else {changedFrames++;}
  }
  const w=right-left+1,h=bottom-top+1,control=Buffer.alloc(26);
  for(const [i,n] of [seq++,w,h,left,top].entries())control.writeUInt32BE(n,i*4);
  control.writeUInt16BE(1,20);control.writeUInt16BE(20,22);control[25]=previous?1:0;
  parts.push(chunk('fcTL',control));
  const raw=Buffer.alloc(h*(1+w*4));
  for(let y=0;y<h;y++){
    const start=y*(1+w*4);raw[start]=1;let last=[0,0,0,0];
    for(let x=0;x<w;x++){
      const k=((y+top)*width+x+left)*bpp;
      const rgba=different(k)?[pixels[k],pixels[k+1],pixels[k+2],255]:[0,0,0,0];
      for(let c=0;c<4;c++)raw[start+1+x*4+c]=rgba[c]-last[c];last=rgba;
    }
  }
  const bytes=deflateSync(raw,{level:8});
  parts.push(previous?chunk('fdAT',Buffer.concat([u32(seq++),bytes])):chunk('IDAT',bytes));
  previous=pixels;
}
if(changedFrames<25)throw Error('Expected visible motion across the orbit sequence');
parts.push(chunk('IEND',Buffer.alloc(0)));fs.writeFileSync(output,Buffer.concat(parts));
console.log('SIP-QA PASS graphical preview with '+files.length+' real game frames, '+changedFrames+' frame changes');
