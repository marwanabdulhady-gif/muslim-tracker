import * as THREE from 'three';
import { shared } from './geo';

/**
 * Draws the scene once into two buffers (colour + "ink info": normal, part id, depth),
 * then composes the storybook look: brown ink lines, soft contact shade, paper grain.
 */
const FRAG = /* glsl */ `
precision highp float;
in vec2 v;
layout(location=0) out highp vec4 o;
uniform sampler2D tC, tI;
uniform vec2 res, tanH;
uniform float dpr, uNight, uWipe, uLine, uTime, uClear;
uniform vec2 uFog;
float h21(vec2 p){ vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33); return fract((q.x+q.y)*q.z); }
float vn(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
  return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y); }
float inv(vec4 i){ return i.w<.01?0.:1./i.w; }
vec3 toS(vec3 c){ return mix(c*12.92,1.055*pow(max(c,vec3(0.)),vec3(1./2.4))-.055,step(.0031308,c)); }
vec3 paper(vec2 p){
  vec3 day=vec3(.968,.925,.83), nt=vec3(.34,.29,.385);
  vec3 c=mix(day,nt,uNight);
  c*=.97+.05*vn(p/(90.*dpr));
  return c;
}
void main(){
  vec2 px=1./res, fc=v*res;
  vec2 w=(vec2(vn(fc/(20.*dpr)),vn(fc/(20.*dpr)+37.))-.5)*1.5*dpr;
  vec2 uv=v+w*px;
  vec4 c0=texture(tC,uv), i0=texture(tI,uv);
  float d=i0.w<.01?1e4:i0.w;
  vec3 col=c0.rgb;
  // ---- contact shade ----
  if(d<1e3){
    vec3 n=vec3(i0.xy,0.); n.z=sqrt(max(0.,1.-dot(n.xy,n.xy)));
    vec3 P=vec3((uv*2.-1.)*tanH*d,-d);
    float rot=fract(52.9829189*fract(dot(gl_FragCoord.xy,vec2(.06711056,.00583715))))*6.283;
    float R=min(.55/(d*tanH.y*2.)*res.y, 70.*dpr), ao=0.;
    for(int k=0;k<9;k++){
      float a=rot+float(k)*2.399, r=(float(k)+.6)/9.;
      vec2 q=uv+vec2(cos(a),sin(a))*r*R*px;
      float ds=texture(tI,q).w; if(ds<.01) continue;
      vec3 D=vec3((q*2.-1.)*tanH*ds,-ds)-P; float L=length(D);
      ao+=max(0.,dot(n,D)/(L+.02)-.12)*(1.-smoothstep(.35,.9,L));
    }
    ao=clamp(ao/9.*1.9,0.,1.);
    col*=mix(vec3(1.),mix(vec3(.5,.36,.30),vec3(.34,.28,.42),uNight),ao);
  }
  // ---- soft shoulder + display transform ----
  float mx=max(col.r,max(col.g,col.b));
  if(mx>.6){ float m2=.6+.4*(1.-exp(-(mx-.6)/.4)); col=mix(col*(m2/mx),vec3(m2),clamp((mx-1.)*.28,0.,.6)); }
  col=toS(clamp(col,0.,1.));
  float lum=dot(col,vec3(.3,.59,.11));
  col=mix(vec3(lum),col,mix(1.02,1.1,uNight));
  // ---- ink ----
  float rad=dpr*clamp(uLine*15./d,.5,1.15), e=0.;
  vec2 dir[4]=vec2[4](vec2(1,0),vec2(0,1),vec2(.72,.72),vec2(-.72,.72));
  for(int k=0;k<4;k++){
    vec2 q=dir[k]*rad*px;
    vec4 a=texture(tI,uv+q), b=texture(tI,uv-q);
    float id=step(.0035,abs(a.z-b.z));
    // a lone odd pixel is noise, a real edge is still there one step further
    if(id>.5) id=step(.0035,abs(texture(tI,uv+q*2.1).z-texture(tI,uv-q*2.1).z));
    float dz=smoothstep(.008,.024,abs(inv(a)+inv(b)-2.*inv(i0))*min(d,200.));
    float nr=smoothstep(.55,.95,distance(a.xy,b.xy))*.75;
    e+=max(max(id,dz),nr);
  }
  e=smoothstep(.2,2.6,e);
  float pencil=.66+.34*vn(fc/(3.2*dpr)+9.);
  e*=pencil*mix(.92,.5,smoothstep(28.,120.,d));
  vec3 ink=mix(vec3(.30,.175,.105),vec3(.15,.095,.13),uNight);
  vec3 bg=paper(fc);
  float a0=c0.a;
  col=mix(bg,col/max(a0,.001)*a0+bg*(1.-a0),step(.01,a0));
  col=mix(col,ink,e);
  col=mix(col,bg,smoothstep(uFog.x,uFog.y,d)*(1.-uClear));
  // ---- paper grain, soft vignette ----
  float g=h21(floor(fc/dpr))*.5+vn(fc/(1.7*dpr))*.5;
  col*=1.+(g-.5)*.055;
  vec2 q=v-.5; col*=1.-dot(q,q)*mix(.16,.5,uNight)*(1.-uClear);
  float alpha=1.;
  if(uClear>.5){ alpha=max(step(.01,a0)*a0,e); }
  // ---- page turn ----
  if(uWipe>0.){
    float bend=.05*sin(v.y*3.1416)+.012*sin(v.y*9.+uTime);
    float t=uWipe<1.?uWipe:uWipe-1.;
    float ed=t*1.28-.14+bend;
    float s=uWipe<1.?ed-v.x:v.x-ed;
    vec3 pg=paper(fc);
    float ln=abs(fract(fc.y/(46.*dpr))-.5)*46.;
    pg=mix(pg,mix(vec3(.72,.79,.82),vec3(.42,.4,.52),uNight),(1.-smoothstep(.4,1.5,ln))*.75);
    pg*=.86+.14*smoothstep(0.,.07,s);
    pg=mix(pg,ink,(1.-smoothstep(0.,1.6*dpr*px.x,abs(s)))*.7);
    col*=mix(1.,.68+.32*smoothstep(0.,.09,-s),step(s,0.));
    col=mix(col,pg,step(0.,s));
  }
  o=vec4(col,alpha);
}`;

