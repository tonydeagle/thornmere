// Render short, silent lighting cues onto the four fixed prints. Every cue
// fades completely before the final hold, leaving the original pixels intact.
#include <png.h>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include <random>
using namespace std;
constexpr int W=3440,H=1440;
#ifdef VIGIL
constexpr int FPS=24,N=FPS*15;
#else
constexpr int FPS=30,N=120;
#endif
struct Pixel {unsigned char r,g,b;};
static_assert(sizeof(Pixel)==3);
vector<Pixel> paper(W*H), out(W*H);
float sq(float x){return x*x;}
float sat(float x){return clamp(x,0.f,1.f);}
float ease(float a,float b,float x){float f=sat((x-a)/(b-a));return f*f*(3-2*f);}
float bell(float x){return expf(-x*x);}
unsigned char channel(float x){return (unsigned char)clamp(x+.5f,0.f,255.f);}
void light(int x,int y,float intensity){
  if(x<0||x>=W||y<0||y>=H)return;
  auto &p=out[y*W+x];
  p={channel(p.r+intensity),channel(p.g+.92f*intensity),channel(p.b+.72f*intensity)};
}
void glow(float x,float y,float radius,float power,float ratio=1){
  if(power<.15f)return;
  for(int j=y-radius*ratio*2;j<=y+radius*ratio*2;j++)
    for(int i=x-radius*2;i<=x+radius*2;i++)
      light(i,j,power*expf(-sq((i-x)/radius)-sq((j-y)/(radius*ratio))));
}
void meteor(float t,float x,float y,float vx,float vy){
  // The luminous trail decays shortly after the head passes.
  for(int i=0;i<340;i++){
    float age=i*.001f, k=(t-age)/.86f;
    if(k<0||k>1)continue;
    float f=ease(0,.22f,k)*ease(1,.62f,k)*expf(-age*14);
    glow(x+vx*k,y+vy*k,1.05f,84*f);
    if(i==0)glow(x+vx*k,y+vy*k,5,74*f);
  }
}
void fireflies(float t,int scene){
  mt19937 random(315+scene);
  auto u=[&](){return generate_canonical<float,20>(random);};
  for(int i=0;i<39;i++){
    float z=.45f+u()*.65f, phi=u()*6.283f, start=.1f+u()*1.88f;
    float a=t-start, life=1.05f+u()*.65f;
    float x=(scene==1? 850+u()*1940:100+u()*1090);
    float y=(scene==1?960+u()*360:1000+u()*355);
    float f=ease(0,.4f,a)*ease(life,life-.64f,a);
    x+=z*(45*a+18*sinf(3*a+phi)); y-=z*(76*a+12*cosf(4*a+phi));
    glow(x,y,11*z,27*f); glow(x,y,2.65f*z,202*f);
  }
}
void glints(float t,int scene){
  mt19937 random(174);
  auto u=[&](){return generate_canonical<float,20>(random);};
  for(int i=0;i<260;i++){
    float x=u(),y=u(),a=t-u()*3.15f;
    if(a<0||a>.48f)continue;
    if(scene==3){x=490+x*780; y=865+y*515;}
    else {x=75+x*1830;y=930+y*330;}
    int index=int(y)*W+int(x);
    if(paper[index].r<95)continue;
    float f=ease(0,.18f,a)*ease(.48f,.18f,a);
    glow(x+a*14,y,8,136*f,.19f);
    glow(x+a*14,y,13,28*f,.8f);
  }
}
int main(int argc,char**argv){
  if(argc!=3)return 2;
  int scene=atoi(argv[1]);
  png_image image{};image.version=PNG_IMAGE_VERSION;
  if(!png_image_begin_read_from_file(&image,argv[2])||image.width!=W||image.height!=H||scene<1||scene>4)return 3;
  image.format=PNG_FORMAT_RGB;
  if(!png_image_finish_read(&image,nullptr,paper.data(),0,nullptr))return 4;
  // The first light comes from the moon, the windows, or the lantern.
  const float originX[]={0,685,2735,989,2965},originY[]={0,484,594,398,294};
  const float ox=originX[scene],oy=originY[scene];
  vector<float> delay(W*H),mask(W*H);
  for(int j=0;j<H;j++)for(int i=0;i<W;i++){
    int k=j*W+i;
    float dx=i-ox,dy=j-oy,r=hypotf(dx,dy);
    delay[k]=.00046f*r + .08f*sinf(.008f*i+.009f*j)+.045f*cosf(.014f*j);
    if(scene==2)mask[k]=expf(-sq(dx/155)-sq(dy/100));
    if(scene==3)mask[k]=ease(852,896,j)*bell(dx/430)*sat((paper[k].r-14.f)/140);
    if(scene==4 && dx<0 && j<565)
      mask[k]=ease(0,60,-dx)*ease(2630,1410,-dx)*bell((dy+.076f*dx)/(5-dx*.038f));
  }
  for(int frame=0;frame<N;frame++){
    float t=frame/float(FPS);
    #ifdef VIGIL
    float fade=ease(0,1,t);
    float curtain=ease(0,1.65f,t)*ease((N-1)/float(FPS),13.45f,t);
    float pulse=.5f+.5f*cosf(1.55f*(t-1.4f));
#else
    float fade=ease(0,.56f,t)*ease(3.74f,2.58f,t);
#endif
    #pragma omp parallel for schedule(static)
    for(int j=0;j<H;j++){
      float shimmer=.17f*sinf(j*.31f-6*t)+.12f*cosf(j*.122f+3.7f*t);
      for(int i=0;i<W;i++){
        int k=j*W+i;
        Pixel p=paper[k];
        float exposure=.38f+.62f*ease(-.06f,1.54f,t-delay[k]);
        float extra=0;
        if(scene==2){
          exposure+=mask[k]*fade*(.17f+.06f*sinf(t*6));
          if(j>615&&j<1120)exposure+=.17f*fade*bell((i-300-485*t+.6f*(j-790))/310)*sat(p.r/125.f);
        }else if(scene==3&&j>=852){
          exposure+=mask[k]*fade*(shimmer+.1f*sinf(i*.022f+j*.15f-t*4));
          // Foreshortened ring waves centred on the end of the punt pole.
          if(i>495&&i<1360&&j>1010&&j<1190){
            float d=hypotf(i-926.f,(j-1049.f)*5.f);
            for(int n=0;n<3;n++){
              float age=t-.38f-.52f*n;
#ifdef VIGIL
              age=fmodf(t,4.5f)-.38f-.52f*n;
#endif
              if(age<=0)continue;
              float dist=d-154*sqrtf(age);
              extra+=fade*ease(0,.22f,age)*ease(2.4f,1.33f,age)*(84*bell(dist/4)-57*bell((dist+7)/6));
            }
          }
        }else if(scene==4){
          float beam=mask[k];
#ifdef VIGIL
          exposure*=1-.78f*beam*(1-pulse);
          beam*=pulse;
#endif
          if(beam>.002f){
            float reach=ease(0,1,t*1.25f-(ox-i)*.00043f);
            exposure*=1-beam*(1-reach);
            extra=fade*beam*(22+19*bell((t-1.4f)/.4f));
          }
          if(j>825&&i<2180)exposure+=.2f*fade*bell((i-260*t-.85f*j+600)/320);
        }
        out[k]={channel(p.r*exposure+extra),channel(p.g*exposure+extra*.92f),channel(p.b*exposure+extra*.74f)};
      }
    }
#ifdef VIGIL
    if(scene<=2){
      for(int v=0;v<5;v++) fireflies((t-2.95f*v)*.82f,scene);
      if(scene==2)glow(ox,oy,132,19+13*pulse);
    }else{
      for(int v=0;v<4;v++)glints(t-3.67f*v,scene);
    }
    if(scene==1)meteor(t-6,2920,91,-598,240);
    if(scene==2)meteor(t-9,1740,69,-420,164);
    if(scene==3)meteor(t-3,2550,82,-428,189);
    if(scene==4){glow(ox,oy,70,87*pulse);glow(ox,oy,230,26*pulse);}
    if(curtain<1){
      #pragma omp parallel for schedule(static)
      for(int k=0;k<W*H;k++){auto &p=out[k];p={channel(p.r*curtain),channel(p.g*curtain),channel(p.b*curtain)};}
    }
#else
    if(scene==1){meteor(t-.66f,2780,110,-685,292);fireflies(t,1);}
    if(scene==2){glow(ox,oy,116,28*fade);fireflies(t,2);meteor(t-1.48f,1760,91,-435,151);}
    if(scene==3){glints(t,3);meteor(t-.47f,2570,74,-483,209);}
    if(scene==4){
      glow(ox,oy,63,fade*(54+26*bell((t-1.26f)/.32f)));
      glow(ox,oy,170,24*fade);glints(t,4);
    }
    if(frame>=114 && !equal(out.begin(),out.end(),paper.begin(),[](Pixel a,Pixel b){return a.r==b.r&&a.g==b.g&&a.b==b.b;}))return 5;
#endif
    if(fwrite(out.data(),sizeof(Pixel),out.size(),stdout)!=out.size())return 6;
  }
}
