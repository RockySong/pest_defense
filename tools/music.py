"""Offline original SWARMFALL score. Python 3, numpy, scipy and ffmpeg.
Run python tools/music.py [track ...] to render the selected Ogg files.
All instruments, including percussion and room responses, are synthesized here.
"""
from functools import lru_cache
from pathlib import Path
import sys
import numpy as np
import subprocess
from scipy.signal import butter, sosfilt, oaconvolve, lfilter

OUT = Path(__file__).resolve().parents[1] / "sound"
SR = 44100
PI = np.pi
sin = np.sin
tau = 2 * PI
FG_BODY_GAIN = 10**(3/20)
FG_SKIN = 1.15
FG_STICK = .35
FG_RIM = .116


def seconds(n):
    return np.arange(round(n*SR)) / SR


def filt(x, hz, mode="low", order=2):
    return sosfilt(butter(order, hz, btype=mode, fs=SR, output="sos"), x, axis=0)


def noise(t, low, high, seed):
    x = np.random.default_rng(seed).normal(size=len(t))
    x = filt(x, [low, high], "band", 3)
    return x / (np.std(x) + 1e-8)


def contour(t, attack, length, release):
    return np.minimum(t / attack, 1.) * np.exp(-np.maximum(0., t-length) * 6. / release)


def saw(p):
    return 2 * (p - np.floor(p + .5))


def hz(note):
    return 440 * 2**((note-69)/12)


@lru_cache(maxsize=512)
def voice(name, note, ms, side):
    length = ms * .001
    release = {"air": .88, "horn": .36, "strings": .55, "keys": 1.4, "bell": 1.35,
               "pluck": .28, "lead": .22, "reed": .25, "bow": .11,
               "axe": .16, "choir": .68, "roar": .48, "solo": .24,
               "glass": .62, "pulse": .105}.get(name, .055)
    t = seconds(length + release)
    f = hz(note)
    p = t*f
    u = min(1., length/.44)
    vel = np.minimum(1., t/.14)
    vibrato = vel * sin(tau*5.45*t) * f * .00014
    if name == "sub":
        y = sin(tau*p) + .25*sin(2*tau*p) + .11*sin(3*tau*p)
        y *= 1 - .23*t.clip(0, 1)
    elif name == "motor":
        x = saw(p)+.61*saw(p*2.006)+.5*saw(p*1.498)
        y = .6*sin(tau*p)+.51*np.tanh(2*filt(x, 820))+.2*x*np.exp(-18*t)
    elif name == "reese":
        wob = .5+.5*sin(tau*t*2.91+.22)
        x = saw(p*.984)+saw(p*1.015)+.5*saw(p*2.006)+.45*saw(p*3.004)
        y = .57*sin(tau*p)+.55*np.tanh(1.9*(filt(x,310)+wob*filt(x,[320,1850],"band")))
    elif name == "chug":
        # Separate pick attack and cabinet for each side of the rhythm guitar.
        p = f*(t*(1+.0027*side)+.00053*(1-np.exp(-38*t)))
        string = sin(tau*p)+.38*sin(tau*2*p)+.18*sin(tau*3.01*p)
        q = p*1.4983
        pick = noise(t,1200,6400,note+side)*np.exp(-128*t)
        string += .81*sin(tau*q)+.31*sin(tau*2*q)+.13*sin(tau*4*q)+.27*pick
        drive = np.tanh(4.9*string*np.exp(-t*(3.5 if length<.19 else .78)))
        y = filt(drive,[98,3650],"band",3)
        y += .35*filt(y,[720,1640],"band")
        y *= .45+.4*np.exp(-14*t)
    elif name=="axe":
        # Bent pick attack and sustained upper harmonics through a stereo cabinet.
        p += f*.0011*np.exp(-42*t) + 1.4*vibrato
        x = sin(tau*p)+.31*sin(2*tau*p)+.16*saw(3*p)
        x += .21*noise(t,900,5800,note+side)*np.exp(-95*t)
        x = np.tanh(3.6*x+.44*sin(tau*1.996*p))
        y = (.79*filt(x,[180,3700],"band",3)+.19*sin(tau*2*p))*(.72+.31*np.exp(-17*t))
    elif name=="solo":
        # A singing string lead. Let the bow settle before vibrato enters.
        phase = p+f*.00073*np.exp(-32*t)+1.32*vibrato+.013*sin(18*t)
        x = .61*sin(tau*phase)+.32*sin(2*tau*phase)+.17*sin(3*tau*phase)
        x += .43*saw(phase+.23)+.28*saw(phase*1.003+.24)
        x += .044*noise(t,2000,6400,note+12)*np.exp(-17*t)
        y = filt(x,4400)+.35*filt(x,[1650,3150],"band")
        y *= np.minimum(1.,t/.039)*(.86+.105*sin(6*t))
    elif name=="glass":
        # Tuned mallet with a transient FM attack and a slower, pure tail.
        mod = (2.8*np.exp(-29*t)+.19)*sin(tau*p*3.016)
        y = sin(tau*p+mod)+.31*sin(tau*2.001*p)*np.exp(-6*t)
        y = filt(y,5100)*np.exp(-4.5*t)
    elif name=="pulse":
        width = .36+.11*sin(7*t+side)
        x = saw(p)-saw(p+width)+.54*(saw(p*1.004)-saw(p*1.004+.37))
        y = .58*filt(x,3200)+.31*sin(tau*p)
        y *= .78+.22*np.exp(-23*t)
    elif name=="choir":
        # Synthetic open vowels, with a separate drifting ensemble on each side.
        x = np.zeros_like(t)
        for k in range(7):
            phase=p*(1+.0028*(k-3)+.0017*side)+.098*k+.052*sin((25+k)*t+k)
            x += .19*(saw(phase)+.45*sin(tau*phase))
        y = filt(x,480)*.48+filt(x,[550,830],"band")*.94
        y += .72*filt(x,[940,1240],"band")+.27*filt(x,[2470,2890],"band")
        y *= np.minimum(t/.105,1.)*(.87+.13*sin(3*t+side))
    elif name=="roar":
        # Low, detuned brass with a downward pitch scoop and a closing mute.
        phase = p+f*.013*(1-np.exp(-22*t))
        x = saw(phase)+saw(phase*.984)+saw(phase*1.012)+.37*saw(phase*2.006)
        x = np.tanh(x*1.37+sin(tau*phase)*.62)
        y = .7*filt(x,450)+filt(x,[440,2100],"band")*(.31+.86*np.exp(-2.9*t))
        y *= np.minimum(t/.032,1.)
    elif name in ("lead","reed"):
        p += vibrato+.0005*f*(1-np.exp(-30*t))
        x = (saw(p*.997)+saw(p*1.003)+saw(p*.990+side*.026)+saw(p*1.01-side*.038))*.36
        x += .47*sin(tau*p)+.2*sin(tau*2*p)
        if name=="reed":
            x = .45*x+.63*np.tanh(2*sin(tau*p)+.74*sin(tau*p*3.005))+.22*saw(.5*p)
        y = filt(x, min(5700,1500+4*f))*(.65+.29*np.exp(-8*t))
    elif name in ("horn","strings","bow","air"):
        # Multiple players with small independent pitch drift and delayed attacks.
        brass = name=="horn"
        attack = {"strings":.14,"air":.22,"bow":.017,"horn":.063}[name]*max(.4,u)
        x = np.zeros_like(t)
        for i in range(6):
            v = (i-2.5)*.0023 + side*.0016
            phase = p*(1+v)+.17*i+.042*sin(tau*(3.4+.41*i)*t+i*side)
            x += (saw(phase)+.48*sin(tau*phase))*np.minimum(t/(attack*(.6+i*.12)),1)
        x = x*.25
        if brass:
            x += .46*sin(tau*(p+vibrato))+.22*saw(2*p+.001*side)
            x = np.tanh(x*1.35)+.26*x
        y = filt(x, {"air":900,"strings":3500,"horn":2150,"bow":3000}[name])
        y += noise(t,1200,4500,note+side)*.026*np.exp(-20*t)
        if name=="bow":
            y *= np.exp(-t*6.7)
        else:
            y *= .8+.14*sin(4.6*t)
    elif name=="pluck":
        mod = 2.15*np.exp(-13*t)*sin(tau*2.003*p)
        y = sin(tau*p+mod)+.37*saw(2*p)+.23*sin(tau*3*p)
        y = filt(y,4400)*np.exp(-t*7.8)
    elif name in ("keys","bell"):
        y = np.zeros_like(t)
        for i,(partial,gain) in enumerate([(1,1),(2,.55),(3,.31),(4,.13),(5,.11),(6,.06),(8,.06)]):
            h = partial*(1+.00026*i*i) if name=="keys" else [1,2.01,2.752,4.04,5.416,6.81,8.2][i]
            y += gain*np.exp(-t*(1.38+.71*i))*sin(tau*p*h*(1+side*.00092))
        y += noise(t,440,2600,note)*.085*np.exp(-t*66)
        y = filt(y,5000)
    else:
        raise ValueError(name)
    return (y*contour(t,.004,length,release)).astype("float32")


