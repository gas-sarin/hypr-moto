#define _GNU_SOURCE
#include <dlfcn.h>
#include <ucontext.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <hybris/common/binding.h>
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
int main(void){
 setvbuf(stdout,0,_IONBF,0); bionic_slots[15]=0; struct sigaction sa={0}; sa.sa_sigaction=crash; sa.sa_flags=SA_SIGINFO; sigaction(SIGSEGV,&sa,0); sigaction(SIGABRT,&sa,0); sigaction(SIGBUS,&sa,0); alarm(30);
 void *nw=load("libnativewindow.so"), *egl=load("libEGL.so"), *gl=load("libGLESv2.so");
 if(!nw||!egl||!gl) return 1;
 F(egl,void*,eglGetDisplay,void*) F(egl,unsigned,eglInitialize,void*,int*,int*) F(egl,const char*,eglQueryString,void*,int)
 F(egl,unsigned,eglChooseConfig,void*,const int*,void**,int,int*) F(egl,void*,eglCreateContext,void*,void*,void*,const int*)
 F(egl,void*,eglCreatePbufferSurface,void*,void*,const int*) F(egl,unsigned,eglMakeCurrent,void*,void*,void*,void*)
 F(egl,int,eglGetError,void) F(egl,void*,eglGetProcAddress,const char*)
 F(gl,const char*,glGetString,unsigned) F(gl,void,glClearColor,float,float,float,float) F(gl,void,glClear,unsigned)
 F(gl,void,glFinish,void) F(gl,void,glGenTextures,int,unsigned*) F(gl,void,glBindTexture,unsigned,unsigned)
 F(gl,void,glGenFramebuffers,int,unsigned*) F(gl,void,glBindFramebuffer,unsigned,unsigned)
 F(gl,void,glFramebufferTexture2D,unsigned,unsigned,unsigned,unsigned,int) F(gl,unsigned,glCheckFramebufferStatus,unsigned)
 step="eglInitialize"; void *d=eglGetDisplay(0); int a=0,b=0;
 if(!eglInitialize(d,&a,&b)){printf("eglInitialize falhou 0x%x\n",eglGetError());return 1;}
 printf("EGL %d.%d %s\n",a,b,eglQueryString(d,0x3053));
 const char *x=eglQueryString(d,0x3055);
 printf("native_buffer: %d  dmabuf_import: %d\n",!!strstr(x,"EGL_ANDROID_image_native_buffer"),!!strstr(x,"EGL_EXT_image_dma_buf_import"));
 step="contexto";
 int ca[]={0x3040,0x40,0x3033,1,0x3024,8,0x3023,8,0x3022,8,0x3038}; void *cfg; int n=0;
 eglChooseConfig(d,ca,&cfg,1,&n); if(!n){puts("sem config");return 1;}
 int xa[]={0x3098,3,0x3038}, pa[]={0x3057,16,0x3056,16,0x3038};
 void *c=eglCreateContext(d,cfg,0,xa), *s=eglCreatePbufferSurface(d,cfg,pa);
 if(!c||!eglMakeCurrent(d,s,s,c)){printf("contexto falhou 0x%x\n",eglGetError());return 1;}
 printf("GPU: %s\nGL: %s\n",glGetString(0x1F01),glGetString(0x1F02));
 step="AHardwareBuffer_allocate";
 F(nw,int,AHardwareBuffer_allocate,const Desc*,void**) F(nw,int,AHardwareBuffer_lock,void*,uint64_t,int,const void*,void**)
 F(nw,int,AHardwareBuffer_unlock,void*,int*)
 Desc ds={64,64,1,1,0x3|0x100|0x200|0x800,0,0,0}; void *ahb=0;
 int r=AHardwareBuffer_allocate(&ds,&ahb); printf("buffer: %d\n",r); if(r) return 1;
 step="EGLImage";
 void *(*getcb)(void*)=eglGetProcAddress("eglGetNativeClientBufferANDROID");
 void *(*mkimg)(void*,void*,unsigned,void*,const int*)=eglGetProcAddress("eglCreateImageKHR");
 void (*imgtex)(unsigned,void*)=eglGetProcAddress("glEGLImageTargetTexture2DOES");
 if(!getcb||!mkimg||!imgtex){puts("sem extensoes");return 1;}
 void *img=mkimg(d,0,0x3140,getcb(ahb),0); if(!img){printf("imagem falhou 0x%x\n",eglGetError());return 1;}
 unsigned t,fb; glGenTextures(1,&t); glBindTexture(0x0DE1,t); imgtex(0x0DE1,img);
 glGenFramebuffers(1,&fb); glBindFramebuffer(0x8D40,fb); glFramebufferTexture2D(0x8D40,0x8CE0,0x0DE1,t,0);
 printf("fbo: 0x%x\n",glCheckFramebufferStatus(0x8D40));
 step="desenho"; glClearColor(1,0,0,1); glClear(0x4000); glFinish();
 step="leitura"; unsigned char *p=0; r=AHardwareBuffer_lock(ahb,0x3,-1,0,(void**)&p);
 if(r||!p){printf("lock falhou %d\n",r);return 1;}
 printf("pixel: %d %d %d %d\n%s\n",p[0],p[1],p[2],p[3],(p[0]==255&&!p[1])?"GPU OK":"GPU FALHOU");
 AHardwareBuffer_unlock(ahb,0); return 0;
}
