// Offline CPU sprite baker. Input: front_meshes.gd. Output: 16 headings x 3 ranks per WebP.
// g++ -std=c++17 -O3 tools/front_atlas.cpp -l:libwebp.so.7 -o /tmp/bake
// /tmp/bake /tmp/models.bin Tankobattler/assets/fronts
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <vector>
using namespace std;
extern "C" size_t WebPEncodeRGBA(const uint8_t*,int,int,int,float,uint8_t**);
extern "C" void WebPFree(void*);
struct V {float x,y,z,r,g,b,paint;};
struct Pixel {float z=-100,r=0,g=0,b=0;};
constexpr int cell=128,ss=2,W=ss*cell,width=4*cell,height=12*cell;
struct P {float x,y,z;};
void render(vector<V> const& mesh, int id, int frame, uint8_t* out){
 vector<Pixel> pixels(W*W);
 float angle=frame*6.28318530718f/16,c=cos(angle),s=sin(angle);
 float focus=(id==32?0:id==19||id==25||id==22||id==34||id==28?.1:1.19);
 float scale=W/(id==20||id==23||id==27||id==29?11.3f:10.65f);
 auto project=[&](V v){
  float x=v.x-focus,y=v.y-1.37f,z=v.z;
  float f=c*x-s*z;
  return P{W*.5f+(s*x+c*z)*scale,W*.5f-(.795f*f+.607f*y)*scale,.795f*y-.607f*f};
 };
 for(size_t i=0;i<mesh.size();i+=3){
  auto a=project(mesh[i]),b=project(mesh[i+1]),d=project(mesh[i+2]);
  float ax=b.x-a.x,ay=b.y-a.y,bx=d.x-a.x,by=d.y-a.y;
  float area=ax*by-ay*bx;
  if(abs(area)<.001f)continue;
  float az=(b.z-a.z)*scale,bz=(d.z-a.z)*scale;
  float nx=ay*bz-az*by,ny=az*bx-ax*bz,nz=area;
  float inv=copysign(1.f,nz)/sqrt(nx*nx+ny*ny+nz*nz);
  float key=max(0.f,(-.48f*nx-.58f*ny+.65f*nz)*inv);
  float light=.56f+.67f*key+.18f*max(0.f,(nx-.65f*ny)*inv);
  int x1=max(0,(int)min({a.x,b.x,d.x})),x2=min(W-1,(int)max({a.x,b.x,d.x}));
  int y1=max(0,(int)min({a.y,b.y,d.y})),y2=min(W-1,(int)max({a.y,b.y,d.y}));
  auto v=mesh[i];
  for(int y=y1;y<=y2;y++)for(int x=x1;x<=x2;x++){
   float u=((x+.5f-a.x)*by-(y+.5f-a.y)*bx)/area;
   float w=(ax*(y+.5f-a.y)-ay*(x+.5f-a.x))/area;
   if(u<0||w<0||u+w>1)continue;
   float depth=a.z+(b.z-a.z)*u+(d.z-a.z)*w;
   Pixel &pix=pixels[y*W+x];
   if(depth<=pix.z)continue;
   float val=light;
   if(v.paint>.5f){
    float f=.607f*(W*.5f-y)/scale-.795f*depth;
    float q=(x-W*.5f)/scale;
    float px=c*f+s*q,pz=c*q-s*f;
    float k=sin(px*3+pz*2.3+sin(pz*5)+sin(px*1.9)+id);
    val*=k>.61?1.19f:k<-.55?.71f:1.f;
   }
   pix={depth,val*v.r,val*v.g,val*v.b};
  }
 }
 for(int y=0;y<cell;y++)for(int x=0;x<cell;x++){
  int n=0;float r=0,g=0,b=0;
  for(int j=0;j<ss;j++)for(int k=0;k<ss;k++){
   int idx=(ss*y+j)*W+x*ss+k;
   auto p=pixels[idx];if(p.z<-90)continue;
   float occlusion=1;
   for(int h:{-2,2,-W*2,W*2,-W*5-4,-W*3+3}){
    if(idx+h>=0&&idx+h<W*W&&pixels[idx+h].z>p.z+.13)occlusion-=.061f;
   }
   n++;r+=p.r*occlusion;g+=p.g*occlusion;b+=p.b*occlusion;
  }
  if(!n)continue;
  auto dst=out+4*(width*y+x);
  dst[0]=min(255.f,r*255/n);dst[1]=min(255.f,g*255/n);dst[2]=min(255.f,b*255/n);dst[3]=255*n/(ss*ss);
 }
}
int main(int argc,char**argv){
 if(argc!=3)return 2;
 ifstream file(argv[1],ios::binary);
 for(int i=18;i<36;i++){
  vector<uint8_t> atlas(width*height*4);
  for(int rank=0;rank<3;rank++){
   uint32_t n=0;file.read((char*)&n,4);if(!file||n>1000000||!n||n%3)return 3;
   vector<V> mesh(n);file.read((char*)mesh.data(),sizeof(V)*n);if(!file)return 4;
   for(int j=0;j<16;j++)render(mesh,i,j,&atlas[4*cell*(j%4+(rank*4+j/4)*width)]);
  }
  uint8_t* data=nullptr;auto size=WebPEncodeRGBA(atlas.data(),width,height,width*4,93,&data);
  if(!size)return 5;
  ofstream output(string(argv[2])+"/vehicle"+to_string(i)+".webp",ios::binary);
  output.write((char*)data,size);WebPFree(data);if(!output)return 6;
 }
}