@lru_cache(None)
def percussion(name):
    if name in ("kick","stomp","tom","floor"):
        f,decay = {"kick":(49,9.8),"stomp":(57,5.1),"tom":(138,8),"floor":(84,6.2)}[name]
        t=seconds(1.4)
        phase=f*t+2.65*(1-np.exp(-43*t))+1.55*(1-np.exp(-12*t))
        x=sin(tau*phase)+.32*sin(2*tau*phase)
        if name!="kick":
            x+=.28*sin(1.518*tau*phase)+.31*noise(t,120,640,1)*np.exp(-4*t)
        x+=.24*noise(t,1100,8200,2)*np.exp(-130*t)
        y=np.tanh(1.65*x)*np.exp(-decay*t)
    elif name in ("snare","rim","march"):
        t=seconds(.68)
        f={"snare":176,"rim":227,"march":156}[name]
        x=sin(tau*(f*t+.69*(1-np.exp(-64*t))))+.34*sin(tau*f*1.62*t)
        fizz=noise(t,940,11000,f)
        tail=noise(t,380,4500,4)
        y=.78*x*np.exp(-23*t)+.48*fizz*np.exp(-19*t)+.25*tail*np.exp(-10*t)
        if name=="snare":
            y+=.24*np.roll(fizz,720)*np.exp(-14*t)
        y=np.tanh(1.55*y)
    elif name in ("hat","open","crash","ride"):
        decay={"hat":49,"open":12,"crash":2.9,"ride":5.5}[name]
        t=seconds(7/decay)
        x=noise(t,5200,15700,round(decay))+.23*noise(t,2300,8500,5)
        for k in [1,1.31,1.61,2.43,3.26]:
            x+=.125*sin(tau*2112*k*t+.6*sin(527*t))
        y=x*np.exp(-decay*t)
    elif name=="anvil":
        t=seconds(.91)
        y=.35*noise(t,1100,9500,70)*np.exp(-54*t)
        for j,ratio in enumerate([1.,1.419,2.698,3.123,4.833,6.262]):
            y+=.19*sin(tau*587*ratio*t)*np.exp(-(6.+j)*t)
    elif name=="lift":
        t=seconds(1.55)
        x=noise(t,1600,10000,47)
        y=(x*.63+.25*sin(tau*(170*t+95*t**3)))*np.minimum(1.,t/1.49)**3*np.minimum(1.,(1.55-t)*17)
    else:
        raise ValueError(name)
    y*=np.minimum(t*1400,1)
    return y.astype("float32")


@lru_cache(None)
def fg_skin():
    """Return the auditioned FG skin and its isolated 164 Hz body."""
    t=seconds(.95)
    env=(1-np.exp(-t/.0034))**1.35*np.exp(-7.95*t)
    phase=tau*164.41*t-.09
    body=sin(phase+.065*np.exp(-154*t)*sin(2*phase))*env
    hiss=noise(t,440,14400,528)
    hiss=.55*hiss+.45*filt(hiss,8200)
    hiss*=(.091*np.exp(-20*t)+.034*np.exp(-3.9*t))*(1-np.exp(-t/.00073))
    skin=body+hiss
    for x in (body,skin):
        x[-2700:]*=np.linspace(1,0,2700)
    return skin.astype("float32"),body.astype("float32")


