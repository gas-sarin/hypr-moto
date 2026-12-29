#define _GNU_SOURCE
#include <dlfcn.h>
#include <ucontext.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <hybris/common/binding.h>
#include <fcntl.h>
#include <errno.h>
#include <poll.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <drm/drm.h>
#include <drm/drm_mode.h>
typedef struct { uint32_t w,h,layers,format; uint64_t usage; uint32_t stride,r0; uint64_t r1; } Desc;
static const char *step="inicio";
/* reserva os slots TLS da bionic (tp+16..) para nao pisar na TLS do glibc */
__thread void *bionic_slots[16] __attribute__((tls_model("local-exec"),used));
static void where(const char *tag, unsigned long a){
 FILE *m=fopen("/proc/self/maps","r"); char l[512]; unsigned long lo,hi,off;
 while(m&&fgets(l,sizeof l,m)) if(sscanf(l,"%lx-%lx %*s %lx",&lo,&hi,&off)==3&&a>=lo&&a<hi){ char *p=strchr(l,'/'); printf("%s %s+0x%lx\n",tag,p?p:"[anon]\n",a-lo+off); }
 if(m) fclose(m); }
static void crash(int s, siginfo_t *i, void *u){ ucontext_t *c=u;
 printf("CRASH sinal %d em: %s\nendereco: %p\n",s,step,i->si_addr);
 where("pc",c->uc_mcontext.pc); where("lr",c->uc_mcontext.regs[30]);
 unsigned long *fp=(void*)c->uc_mcontext.regs[29];
 for(int n=0;n<8&&fp&&!((unsigned long)fp&7);n++){ where("bt",fp[1]); if((unsigned long*)fp[0]<=fp) break; fp=(void*)fp[0]; }
 _exit(1); }