export class Pipeline {
  rt: THREE.WebGLRenderTarget;
  mat: THREE.ShaderMaterial;
  private scene = new THREE.Scene();
  private cam = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1);
  dpr = 1;

  constructor(private r: THREE.WebGLRenderer, samples = 4) {
    this.rt = this.makeRt(4, 4, samples);
    this.mat = new THREE.ShaderMaterial({
      glslVersion: THREE.GLSL3,
      depthTest: false,
      depthWrite: false,
      toneMapped: false,
      vertexShader: 'out vec2 v; void main(){ v=position.xy*.5+.5; gl_Position=vec4(position.xy,0.,1.); }',
      fragmentShader: FRAG,
      uniforms: {
        tC: { value: null },
        tI: { value: null },
        res: { value: new THREE.Vector2() },
        tanH: { value: new THREE.Vector2() },
        dpr: { value: 1 },
        uNight: shared.uNight,
        uTime: shared.uTime,
        uWipe: { value: 0 },
        uLine: { value: 1 },
        uClear: { value: 0 },
        uFog: { value: new THREE.Vector2(50, 90) },
      },
    });
    const tri = new THREE.BufferGeometry();
    tri.setAttribute('position', new THREE.Float32BufferAttribute([-1, -1, 0, 3, -1, 0, -1, 3, 0], 3));
    const q = new THREE.Mesh(tri, this.mat);
    q.frustumCulled = false;
    this.scene.add(q);
  }

  private makeRt(w: number, h: number, samples: number) {
    return new THREE.WebGLRenderTarget(w, h, { count: 2, samples, type: THREE.HalfFloatType, minFilter: THREE.LinearFilter, magFilter: THREE.LinearFilter, depthBuffer: true });
  }

  size(w: number, h: number, dpr: number) {
    this.dpr = dpr;
    this.rt.setSize(Math.max(2, Math.round(w * dpr)), Math.max(2, Math.round(h * dpr)));
  }

  render(scene: THREE.Scene, cam: THREE.PerspectiveCamera, target: THREE.WebGLRenderTarget | null = null, rt = this.rt) {
    const u = this.mat.uniforms;
    const r = this.r;
    r.setRenderTarget(rt);
    r.setClearColor(0x000000, 0);
    r.clear();
    r.render(scene, cam);
    u.tC.value = rt.textures[0];
    u.tI.value = rt.textures[1];
    u.res.value.set(rt.width, rt.height);
    const th = Math.tan(THREE.MathUtils.degToRad(cam.fov / 2)) / cam.zoom;
    u.tanH.value.set(th * cam.aspect, th);
    u.dpr.value = target ? 1 : this.dpr;
    r.setRenderTarget(target);
    r.render(this.scene, this.cam);
    r.setRenderTarget(null);
  }

  private snapRt?: THREE.WebGLRenderTarget;
  private snapOut?: THREE.WebGLRenderTarget;
  /** render a small picture with a transparent background, returns a data URL */
  snap(scene: THREE.Scene, cam: THREE.PerspectiveCamera, w: number, h: number) {
    if (!this.snapRt || this.snapRt.width !== w || this.snapRt.height !== h) {
      this.snapRt?.dispose();
      this.snapOut?.dispose();
      this.snapRt = this.makeRt(w, h, 4);
      this.snapOut = new THREE.WebGLRenderTarget(w, h);
    }
    const u = this.mat.uniforms;
    const wipe = u.uWipe.value, n = shared.uNight.value;
    u.uWipe.value = 0;
    u.uClear.value = 1;
    shared.uNight.value = 0;
    this.render(scene, cam, this.snapOut!, this.snapRt);
    u.uWipe.value = wipe;
    u.uClear.value = 0;
    shared.uNight.value = n;
    const buf = new Uint8Array(w * h * 4);
    this.r.readRenderTargetPixels(this.snapOut!, 0, 0, w, h, buf);
    const cv = document.createElement('canvas');
    cv.width = w;
    cv.height = h;
    const g = cv.getContext('2d')!;
    const im = g.createImageData(w, h);
    for (let y = 0; y < h; y++) im.data.set(buf.subarray((h - 1 - y) * w * 4, (h - y) * w * 4), y * w * 4);
    g.putImageData(im, 0, 0);
    return cv.toDataURL('image/png');
  }
}