@lru_cache(None)
def fg_snap(name):
    # Notch the wire noise without dulling the stick attack.
    x=percussion(name)
    for center,q,db in [(3420,1.18,-4.6),(6750,1.28,-3.1),(10400,1.,-1.9)]:
        w=tau*center/SR
        a=10**(db/40)
        alpha=sin(w)/(2*q)
        b=-2*np.cos(w)
        x=lfilter([1+alpha*a,b,1-alpha*a],[1+alpha/a,b,1-alpha/a],x)
    x=(x*(.91 if name=="rim" else 1.04)).astype("float32")
    t=np.arange(len(x))/SR
    return filt(x,370,"high")*(.29+.71*np.exp(-29*t))


class Track:
    def __init__(self, bpm, bars, ending=False):
        self.beat=60/bpm
        self.loop=not ending
        self.n=round(self.beat*4*bars*SR)
        self.dry=np.zeros((self.n,2),np.float32)
        self.wet=np.zeros_like(self.dry)
        self.body=np.zeros_like(self.dry)
        self.echo=np.zeros_like(self.dry)
        self.duck=np.ones(self.n,np.float32)

    def mix(self, buf, start, x, pan, level):
        j=round(start*self.beat*SR)
        if self.loop:
            j%=self.n
        elif j>=self.n or j<0:
            return
        n=min(len(x),self.n-j)
        for side in [0,1]:
            gain=level*np.sqrt(.5+(side-.5)*pan)
            buf[j:j+n,side]+=x[:n]*gain
            if n<len(x) and self.loop:
                buf[:len(x)-n,side]+=x[n:]*gain

    def play(self, instrument, start, note, beats, level, pan=0, delay=0):
        x=voice(instrument,note,round(beats*self.beat*1000),int(np.sign(pan)))
        buf=self.echo if delay else self.wet
        self.mix(buf,start,x,pan,level)

    def stick(self, name, start, level, pan=0):
        # Secondary hits in a flam use only the stick, avoiding two almost
        # simultaneous copies of the same resonant tone.
        rim=name=="rim"
        self.mix(self.dry if rim else self.wet,start,fg_snap(name),pan,
                 level*(FG_RIM if rim else FG_STICK))

    def hit(self, name, start, level, pan=0):
        if name in ("snare","march","rim"):
            if name!="rim":
                skin,body=fg_skin()
                self.mix(self.wet,start,skin,pan,level*FG_SKIN)
                self.mix(self.body,start,body,pan,level*FG_SKIN)
            self.stick(name,start,level,pan)
            return
        x=percussion(name)
        dry=name in ("kick","hat","open","ride")
        self.mix(self.dry if dry else self.wet,start,x,pan,level)
        if name=="kick":
            # Leave transient space for the low drum without ducking the hats.
            j=round(self.beat*start*SR)
            t=seconds(.27)
            end=min(self.n,j+len(t))
            if j<end:self.duck[j:end]*=1-.41*np.exp(-14*t[:end-j])

    def wash(self, at, chord, duration, level, voice_name="strings"):
        for i,n in enumerate(chord):
            pan=[-.53,.36,-.22,.62][i%4]
            self.play(voice_name,at,n,duration,level,pan)
            self.play(voice_name,at,n,duration,level*.65,-pan)

    def tune(self, at, phrase, level, synth="lead", shift=0):
        for offset,note,duration in phrase:
            self.play(synth,at+offset,note+shift,duration,level,0,1)

    def lift(self, at):
        self.hit("lift",at-1.49/self.beat,.172,-.2)

    def pre_master(self, dry, wet):
        # Decorrelated room with early reflections. Wrap all tails into beat one.
        t=seconds(1.61)
        for side in (0,1):
            ir=noise(t,240,6500,37+side)*np.exp(-4.6*t)
            ir[t<.026]=0
            ir*=.29/np.linalg.norm(ir)
            for ms,vol in [(17,.128),(43,.082),(78,.06)]:
                ir[round((ms+side*9)*.001*SR)]+=vol
            src=wet[:,side]*.71+wet[:,1-side]*.29
            room=oaconvolve(src,ir.astype("float32"))
            if self.loop:room[:len(ir)-1]+=room[self.n:]
            dry[:,side]+=(wet[:,side]+room[:self.n])*self.duck
        mix=filt(dry,32,"high")
        if self.loop:
            # Cross the file boundary without resetting the high-pass response.
            mixed=filt(np.vstack((dry[-SR:],dry[:SR])),32,"high")
            mix[:SR]=mixed[SR:]
        else:
            mix[-SR*2:]*=np.linspace(1,0,SR*2)[:,None]
        return mix

    def finish(self, name):
        for i,amp in enumerate([.23,.12,.064],1):
            tap=np.roll(self.echo[:,::-1] if i%2 else self.echo,round(i*.75*self.beat*SR),axis=0)
            if not self.loop:tap[:round(i*.75*self.beat*SR)]=0
            self.wet+=amp*tap
        self.wet+=self.echo
        mix=self.pre_master(self.dry,self.wet)
        # Lock the master gain to FG at 0 dB, just as in the listening test.
        # The extra 3 dB applies only to the body, including its room return.
        gain=.198/np.mean(mix**2)**.5
        body=self.pre_master(np.zeros_like(self.body),self.body)
        mix+=body*(FG_BODY_GAIN-1)
        mix=.86*np.tanh(gain*mix/.86)
        self.encode(name,mix)
        voice.cache_clear()

    def encode(self,name,mix):
        subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ar",str(SR),
                        "-ac","2","-i","pipe:0","-c:a","libvorbis","-q:a","5",
                        str(OUT/(name+".ogg"))],input=mix.astype("<f4").tobytes(),check=True)
        print(name,round(len(mix)/SR,2),"sec",round(10*np.log10((mix**2).mean()),2),"dB RMS",flush=True)

