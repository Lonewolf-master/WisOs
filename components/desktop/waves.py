#!/usr/bin/env python3
# Glass waves drawn from formulas: no photo and no model, so no rights to buy.
import sys, numpy as np
from PIL import Image
W,H=2560,1440
SETS={
 "dawn":dict(sky=((236,244,238),(190,220,214)),seed=4,cols=[(255,214,150),(120,205,190),(90,170,190),(255,236,200),(60,150,150)],mode="light"),
 "dusk":dict(sky=((10,14,34),(38,20,52)),seed=11,cols=[(255,140,90),(210,80,140),(110,80,220),(255,190,120),(60,120,220)],mode="dark"),
}
def draw(key):
    s=SETS[key]; r=np.random.default_rng(s["seed"])
    x=np.linspace(0,1,W)[None,:]; y=np.linspace(0,1,H)[:,None]
    a,b=[np.array(c,float)/255 for c in s["sky"]]
    t=np.clip(y*.8+x*.3,0,1)[...,None]; img=a*(1-t)+b*t
    for i in range(9):
        c=np.array(s["cols"][i%5],float)/255
        base=.25+.075*i+r.uniform(-.04,.04)
        def curve(k): return base+k+sum(r0*np.sin(2*np.pi*(f*x+p)) for r0,f,p in par)
        par=[(r.uniform(.07,.16),r.uniform(.5,.95),r.uniform(0,1)),(r.uniform(.015,.05),r.uniform(1.1,1.9),r.uniform(0,1))]
        up=curve(0)
        par2=[(par[0][0]*r.uniform(.5,1.2),par[0][1]*r.uniform(.85,1.15),par[0][2]+r.uniform(-.08,.08)),par[1]]; par=par2
        low=curve(r.uniform(.1,.2))
        hi,lo=np.minimum(up,low),np.maximum(up,low)
        th=lo-hi+1e-4; u=(y-hi)/th
        edge=1.2/H
        inside=np.clip((y-hi)/edge,0,1)*np.clip((lo-y)/edge,0,1)
        glow=.5+.5*np.sin(2*np.pi*(x*r.uniform(.6,1.2)+r.uniform(0,1)))
        body=(.16+.6*np.exp(-u*3.2)*glow+.28*np.exp(-(1-u)*6)*(1-glow))*inside
        rim=np.exp(-((y-up)*H/1.5)**2)*(.35+.65*glow)
        halo=np.exp(-np.abs(y-up)*H/60)*.10*glow
        if s["mode"]=="light":
            k=(body*.62)[...,None]; img=img*(1-k)+c*k
            img=img+(rim*.75)[...,None]*(1-img)
        else:
            k=(body*.9+halo)[...,None]; img=img*(1-k*.35)+c*k*.85
            img=img+(rim*.8)[...,None]*(np.array([1,.95,.9])*.5+c*.5)
    img+=r.normal(0,.004,(H,W,1))
    Image.fromarray((np.clip(img,0,1)**.95*255).astype("uint8")).save(f"wave-{key}.png")
for k in sys.argv[1:] or SETS: draw(k)
