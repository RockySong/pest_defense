"""Rebuild original, synthesized audio assets with Python, NumPy and SciPy."""
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt, resample_poly
from scipy.io.wavfile import write
import subprocess
import sys
from math import gcd
import music

OUT = Path(__file__).resolve().parents[1] / 'sound'
album = len(sys.argv)>1 and sys.argv[1]=='--ost'
SR = 32000
rng = np.random.default_rng(151)
sin = np.sin
tau = np.pi * 2

def time(d):
    return np.arange(round(SR * d)) / SR

def pitch(t, start, end, rate=18):
    return sin(tau * (end * t + (start-end)*(1-np.exp(-rate*t))/rate))

def noise(t, band):
    z = rng.normal(size=t.size)
    u = sosfilt(butter(3, band, 'bandpass',fs=SR,output='sos'),z)
    return u / max(np.std(u), .0001)

def save(name, data, vol=.9):
    if album:
        return
    data *= np.minimum(1,np.arange(len(data))/18)
    data[-100:] *= np.linspace(1,0,100)
    write(OUT / (name+'.wav'),SR,(data*vol*32766/max(abs(data))).astype('int16'))

for name,tail,body,speed in [('ahead',.37,107,19),('nova',1.3,53,6),('viper',.19,142,38),('boom',1.5,41,4.4),('pop',.4,163,14)]:
    t=time(tail)
    hit=pitch(t,780,body,speed*5)*np.exp(-t*speed)
    snap=noise(t,[1300,8200])*np.exp(-t*speed*3)
    thud=noise(t,[40,body*3])*np.exp(-t*speed)
    echo=noise(t,[110,1240])*np.exp(-t*speed*.74)
    y=np.tanh(1.64*hit+snap*.67+thud*.85+echo*.49)
    y+=.26*np.roll(y,round(SR*.062))*np.minimum(t*21,1)
    save(name,y)

for name,f,h,d in [('switch',430,1320,.18),('ping',620,1240,.14),('wave',195,392,1.12),('charm',227,891,1.64),('lost',294,74,1.5),('win',392,784,1.8),('warn',244,148,.4)]:
    t=time(d)
    y=sum(pitch(t,f*i,h*i,6/d)*np.exp(-t*3/d)/i for i in (1,1.5,2,3))
    if d>1: y*=.72+.28*sin(t*28)
    save(name,y)

for name,d in [('swish',.68),('air',1.65),('acid',.87)]:
    t=time(d)
    y=(noise(t,[170,4200])*.31+pitch(t,840,89,3/d)*.34+noise(t,[60,350])*.56)
    save(name,y*np.sin(np.pi*(t/d)**.66)**2)

# Sixteen-bar loop in D minor. Pulsing sine bass, rubbed metallic bell and drums.
if album:
    SR=music.SR
beat=.50
total=time(beat*64)
score=np.zeros((len(total),2)) if album else np.zeros_like(total)
# The menu is mono at 32 kHz. Use the battle kit at a softer level on beat 3.
skin,body=music.fg_skin()
backbeat=music.FG_SKIN*(skin+(music.FG_BODY_GAIN-1)*body)
stick=music.fg_snap("snare")
backbeat[:len(stick)]+=music.FG_STICK*stick
factor=gcd(SR,music.SR)
backbeat=resample_poly(backbeat,SR//factor,music.SR//factor)
def add(start,clip,pan=0.):
    offset=round(start*SR)
    ids=(np.arange(len(clip))+offset)%len(score)
    if album:
        score[ids]+=clip[:,None]*np.sqrt([1-pan,1+pan])
    else:
        score[ids]+=clip

for b in range(64):
    root=[73.416,58.27,87.307,65.407][(b//4)%4]
    t=time(.48)
    add(b*beat,.36*pitch(t,133,43,29)*np.exp(-t*9))
    for j in range(2):
        f=root*(1.5 if j==1 and b%4==3 else 1)
        add(b*beat+j*.25,(sin(tau*f*t)+.36*sin(tau*f*2*t))*.13*np.exp(-t*11))
    add(b*beat+.25,.024*noise(t,[4400,9600])*np.exp(-t*40),.32)
    if b%4==2:
        add(b*beat,.09*backbeat)
        add(b*beat,.012*noise(t,[230,2700])*np.exp(-t*14))
    if b%4==0:
        t=time(3.8)
        for ratio,pan in zip([1,1.5,2,3.01,4],[0,-.36,.36,-.6,.6]):
            add(b*beat,.064*sin(tau*root*ratio*t+.33*sin(t*7))*np.sin(np.pi*t/3.8)**2,pan)
    if b%8 in (0,3,5,6):
        t=time(2.6)
        f=[440,392,349,294,261.63,220,294,329.63][(b//8+b%8)%8]
        seq=sum(sin(tau*t*f*i)*np.exp(-t*1.64*i)/i for i in [1,2.01,3.0,4.48])
        for t0,pan in zip([0,.375,.75],[-.18,.64,-.64]):
            add(b*beat+t0,seq*.078*np.exp(-t0*2)*np.minimum(t*152,1),pan)
if album:
    write(sys.argv[2],SR,(score*(.90/np.max(abs(score)))).astype('float32'))
else:
    save('valley',score)
    subprocess.run(['ffmpeg','-loglevel','error','-y','-i',str(OUT/'valley.wav'),'-c:a','libvorbis','-q:a','4',str(OUT/'valley.ogg')],check=True)
    (OUT/'valley.wav').unlink()