# D minor • 144 BPM. Gated guitar downstrokes, a wide synth refrain and a
# stripped bridge. The final A major resolves into D minor across the seam.
def ignition():
    s=Track(144,64)
    roots=[38,34,41,36,38,34,31,33]
    chords=[[57,62,65],[53,58,62],[57,60,65],[55,60,64],
            [53,57,62],[53,58,62],[55,58,62],[52,57,61]]
    hook=[
        [(0,69,.64),(.75,69,.2),(1,72,.4),(1.5,74,1.25),(3,72,.39),(3.5,69,.4)],
        [(0,70,1.28),(1.5,69,.39),(2,65,.68),(2.75,62,.4),(3.5,65,.38)],
        [(0,69,.7),(.75,72,.62),(1.5,77,.82),(2.5,76,.44),(3,72,.85)],
        [(0,67,.74),(.75,69,.43),(1.5,67,.4),(2,64,1.1),(3.5,67,.4)],
        [(0,69,.25),(.5,69,.25),(1,72,.4),(1.5,74,.89),(2.5,76,.43),(3,77,.86)],
        [(0,77,1.2),(1.5,76,.42),(2,74,.65),(2.75,72,.4),(3.5,70,.33)],
        [(0,70,.67),(.75,67,.37),(1.5,62,.39),(2,67,.73),(3,70,.87)],
        [(0,69,1.18),(1.5,73,.45),(2,76,.66),(2.75,73,.42),(3.5,69,.38)]]
    for bar in range(64):
        a=bar*4
        i=bar%8
        r=roots[i]
        chord=chords[i]
        chorus=16<=bar<32 or bar>=48
        bridge=32<=bar<40
        fill=i==7
        if i==0:
            s.hit("crash",a,.31,.35)
            s.hit("floor",a,.67,-.1)
        if bar in (7,15,31,39,47,63):s.lift(a+4)
        if not bridge or i>=4:
            kicks=[0,1,2,3] if chorus else [0,.75,1.5,2.5,2.75]
            if bar%4==3:kicks=[0,.5,1.5,2,2.75,3.5]
            for t in kicks:s.hit("kick",a+t,.99 if t%1==0 else .82)
            for t in [1,3]:
                s.hit("snare",a+t,.81)
                s.hit("rim",a+t+.025,.28,.25)
            for j in range(8):
                s.hit("open" if j%2 and chorus else "hat",a+j*.5,.16 if j%2 else .087,.42)
                if bar%2 and j>=5:s.hit("hat",a+j*.5+.25,.073,-.55)
        else:
            s.hit("stomp",a,.96)
            s.hit("snare",a+2,.55)
        if i in (3,7):
            for j in range(4 if fill else 2):
                s.hit("tom" if j<2 else "floor",a+3+.25*j,.46+j*.05,.5-j*.3)
        s.wash(a,chord,3.62,.124 if chorus else .084,"air" if bridge else "strings")
        for j in range(8):
            if bridge and i<4 and j%4:continue
            n=r+(12 if j in (3,7) else 0)
            s.play("motor",a+j*.5,n,.43,.52 if j%2 else .42)
        if not bridge:
            strums=[(0,1.35),(1.5,.78),(2.5,.38),(3,.87)] if chorus else [(0,.42),(.75,.22),(1,.21),(1.5,.4),(2.5,.42),(3.25,.21),(3.5,.27)]
            for t,d in strums:
                for side in [-1,1]:
                    s.play("chug",a+t+.015*(side+1),r+12,d,.285 if chorus else .33,side*.76)
        if bar<16 or bridge or bar>=40:
            for j in range(16):
                if j%4==0 and not bridge:continue
                n=chord[[0,1,2,1,0,2,1,2][j%8]]+(12 if j%8 in (3,6) else 0)
                s.play("pluck",a+.25*j,n,.18,.132 if not bridge else .205,.55*sin(j*.8))
        if chorus:
            s.tune(a,hook[i],.425)
            if bar%16>=8:
                # Diatonic harmony below the lead, with a raised seventh on the dominant.
                third={62:58,64:60,65:62,67:64,69:65,70:67,72:69,73:69,74:70,76:72,77:74}
                for t,n,d in hook[i]:
                    if d>.5:s.play("reed",a+t,third[n],d,.19,-.27)
        elif bar<8 or 40<=bar<48:
            s.tune(a,hook[i][:3],.31,"reed",-12)
            if i%2:s.tune(a,hook[i][3:],.25,"bell")
        elif bridge:
            s.tune(a,hook[i],.235,"keys")
        else:
            s.tune(a,[(.5,chord[1],.56),(1.5,chord[2],.4),(2.25,chord[0]+12,1.26)],.29,"horn")
    s.finish("ignition")

