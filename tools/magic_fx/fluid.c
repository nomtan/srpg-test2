// 3D gas solver and renderer behind the staff spells' flipbooks (bake.py builds and runs it).
//   gcc -O3 -march=native -ffast-math -fopenmp fluid.c -o fluid -lm
//   fluid <blast|flame|puff> <grid> <cell px> <out.raw>
// Writes 64 frames of cell x cell x 4 floats: light reaching the smoke, heat seen through it, soft light, opacity.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static int N; static long S;
#define AT(x,y,z) ((long)(x)+(long)N*((y)+(long)N*(z)))
typedef float *F;
static F grid(void){return calloc(S,sizeof(float));}
static inline float clampf(float a,float l,float h){return a<l?l:a>h?h:a;}
static inline float sample(F f,float x,float y,float z){
	x=clampf(x,0,N-1.001f);y=clampf(y,0,N-1.001f);z=clampf(z,0,N-1.001f);
	int i=x,j=y,k=z;float a=x-i,b=y-j,c=z-k;long p=AT(i,j,k),n=N,m=(long)N*N;
	float u=(f[p]*(1-a)+f[p+1]*a)*(1-b)+(f[p+n]*(1-a)+f[p+n+1]*a)*b;
	float v=(f[p+m]*(1-a)+f[p+m+1]*a)*(1-b)+(f[p+m+n]*(1-a)+f[p+m+n+1]*a)*b;
	return u*(1-c)+v*c;
}
static float h3(int x,int y,int z){unsigned n=x*374761393u+y*668265263u+z*2147483647u*3u;n=(n^(n>>13))*1274126177u;return ((n^(n>>16))&0xffffff)/16777215.f;}
static float vn(float x,float y,float z){
	int i=floorf(x),j=floorf(y),k=floorf(z);float a=x-i,b=y-j,c=z-k;a=a*a*(3-2*a);b=b*b*(3-2*b);c=c*c*(3-2*c);
	#define L(p,q,t) ((p)+((q)-(p))*(t))
	return L(L(L(h3(i,j,k),h3(i+1,j,k),a),L(h3(i,j+1,k),h3(i+1,j+1,k),a),b),L(L(h3(i,j,k+1),h3(i+1,j,k+1),a),L(h3(i,j+1,k+1),h3(i+1,j+1,k+1),a),b),c);
}
static float fbm(float x,float y,float z){float s=0,a=.5;for(int o=0;o<5;o++){s+=a*vn(x,y,z);a*=.5;x=x*2.03f+17;y=y*2.03f+5;z=z*2.03f+31;}return s;}
static F U,V,W,P,D,T,G1,G2,G3,DV;
// Semi-Lagrangian there and back again: keeps the curls a single step would blur away.
static void advect(F *f,float dt){
	F src=*f,a=G1,out=G2;
	#pragma omp parallel for
	for(int k=0;k<N;k++)for(int j=0;j<N;j++)for(int i=0;i<N;i++){long p=AT(i,j,k);a[p]=sample(src,i-dt*U[p],j-dt*V[p],k-dt*W[p]);}
	#pragma omp parallel for
	for(int k=0;k<N;k++)for(int j=0;j<N;j++)for(int i=0;i<N;i++){
		long p=AT(i,j,k);float b=sample(a,i+dt*U[p],j+dt*V[p],k+dt*W[p]);float r=a[p]+.5f*(src[p]-b);
		float x=clampf(i-dt*U[p],0,N-1.001f),y=clampf(j-dt*V[p],0,N-1.001f),z=clampf(k-dt*W[p],0,N-1.001f);
		long q=AT((int)x,(int)y,(int)z);float lo=1e9,hi=-1e9;
		for(int c=0;c<8;c++){float s=src[q+(c&1)+((c>>1)&1)*(long)N+((c>>2)&1)*(long)N*N];if(s<lo)lo=s;if(s>hi)hi=s;}
		out[p]=clampf(r,lo,hi);
	}
	G2=src;*f=out;
}
static void advect_velocity(float dt){
	static F a=0,b=0;if(!a){a=grid();b=grid();}
	F u=U,v=V;advect(&U,dt);F nu=U;U=u;memcpy(a,nu,S*4);G2=nu;
	advect(&V,dt);F nv=V;V=v;memcpy(b,nv,S*4);G2=nv;
	advect(&W,dt);memcpy(U,a,S*4);memcpy(V,b,S*4);
}
static void confine(float eps){
	F w=G3;static F cx=0,cy,cz;if(!cx){cx=grid();cy=grid();cz=grid();}
	long n=N,m=(long)N*N;
	#pragma omp parallel for
	for(int k=1;k<N-1;k++)for(int j=1;j<N-1;j++)for(int i=1;i<N-1;i++){long p=AT(i,j,k);
		cx[p]=.5f*(W[p+n]-W[p-n]-V[p+m]+V[p-m]);cy[p]=.5f*(U[p+m]-U[p-m]-W[p+1]+W[p-1]);cz[p]=.5f*(V[p+1]-V[p-1]-U[p+n]+U[p-n]);
		w[p]=sqrtf(cx[p]*cx[p]+cy[p]*cy[p]+cz[p]*cz[p]);}
	#pragma omp parallel for
	for(int k=2;k<N-2;k++)for(int j=2;j<N-2;j++)for(int i=2;i<N-2;i++){long p=AT(i,j,k);
		float x=w[p+1]-w[p-1],y=w[p+n]-w[p-n],z=w[p+m]-w[p-m],l=1.f/(sqrtf(x*x+y*y+z*z)+1e-5f);x*=l;y*=l;z*=l;
		U[p]+=eps*(y*cz[p]-z*cy[p]);V[p]+=eps*(z*cx[p]-x*cz[p]);W[p]+=eps*(x*cy[p]-y*cx[p]);}
}
static void project(int floor_on,int iterations){
	long n=N,m=(long)N*N;
	if(floor_on)
		#pragma omp parallel for
		for(int k=0;k<N;k++)for(int j=0;j<3;j++)for(int i=0;i<N;i++){long p=AT(i,j,k);if(V[p]<0)V[p]=0;}
	F div=G3;
	#pragma omp parallel for
	for(int k=1;k<N-1;k++)for(int j=1;j<N-1;j++)for(int i=1;i<N-1;i++){long p=AT(i,j,k);div[p]=.5f*(U[p+1]-U[p-1]+V[p+n]-V[p-n]+W[p+m]-W[p-m])-DV[p];}
	for(int it=0;it<iterations;it++)for(int c=0;c<2;c++){
		#pragma omp parallel for
		for(int k=1;k<N-1;k++)for(int j=1;j<N-1;j++)for(int i=1+((j+k+c)&1);i<N-1;i+=2){long p=AT(i,j,k);
			float below=(floor_on&&j==1)?P[p]:P[p-n];
			P[p]+=1.72f*((P[p-1]+P[p+1]+below+P[p+n]+P[p-m]+P[p+m]-div[p])/6.f-P[p]);}
	}
	#pragma omp parallel for
	for(int k=1;k<N-1;k++)for(int j=1;j<N-1;j++)for(int i=1;i<N-1;i++){long p=AT(i,j,k);
		U[p]-=.5f*(P[p+1]-P[p-1]);V[p]-=.5f*(P[p+n]-P[p-n]);W[p]-=.5f*(P[p+m]-P[p-m]);}
}
static void render(float *out,int px,float thick,float heat_thick){
	static F lit=0,amb=0;if(!lit){lit=grid();amb=grid();}
	float ext=thick*2.f/N;
	// Light from the upper left in front, swept down through the volume; the soft one from straight above.
	#pragma omp parallel for collapse(2)
	for(int x0=0;x0<N;x0++)for(int z0=0;z0<N;z0++){float s=0;for(int j=N-1;j>=0;j--){long p=AT(x0,j,z0);s+=D[p]*ext;amb[p]=expf(-.45f*s);}}
	for(int j=N-1;j>=0;j--){
		#pragma omp parallel for
		for(int k=0;k<N;k++)for(int i=0;i<N;i++){long p=AT(i,j,k);
			float above=j<N-1?sample(lit,i-.6f,j+1,k-.55f):0;if(i<1||k<1)above=0;lit[p]=above+D[p]*ext*1.3f;}
	}
	#pragma omp parallel for collapse(2)
	for(int v=0;v<px;v++)for(int u=0;u<px;u++){
		float x=(u+.5f)/px*(N-1),y=(1-(v+.5f)/px)*(N-1),t=1,l=0,h=0,a=0;
		for(int k=0;k<N&&t>.004f;k++){
			float d=sample(D,x,y,k),q=sample(T,x,y,k);if(d<1e-4f&&q<1e-3f)continue;
			float s=1-expf(-d*ext);float shade=expf(-sample(lit,x,y,k));
			l+=t*s*shade;a+=t*s*sample(amb,x,y,k);h+=t*q*q*heat_thick*2.f/N;t*=1-s;}
		// Nothing may touch the cell's edge: neighbours would bleed in.
		float e=fminf(fminf(u+.5f,px-u-.5f),fminf(v+.5f,px-v-.5f))/px;float w=clampf(e/.07f,0,1);w=w*w*(3-2*w);
		float o=1-t;float *c=out+4*((long)v*px+u);c[0]=o>1e-4f?l/o:0;c[1]=h*w;c[2]=o>1e-4f?a/o:0;c[3]=o*w;
	}
}
int main(int argc,char**argv){
	char *kind=argv[1];N=atoi(argv[2]);int px=atoi(argv[3]);S=(long)N*N*N;
	U=grid();V=grid();W=grid();P=grid();D=grid();T=grid();G1=grid();G2=grid();G3=grid();DV=grid();
	FILE*f=fopen(argv[4],"wb");float *img=malloc(sizeof(float)*4*px*px);
	int blast=!strcmp(kind,"blast"),flame=!strcmp(kind,"flame");
	float unit=N/128.f;int frames=flame?84:64,warm=flame?70:0,sub=2;
	if(!flame)
		#pragma omp parallel for
		for(int k=0;k<N;k++)for(int j=0;j<N;j++)for(int i=0;i<N;i++){
			float x=2.f*i/N-1,y=2.f*j/N-1,z=2.f*k/N-1;if(blast)y+=.36f;else y+=.12f;long p=AT(i,j,k);
			float r=sqrtf(x*x+y*y+z*z),n=fbm(x*5+9,y*5+3,z*5+7),n2=fbm(x*11+2,y*11+8,z*11+4);
			float R=blast?.21f:.34f;float e=r/R+(n-.5f)*(blast?1.5f:1.7f)+(n2-.5f)*.7f;float m=clampf((1.05f-e)*4,0,1);
			D[p]=m*(blast?1.0f:.8f);T[p]=blast?m:0;
			float out=blast?2.6f:.75f;out*=unit*m*(.35f+1.3f*n2);
			U[p]=x/(r+.02f)*out;V[p]=(y/(r+.02f)+(blast?.25f:.05f))*out;W[p]=z/(r+.02f)*out;}
	for(int fr=0;fr<warm+frames;fr++){
		if(fr>=warm){render(img,px,blast?24:flame?5:13,blast?15:flame?10:0);fwrite(img,4,4L*px*px,f);}
		for(int s=0;s<sub;s++){
			float time=fr+(float)s/sub;
			#pragma omp parallel for
			for(int k=0;k<N;k++)for(int j=0;j<N;j++)for(int i=0;i<N;i++){long p=AT(i,j,k);
				float x=2.f*i/N-1,y=2.f*j/N-1,z=2.f*k/N-1;DV[p]=0;
				if(flame){
					float r=sqrtf(x*x+z*z),yy=(y+.80f-.10f*(1-r/.3f))/.09f;
					if(r<.42f&&fabsf(yy)<1.4f){float n=fbm(x*5+3,time*.11f,z*5+time*.03f);float m=clampf((1-r/.36f)*2.2f+(n-.5f)*3.4f,0,1)*clampf(1.4f-fabsf(yy),0,1);
						if(T[p]<m)T[p]=m;D[p]=fmaxf(D[p],m*.5f);DV[p]=.03f*m;U[p]+=(fbm(x*4,time*.13f,z*4+9)-.47f)*.5f*unit*m;}
					V[p]+=T[p]*.20f*unit;T[p]*=.976f;T[p]=fmaxf(0,T[p]-.0085f);D[p]*=.955f;
				}else if(blast){
					float ex=expf(-time*.30f);DV[p]=T[p]*.62f*ex;V[p]+=(T[p]*.052f+D[p]*.0015f)*unit;
					T[p]*=.990f;T[p]=fmaxf(0,T[p]-.0042f);if(time<12)D[p]=fmaxf(D[p],T[p]*.8f);D[p]*=time<26?.998f:.962f;
				}else{V[p]+=D[p]*.006f*unit;D[p]*=time<8?1:.984f;DV[p]=D[p]*.16f*expf(-time*.16f);D[p]*=time<20?1:.985f;}
				U[p]*=.992f;V[p]*=.992f;W[p]*=.992f;}
			confine(blast?.32f*unit:flame?.26f*unit:.2f*unit);
			project(flame?0:0,26);
			advect(&D,1);advect(&T,1);advect_velocity(1);
		}
	}
	fclose(f);return 0;
}