static void *load(const char *l){ step=l; void *h=android_dlopen(l,RTLD_NOW); printf("%s: %s\n",l,h?"ok":android_dlerror()); return h; }
#define F(lib,ret,name,...) ret (*name)(__VA_ARGS__) = (void*)android_dlsym(lib,#name); if(!name){printf("sem simbolo %s\n",#name);return 1;}
typedef struct { int version,numFds,numInts; int data[]; } Handle;
#define IO(req,arg) do{ step=#req; int r_=ioctl(fd,req,arg); printf("%s: %s\n",#req,r_?strerror(errno):"ok"); if(r_) return 1; }while(0)
#define Q(req,arg) do{ if(ioctl(fd,req,arg)){ printf("%s: %s\n",#req,strerror(errno)); return 1; } }while(0)
int main(void){
 setvbuf(stdout,0,_IONBF,0); bionic_slots[15]=0; struct sigaction sa={0}; sa.sa_sigaction=crash; sa.sa_flags=SA_SIGINFO;
 sigaction(SIGSEGV,&sa,0); sigaction(SIGABRT,&sa,0); sigaction(SIGBUS,&sa,0); alarm(25);
 int fd=open("/dev/dri/card0",O_RDWR|O_CLOEXEC); if(fd<0){perror("card0");return 1;}
 IO(DRM_IOCTL_SET_MASTER,0);
 uint32_t crtcs[16],conns[16],encs[16],fbs[16];
 struct drm_mode_card_res res={0}; Q(DRM_IOCTL_MODE_GETRESOURCES,&res);
 res.count_fbs=0; if(res.count_crtcs>16||res.count_connectors>16||res.count_encoders>16){puts("recursos demais");return 1;}
 res.crtc_id_ptr=(uintptr_t)crtcs; res.connector_id_ptr=(uintptr_t)conns; res.encoder_id_ptr=(uintptr_t)encs; res.fb_id_ptr=(uintptr_t)fbs;
 Q(DRM_IOCTL_MODE_GETRESOURCES,&res);
 static struct drm_mode_modeinfo modes[64]; uint32_t conn=0,crtc=0;
 for(unsigned i=0;i<res.count_connectors&&!conn;i++){
  struct drm_mode_get_connector c={0}; c.connector_id=conns[i]; Q(DRM_IOCTL_MODE_GETCONNECTOR,&c);
  printf("conector %u tipo %u estado %u modos %u\n",conns[i],c.connector_type,c.connection,c.count_modes);
  if(c.connection!=1||!c.count_modes||c.count_modes>64) continue;
  uint32_t ce[16]; unsigned ne=c.count_encoders; if(ne>16) continue;
  c.count_props=0; c.modes_ptr=(uintptr_t)modes; c.encoders_ptr=(uintptr_t)ce; Q(DRM_IOCTL_MODE_GETCONNECTOR,&c);
  for(unsigned e=0;e<ne&&!crtc;e++){ struct drm_mode_get_encoder en={0}; en.encoder_id=ce[e]; Q(DRM_IOCTL_MODE_GETENCODER,&en);
   for(unsigned k=0;k<res.count_crtcs;k++) if(en.possible_crtcs&(1u<<k)){ crtc=crtcs[k]; break; } }
  conn=conns[i]; }
 if(!conn||!crtc){puts("sem tela/crtc");return 1;}
 printf("modo %ux%u@%u crtc %u\n",modes[0].hdisplay,modes[0].vdisplay,modes[0].vrefresh,crtc);
 void *nw=load("libnativewindow.so"); if(!nw) return 1;
 F(nw,int,AHardwareBuffer_allocate,const Desc*,void**) F(nw,void,AHardwareBuffer_describe,void*,Desc*)
 F(nw,int,AHardwareBuffer_lock,void*,uint64_t,int,const void*,void**) F(nw,int,AHardwareBuffer_unlock,void*,int*)
 F(nw,const Handle*,AHardwareBuffer_getNativeHandle,void*)
 Desc ds={modes[0].hdisplay,modes[0].vdisplay,1,1,0x3|0x30|0x100|0x200|0x800,0,0,0}; void *ahb=0;
 step="alloc"; int r=AHardwareBuffer_allocate(&ds,&ahb); printf("buffer: %d\n",r); if(r) return 1;
 Desc real={0}; AHardwareBuffer_describe(ahb,&real);
 uint32_t *p=0; step="pintar"; if(AHardwareBuffer_lock(ahb,0x30,-1,0,(void**)&p)||!p){puts("lock falhou");return 1;}
 uint32_t cor[3]={0xff0000ff,0xff00ff00,0xffff0000};
 for(unsigned y=0;y<real.h;y++) for(unsigned x=0;x<real.w;x++) p[y*real.stride+x]=cor[y*3/real.h];
 AHardwareBuffer_unlock(ahb,0);
 const Handle *h=AHardwareBuffer_getNativeHandle(ahb); if(!h||h->numFds<1){puts("sem handle");return 1;}
 printf("stride %u fds %d\n",real.stride,h->numFds);
 struct drm_prime_handle ph={0}; int achou=0; step="prime";
 for(int i=0;i<h->numFds;i++){ char k[64],l[128]={0}; snprintf(k,sizeof k,"/proc/self/fd/%d",h->data[i]); if(readlink(k,l,sizeof l-1)<0) l[0]=0;
  long sz=lseek(h->data[i],0,SEEK_END); struct drm_prime_handle t={0}; t.fd=h->data[i]; int r_=ioctl(fd,DRM_IOCTL_PRIME_FD_TO_HANDLE,&t);
  printf("fd[%d] %s tam %ld: %s\n",i,l,sz,r_?strerror(errno):"ok");
  if(!r_&&!achou&&sz>=(long)real.stride*4*real.h){ph=t;achou=1;} }
 if(!achou){puts("nenhum fd importado");return 1;}
 struct drm_mode_fb_cmd2 fb={0}; fb.width=real.w; fb.height=real.h; fb.pixel_format=0x34324241; fb.handles[0]=ph.handle; fb.pitches[0]=real.stride*4;
 IO(DRM_IOCTL_MODE_ADDFB2,&fb);
 struct drm_mode_crtc sc={0}; sc.crtc_id=crtc; sc.fb_id=fb.fb_id; sc.set_connectors_ptr=(uintptr_t)&conn; sc.count_connectors=1; sc.mode=modes[0]; sc.mode_valid=1;
 IO(DRM_IOCTL_MODE_SETCRTC,&sc);
 step="dpms"; { uint32_t ids[64]; uint64_t vals[64]; struct drm_mode_obj_get_properties op={0}; op.obj_id=conn; op.obj_type=DRM_MODE_OBJECT_CONNECTOR; op.count_props=64; op.props_ptr=(uintptr_t)ids; op.prop_values_ptr=(uintptr_t)vals;
  if(!ioctl(fd,DRM_IOCTL_MODE_OBJ_GETPROPERTIES,&op)) for(unsigned i=0;i<op.count_props&&i<64;i++){ struct drm_mode_get_property gp={0}; gp.prop_id=ids[i];
   if(!ioctl(fd,DRM_IOCTL_MODE_GETPROPERTY,&gp)&&!strcmp(gp.name,"DPMS")){ struct drm_mode_connector_set_property sp={0,ids[i],conn};
    int r_=ioctl(fd,DRM_IOCTL_MODE_SETPROPERTY,&sp); printf("DPMS era %llu, ligar: %s\n",(unsigned long long)vals[i],r_?strerror(errno):"ok"); } } }
 const char *L="/sys/class/leds/lcd-backlight/brightness"; char v[16]={0}; int lf=open(L,O_RDWR);
 if(lf>=0){ read(lf,v,15); printf("luz com interface parada: %s",v); lseek(lf,0,0); write(lf,"600",3); close(lf); }
 puts("NA TELA: vermelho, verde, azul por 10s");
 int flips=0,erros=0,ult=0; step="flip";
 for(int i=0;i<100;i++){ struct drm_mode_crtc_page_flip pf={0}; pf.crtc_id=crtc; pf.fb_id=fb.fb_id; pf.flags=DRM_MODE_PAGE_FLIP_EVENT;
  if(ioctl(fd,DRM_IOCTL_MODE_PAGE_FLIP,&pf)){erros++;ult=errno;} else { struct pollfd q={fd,POLLIN,0}; char ev[64]; if(poll(&q,1,500)>0&&read(fd,ev,sizeof ev)>0) flips++; }
  usleep(100000); alarm(20); }
 printf("flips %d, erros %d %s\n",flips,erros,erros?strerror(ult):"");
 lf=open(L,O_RDONLY); if(lf>=0){ memset(v,0,16); read(lf,v,15); printf("luz no fim: %s",v); close(lf); }
 struct drm_mode_crtc off={0}; off.crtc_id=crtc; ioctl(fd,DRM_IOCTL_MODE_SETCRTC,&off);
 unsigned id=fb.fb_id; ioctl(fd,DRM_IOCTL_MODE_RMFB,&id); ioctl(fd,DRM_IOCTL_DROP_MASTER,0); puts("fim"); return 0; }