# F# minor • 175 BPM. Broken beats, a staggered bass answer, then a halftime
# breakdown. The second drop uses an alternate bass line and harmony.
def overrun():
    s=Track(175,64)
    roots=[42,38,33,40,42,38,35,37]
    chords=[[57,61,68],[54,57,64],[52,57,61],[56,59,64],
            [54,61,69],[54,62,69],[54,59,62],[53,56,61]]
    hook=[
        [(0,73,.37),(.5,76,.31),(.99,78,.85),(2.25,73,.35),(2.75,69,.4),(3.5,73,.4)],
        [(.25,74,.85),(1.5,73,.35),(2,69,.72),(3,66,.86)],
        [(0,64,.36),(.5,69,.36),(1,73,.39),(1.5,76,.68),(2.5,73,.26),(3,69,.75)],
        [(.25,71,.8),(1.5,68,.35),(2,71,.65),(2.75,76,.68)],
        [(0,78,.88),(1,76,.37),(1.5,73,.66),(2.5,69,.72),(3.5,68,.37)],
        [(0,69,1.4),(1.5,66,.44),(2,69,.7),(2.75,73,.4),(3.25,74,.55)],
        [(0,71,.8),(1,69,.3),(1.5,66,.88),(2.5,62,.39),(3,66,.77)],
        [(0,68,.86),(1,65,.42),(1.5,68,.35),(2.25,73,.59),(3.25,77,.65)]]
    for bar in range(64):
        i=bar%8
        a=4*bar
        r=roots[i]
        chord=chords[i]
        half=32<=bar<40
        peak=8<=bar<24 or 48<=bar<64
        if i==0:s.hit("crash",a,.29,-.57)
        if bar in (7,23,31,39,47,63):s.lift(a+4)
        if not half:
            kicks=[[0,2.5],[0,1.75,2.5],[0,.75,2.5],[0,1.5,2.25,3.5]][bar%4]
            for t in kicks:s.hit("kick",a+t,1. if t==0 else .87)
            for t in [1,3]:
                s.hit("snare",a+t,.8)
                s.hit("rim",a+t+.016,.44,-.25)
            for t in ([1.73,2.02,3.77] if bar%2==0 else [.76,2.23,3.48]):
                s.hit("rim",a+t,.182,.46)
            for j in range(16):
                if j%4==0 and i!=7:continue
                s.hit("hat",a+j*.25+.034*(j%2),[.1,.061,.17,.082][j%4],.45 if j%2 else -.31)
            for t in [.5,2.5]:s.hit("ride" if peak else "open",a+t,.093,.52)
            if i==7:
                for j in range(6):s.hit("snare",a+3+j/6,.16+j*.08,.26-.095*j)
        else:
            s.hit("stomp",a,1.03)
            s.hit("snare",a+2,.74)
            for j in range(4):s.hit("hat",a+j+.5,.081,.42)
        if half:
            s.play("sub",a,r,3.82,.58)
        else:
            riff=[(0,1.37,0),(1.5,.29,12),(2.25,.63,0),(3.25,.34,7),(3.75,.23,12)]
            if i%2:riff=[(0,.65,0),(.75,.59,0),(1.75,.6,7),(2.5,1.12,0)]
            if bar>=48 and i%2==0:riff=[(0,.7,0),(.75,.43,12),(1.5,.39,0),(2,1.3,0),(3.5,.42,7)]
            for t,d,shift in riff:
                s.play("reese",a+t,r+shift,d,.56 if shift==0 else .33)
                if shift==0:s.play("sub",a+t,r,d,.21)
        s.wash(a,chord,3.48,.117 if peak or half else .08,"air")
        for j in range(8):
            n=chord[[1,0,2,1,2,1,0,1][j]]
            if not peak or j%2:
                s.play("pluck",a+j*.5+.25,n+12,.31,.135 if peak else .182,.56*sin(j*2.5))
        if peak:
            s.tune(a,hook[i],.37,"reed")
            for t,n,d in hook[i]:
                if d>=.65:s.play("lead",a+t,n-12,d,.24,.36)
            for j in [0,1.5,2.75]:
                for n in chord:s.play("bow",a+j,n,.29,.176,-.32)
        elif half or bar<8:
            s.tune(a,hook[i],.27,"bell",-12 if half else 0)
        else:
            s.tune(a,hook[i][::2],.28,"lead",-12)
            if i>=4:
                for j in range(8):s.hit("march",a+j*.5,.09+.029*j,.34)
        if bar in (7,47):
            for j in range(8):s.hit("rim",a+3+j/8,.12+.068*j,-.23)
    s.finish("overrun")


# E minor • 150 BPM, triplet pulse. A six-note brass call is answered by
# upper strings. Pedal bass and toms return under the final countermelody.
def last_stand():
    s=Track(150,64)
    roots=[40,36,31,38,40,36,33,35]
    chords=[[52,55,59,66],[48,55,60,64],[50,55,59,62],[50,54,57,62],
            [52,59,64,67],[48,55,60,64],[52,57,60,64],[51,54,59,63]]
    fanfare=[
        [(0,64,1.29),(4/3,67,.53),(2,71,.82),(3,76,.82)],
        [(0,72,1.88),(2,67,.62),(8/3,69,.27),(3,72,.91)],
        [(0,71,1.57),(5/3,69,.25),(2,67,.93),(3,62,.75)],
        [(0,66,1.25),(4/3,69,.52),(2,74,1.55)],
        [(0,76,1.33),(5/3,74,.29),(2,71,.89),(3,67,.78)],
        [(0,67,.62),(2/3,72,1.24),(2,76,.66),(8/3,79,1.16)],
        [(0,76,1.3),(4/3,72,.55),(2,69,1.19),(10/3,67,.55)],
        [(0,66,.78),(1,63,.88),(2,71,1.19),(10/3,75,.55)]]
    for bar in range(64):
        a=bar*4
        i=bar%8
        r=roots[i]
        chord=chords[i]
        crest=16<=bar<32 or bar>=48
        respite=32<=bar<40
        if i==0 or (crest and i==4):
            s.hit("crash",a,.31,.4)
            s.hit("stomp",a,.95)
        if i==7:s.lift(a+4)
        if respite:
            s.hit("floor",a,.68,-.5)
            s.wash(a,[n+12 for n in chord],3.62,.121)
            s.tune(a,fanfare[i],.22,"keys")
        else:
            for t in [0,2,3+2/3]:
                s.hit("kick",a+t,.94 if t==0 else .74)
            for j,t in enumerate([0,2/3,1+2/3,2,3+1/3]):
                s.hit("floor" if j%2==0 else "tom",a+t,[.72,.44,.35,.72,.41][j],.55 if j%2 else -.6)
            for t in [1,3]:
                s.hit("march",a+t,.77)
                s.stick("snare",a+t+.035,.32,.48)
            for j in range(12):
                if crest or j%3==0:s.hit("ride" if j%3==0 else "hat",a+j/3,.092 if j%3==0 else .064,-.63)
            if i%4==3 or 40<=bar<48:
                for j in range(6):
                    s.hit("march",a+3+j/6,.16+.071*j,.45-j*.17)
            if crest:
                for side in [-1,1]:
                    s.play("chug",a,r+12,1.83,.213,side*.8)
                    s.play("chug",a+2,r+12,1.78,.206,side*.8)
        for j in range(4):
            s.play("sub" if respite else "motor",a+j,r,.91,.365 if respite else .435)
        s.wash(a,chord,3.77,.137)
        for j in range(12):
            if respite and j%3!=0:continue
            k=[0,2,1,3,2,1,0,1,2,3,1,2][j]
            pan=.55 if j%2 else -.56
            s.play("bow",a+j/3,chord[k]+(12 if i%2==1 else 0),.245,.226,pan)
            if j%3==0:
                s.play("bow",a+j/3,r+12,.32,.24,-pan)
        if crest or bar<8:
            s.tune(a,fanfare[i],.374,"horn",-12)
            if crest:
                s.tune(a,fanfare[i],.365,"lead" if bar>=48 else "strings")
                if bar>=56:
                    for j in range(2):s.play("horn",a+2*j,chord[2]+12,1.67,.166,-.36)
        elif not respite:
            for j in [0,2/3,2,3+1/3]:
                for n in chord[:3]:
                    s.play("horn",a+j,n,.49,.154,.36)
            s.tune(a,fanfare[i][::2],.172,"bell")
    s.finish("last_stand")

# The battle call returns in D major at victory, or fragments over a falling
# bass line on defeat. Allow the instrument releases and room to die away.
def victory():
    s=Track(132,7,ending=True)
    chords=[[50,57,62,66],[47,54,59,62],[43,55,59,62],[45,52,57,61],
            [43,55,59,62],[50,57,62,66]]
    call=[
        [(0,69,.5),(.75,69,.19),(1,73,.41),(1.5,74,1.3),(3,78,.82)],
        [(0,76,.72),(.75,74,.64),(1.5,71,1.25),(3,69,.7)],
        [(0,71,.95),(1,74,.44),(1.5,79,1.28),(3,78,.74)],
        [(0,76,1.4),(1.5,73,.45),(2,69,.45),(2.5,73,.4),(3,76,.81)],
        [(0,79,1.23),(1.5,78,.5),(2,76,1.23),(3.5,73,.45)],
        [(0,74,4.2)]]
    for i,chord in enumerate(chords):
        a=i*4
        long=5.1 if i==5 else 3.72
        s.hit("stomp",a,.93)
        s.wash(a,chord,long,.226)
        s.wash(a,[n+12 for n in chord[1:]],long,.154)
        s.play("sub",a,chord[0]-12,long,.48)
        s.tune(a,call[i],.54,"horn",-12)
        s.tune(a,call[i],.34,"lead")
        if i in (0,2,5):s.hit("crash",a,.42,-.35)
        if i<5:
            for j in range(8):
                s.play("pluck",a+j*.5,chord[j%4]+12,.41,.172,.52*sin(j))
            for t in [1,2.5,3.5]:s.hit("march",a+t,.46)
        else:
            for j,n in enumerate([62,66,69,74,78,81,86]):
                s.play("bell",a+j*.23,n,2.3,.234,-.5+j*.16,1)
    s.finish("victory")


def defeat():
    s=Track(84,4.5,ending=True)
    s.hit("stomp",0,1.2)
    s.hit("crash",0,.23,-.6)
    s.hit("floor",.72,.51,.5)
    s.hit("snare",.72,.22,.5)
    for a,r,chord,length in [(0,38,[50,57,62,65],3.45),(4,36,[48,55,60,64],1.85),
                             (6,34,[46,53,57,62],3.5),(10,33,[45,52,57,61],1.8),
                             (12,38,[50,57,62,65],3.37)]:
        s.wash(a,chord,length,.194,"air")
        s.play("sub",a,r,length,.42)
        s.play("horn",a,r+12,length,.194,-.48)
        for j,n in enumerate(chord):
            s.play("keys",a+.065*j,n,length,.243,.38 if j%2 else -.39)
    for a,n,d in [(0,69,.58),(.75,69,.2),(1,72,.5),(1.5,74,1.7),(3.5,72,.4),
                  (4,67,1.6),(6,65,1.5),(7.8,64,.65),(8.6,62,1.12),
                  (10,61,1.82),(12,62,2.85),(13,57,1.85),(14.5,50,1.25)]:
        s.play("keys",a,n,d,.51,0,1)
        s.play("bell",a+.055,n+12,d,.112,.52)
    s.finish("defeat")


# Wave 4, C minor. A 3+3+2 attack across a straight backbeat; picked octaves
# trade with the lead before the twin guitars take over in the last refrain.
def breach():
    s=Track(160,64)
    roots=[36,36,32,34,36,39,32,31]
    chords=[[55,60,63],[51,55,62],[51,56,60],[53,58,62],
            [55,60,63],[55,58,63],[51,56,60],[50,55,59]]
    hook=[
        [(0,72,.44),(.75,67,.43),(1.5,70,.44),(2,72,1.33),(3.5,75,.38)],
        [(0,74,.86),(1,72,.42),(1.5,70,.9),(2.5,67,.4),(3,63,.86)],
        [(0,68,.43),(.75,70,.41),(1.5,72,1.35),(3,75,.84)],
        [(0,77,.62),(.75,75,.61),(1.5,74,.45),(2,70,.8),(3,65,.41),(3.5,67,.38)],
        [(0,67,.44),(.5,72,.45),(1,75,.4),(1.5,79,.88),(2.5,77,.35),(3,75,.81)],
        [(0,74,.38),(.5,75,.83),(1.5,70,.74),(2.5,67,.6),(3.25,63,.61)],
        [(0,68,.68),(.75,72,.64),(1.5,75,.83),(2.5,72,.33),(3,68,.82)],
        [(0,67,.55),(.75,65,.45),(1.5,62,.44),(2,59,.73),(3,62,.38),(3.5,67,.41)]]
    for bar in range(64):
        a=bar*4
        i=bar%8
        r=roots[i]
        chord=chords[i]
        solo=16<=bar<32 or bar>=48
        half=32<=bar<40
        if i%4==0:
            s.hit("crash",a,.305,.51)
            s.hit("stomp",a,.85)
        if i==7:s.lift(a+4)
        hits=[0,.75,1.5,2,2.75,3.5] if i%2==0 else [0,.5,1.5,2.25,2.5,3.25]
        if half:hits=[0,1.5,2.75,3.5]
        for j,t in enumerate(hits):
            s.hit("kick",a+t,.9 if j%3==0 else .68)
            n=r+(7 if i%2 and j==4 else 0)
            s.play("motor",a+t,n,.52 if half else .39,.49)
        for t in ([2] if half else [1,3]):
            s.hit("snare",a+t,.92)
            s.stick("march",a+t+.034,.35,-.33)
        for j in range(8):
            s.hit("open" if j%2 and solo else "hat",a+j*.5,.131 if j%2 else .09,-.47)
        if i in (3,7):
            for j in range(6):
                s.hit("tom" if j<3 else "floor",a+3+j/6,.45+j*.05,-.63+.21*j)
        if half or i%2==0:s.hit("anvil",a+1.5,.32,.58)
        for side in [-1,1]:
            for j,t in enumerate(hits):
                d=.2 if not solo and j%3 else .445
                if j==len(hits)-1:d=.41
                n=r+12+(7 if j==4 and i%2 else 0)
                s.play("chug",a+t+.009*(side+1),n,d,.48,side*.82)
        if solo:
            s.wash(a,chord,3.72,.102)
            s.tune(a,hook[i],.423,"axe")
            if bar%16>=8:
                for t,n,d in hook[i]:
                    if d>.5:s.play("lead",a+t,n-12,d,.292,-.27)
        elif half:
            s.wash(a,chord,3.8,.175,"air")
            s.tune(a,hook[i][::2],.26,"bell")
        elif bar<8 or bar>=40:
            s.tune(a,hook[i][:3],.28,"axe",-12)
            for t in [2,2.75,3.5]:
                s.play("roar",a+t,r+12,.38,.29)
        else:
            for j in range(16):
                n=chord[[0,1,2,0,1,0,2,1][j%8]]
                s.play("pluck",a+j*.25,n+12,.187,.149,.6*sin(j))
            s.tune(a,hook[i][2:],.258,"reed")
    s.finish("breach")


# Wave 5, B minor. Upward piano figures and suspended synth chords open out
# into a high-altitude dance theme. The second ascent starts a beat earlier.
def updraft():
    s=Track(147,64)
    roots=[35,31,38,33,35,31,40,42]
    chords=[[54,59,62,69],[55,59,62,66],[54,57,62,64],[52,57,61,64],
            [54,59,62,66],[50,55,59,66],[52,55,59,64],[54,58,61,64]]
    hook=[
        [(0,66,.32),(.5,69,.36),(1,71,1.34),(2.5,74,.39),(3,73,.78)],
        [(0,71,.67),(.75,69,.39),(1.5,67,.71),(2.5,62,.4),(3,67,.4),(3.5,71,.36)],
        [(0,74,1.43),(1.5,73,.4),(2,69,.72),(2.75,66,.37),(3.5,64,.39)],
        [(0,64,.77),(1,69,.4),(1.5,73,.88),(2.5,76,1.18)],
        [(0,78,1.26),(1.5,76,.39),(2,74,.7),(2.75,73,.36),(3.5,71,.38)],
        [(0,71,1.4),(1.5,67,.38),(2,74,.69),(2.75,71,.75)],
        [(0,76,.86),(1,74,.37),(1.5,71,.78),(2.5,67,.61),(3.25,64,.5)],
        [(0,66,.65),(.75,70,.42),(1.5,73,1.07),(2.75,70,.57),(3.5,66,.34)]]
    for bar in range(64):
        a=bar*4
        i=bar%8
        chord=chords[i]
        r=roots[i]
        flight=8<=bar<24 or bar>=40
        glide=24<=bar<32
        if i==0:s.hit("crash",a,.26,.4)
        if bar in (7,23,31,39,55,63):s.lift(a+4)
        if glide:
            s.hit("stomp",a,.78)
            s.hit("snare",a+2,.32,-.3)
            s.play("sub",a,r,3.8,.46)
        else:
            for j in range(4):
                s.hit("kick",a+j,1.02)
                s.hit("open",a+j+.5,.15,.43)
                s.hit("hat",a+j+.25,.066,-.63)
                s.hit("hat",a+j+.75,.09,-.35)
                if j%2:
                    s.hit("snare",a+j,.71)
                    s.hit("rim",a+j+.038,.272,.37)
                s.play("sub",a+j+.25,r,.7,.49)
                s.play("motor",a+j+.5,r+12,.34,.31)
                if flight:
                    for k,n in enumerate(chord[:3]):
                        s.play("lead",a+j+.42,n,.41,.108,(k-1)*.74)
        if i==7:
            for j in range(8):s.hit("rim",a+2+j*.25,.145+j*.047,.43)
        s.wash(a,chord,3.65,.135 if glide else .085,"strings")
        for j in range(16):
            k=[0,1,2,1,3,2,1,2][j%8]
            n=chord[k]+(12 if j%8 in (3,4,7) else 0)
            if glide and j%2:continue
            s.play("keys" if glide else "pluck",a+j*.25,n,.22,.157,.67*sin(j*1.84))
        if flight:
            s.tune(a,hook[i],.405,"lead")
            if bar>=48:
                s.tune(a,hook[i],.174,"keys",12)
                for j in range(2):
                    s.play("reed",a+2*j,chord[j],1.64,.147,-.42)
        elif glide or bar<8:
            s.tune(a,hook[i],.358,"keys")
            if i%2:s.tune(a,hook[i][::2],.119,"bell",12)
        else:
            s.tune(a,hook[i][:3],.292,"reed")
            for j in range(8):
                s.hit("march",a+j*.5,.081+.023*i,.41)
                if i>=6:s.hit("rim",a+j*.5+.25,.12,-.46)
    s.finish("updraft")


# The last wave and the queen share the D-A-D signal. The queen flattens
# its upper neighbour; the relief cue opens into F major instead.
def daybreak():
    s=Track(168,72)
    roots=[38,34,41,36,38,31,34,33]
    chords=[[53,57,62,65],[53,58,62,65],[53,57,60,65],[52,55,60,64],
            [50,57,62,65],[50,55,58,62],[53,58,62,69],[52,57,61,64]]
    theme=[
        [(0,62,.41),(.5,69,.38),(1,74,1.36),(2.5,72,.38),(3,69,.78)],
        [(0,70,1.37),(1.5,74,.39),(2,77,.82),(3,76,.44),(3.5,74,.38)],
        [(0,72,.73),(.75,69,.38),(1.5,65,.64),(2.5,69,.39),(3,72,.89)],
        [(0,76,1.31),(1.5,74,.39),(2,72,.42),(2.5,67,1.17)],
        [(0,69,.4),(.5,74,.38),(1,77,.87),(2,81,1.17),(3.5,79,.35)],
        [(0,79,.84),(1,77,.44),(1.5,74,.88),(2.5,70,.38),(3,67,.87)],
        [(0,70,.59),(.75,72,.55),(1.5,74,1.06),(2.75,77,.58),(3.5,76,.31)],
        [(0,76,1.19),(1.5,73,.39),(2,69,.83),(3,64,.34),(3.5,61,.38)]]
    for bar in range(72):
        a=bar*4
        i=bar%8
        r=roots[i]
        chord=chords[i]
        open_sky=32<=bar<40
        charge=bar<8 or 16<=bar<32 or bar>=48
        if i==0:
            s.hit("crash",a,.34,-.43)
            s.hit("stomp",a,.97)
        if i==7 and bar!=7:s.lift(a+4)
        if not open_sky:
            for t in ([0,.5,1.5,2,2.5,3.5] if charge else [0,.75,1.5,2,3.25]):
                s.hit("kick",a+t,.88 if t%2==0 else .58)
            for t in [1,3]:
                s.hit("snare",a+t,.87)
                s.stick("march",a+t+.03,.36,.45)
            for j in range(8):
                s.hit("ride" if charge and j%2==0 else "hat",a+.5*j,.099 if j%2 else .119,.56)
            if i%4==3 or 40<=bar<48:
                for j in range(4):
                    s.hit("floor" if j>1 else "tom",a+3+j*.25,.53-j*.04,-.47+.29*j)
            for j in range(8):
                s.play("motor",a+j*.5,r+12*(j==7),.425,.392)
        else:
            s.play("sub",a,r,3.76,.372)
            s.hit("floor",a,.66,-.35)
            s.hit("tom",a+2.75,.43,.33)
        s.wash(a,chord,3.77,.157 if open_sky else .104)
        for j in range(16):
            if open_sky and j%2:continue
            k=[0,1,2,1,3,2,1,2,0,1,2,3,1,3,2,1][j]
            n=chord[k]+(12 if j%4==3 else 0)
            s.play("keys" if open_sky else "bow",a+j*.25,n,.207,.186 if j%2 else .254,.61 if j%2 else -.58)
        if charge:
            s.tune(a,theme[i],.442,"horn",-12)
            s.tune(a,theme[i],.365,"axe" if 24<=bar<32 or bar>=56 else "lead")
            for side in [-1,1]:
                for t,d in [(0,1.3),(1.5,.32),(2,1.26),(3.5,.36)]:
                    s.play("chug",a+t,r+12,d,.218,side*.84)
            if bar>=56:s.wash(a,chord[1:],3.69,.115,"choir")
        elif open_sky:
            s.wash(a,chord[1:],3.59,.189,"choir")
            s.tune(a,theme[i],.317,"bell")
        else:
            s.tune(a,theme[i][::2],.341,"reed",-12)
            for t in [.75,1.5,2.75,3.5]:
                for n in chord[1:]:s.play("horn",a+t,n,.364,.183,-.4)
    s.finish("daybreak")


# The queen attacks at the start of the wave. Give her an immediate identity:
# a low D pedal, E-flat friction and a three-note distress call over a second
# pulse in 3+3+2. Keep the sub and choir separated from the weapon transients.
def abyss():
    s=Track(132,56)
    roots=[38,38,39,38,34,31,39,33]
    chords=[[50,57,62,65],[50,57,63,67],[51,58,63,67],[50,56,62,65],
            [46,53,58,62],[43,50,55,58],[51,58,63,67],[45,52,58,61]]
    signal=[
        [(0,50,.42),(.5,57,.36),(1,62,1.14),(2.5,63,.42),(3,62,.83)],
        [(0,63,.72),(.75,62,.63),(1.5,57,1.18),(3,51,.83)],
        [(0,58,.85),(1,63,.72),(2,67,1.38),(3.5,65,.37)],
        [(0,62,1.17),(1.5,56,.42),(2,53,.71),(2.75,51,.45),(3.5,50,.37)],
        [(0,53,.4),(.5,58,.39),(1,62,.8),(2,65,.74),(3,62,.73)],
        [(0,58,.7),(.75,55,.45),(1.5,50,1.07),(3,55,.78)],
        [(0,51,.83),(1,58,.4),(1.5,63,1.13),(3,62,.81)],
        [(0,61,1.21),(1.5,58,.34),(2,57,.76),(3,52,.41),(3.5,49,.4)]]
    for bar in range(56):
        a=bar*4
        i=bar%8
        r=roots[i]
        chord=chords[i]
        hunt=8<=bar<24 or bar>=32
        stalk=24<=bar<32
        if i%2==0:
            s.hit("stomp",a,1.14)
            s.hit("anvil",a,.32,.42)
        if i==0:s.hit("crash",a,.28,-.54)
        if i==7:s.lift(a+4)
        s.play("sub",a,r,3.88,.513)
        s.wash(a,chord[1:],3.51,.158 if hunt else .208,"choir")
        # Chromatic alarm above the low ostinato, doubled in the last section.
        if i<4 or stalk:
            for t,n in [(0,74),(1.5,75),(3,74)]:
                s.play("bell",a+t,n,.72,.138 if not stalk else .238,-.45,1)
        if stalk:
            for t in [0,.38,2,2.38]:
                s.hit("floor",a+t,.85 if t%1==0 else .48)
            s.play("roar",a,r+12,2.87,.37)
            s.tune(a,signal[i][::2],.237,"keys",12)
            continue
        for t in [0,.75,1.5,2,2.75,3.5]:
            s.hit("kick",a+t,.91 if t%2==0 else .62)
            s.hit("floor",a+t+.035,.52,.58 if t<2 else -.58)
        for t in ([1,3] if hunt else [2]):
            s.hit("march",a+t,.88)
            s.stick("snare",a+t+.045,.4,-.35)
        if i%4==3:
            for j in range(6):
                s.hit("tom" if j<3 else "floor",a+3+j/6,.53+j*.066,.63-.21*j)
        for j in range(16):
            if j%2 and not hunt:continue
            n=[r+12,r+19,chord[2],r+12][j%4]
            if j in (6,14):n=chord[3]
            s.play("bow",a+j*.25,n,.205,.317 if j%2==0 else .22,.48 if j%2 else -.48)
            if j%2==1:s.hit("hat",a+j*.25,.065,.45)
        for t,d in [(0,1.13),(1.5,.43),(2.75,.76)]:
            for side in [-1,1]:
                s.play("chug",a+t,r+12,d,.31,side*.79)
            s.play("roar",a+t,r,d,.396)
        s.tune(a,signal[i],.451,"horn")
        if 16<=bar<24 or bar>=40:
            s.tune(a,signal[i],.274,"reed",12)
            if i%2==0:s.hit("anvil",a+2.75,.27,-.44)
    s.finish("abyss")


if __name__=="__main__":
    tracks={fn.__name__:fn for fn in (ignition,overrun,last_stand,breach,updraft,daybreak,abyss,victory,defeat)}
    for key in sys.argv[1:] or tracks:
        tracks[key]()
