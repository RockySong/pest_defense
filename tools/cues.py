"""Render SWARMFALL feedback cues. Python 3 + NumPy + SciPy, no sample library."""
from pathlib import Path
import numpy as np
from scipy.io.wavfile import write
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parents[1] / "sound"
rng = np.random.default_rng(718)
tau = 2 * np.pi


class Cue:
    def __init__(self, duration):
        self.mix = np.zeros(round(SR * duration))

    def layer(self, start, length, amplitude, wave, decay, attack=.002):
        idx = round(start * SR)
        t = np.arange(min(round(length * SR), len(self.mix)-idx)) / SR
        env = np.minimum(t/attack, 1) * np.exp(-decay*t/length)
        env *= np.minimum((len(t)/SR-t)/.016, 1)
        self.mix[idx:idx+len(t)] += amplitude * env * wave(t)

    def note(self, start, midi, length, level, kind="glass", slide=0):
        freq = 440 * 2**((midi-69)/12)

        def tone(t):
            phase = tau*freq*(t+slide*(1-np.exp(-48*t))/48)
            if kind == "glass":
                return (np.sin(phase)+.3*np.sin(phase*2.005)*np.exp(-18*t)
                        +.16*np.sin(phase*3.52)*np.exp(-32*t))
            if kind == "chime":
                return np.sin(phase+.95*np.exp(-13*t)*np.sin(phase*2.002))+.21*np.sin(phase*1.002)
            if kind == "brass":
                return np.tanh(1.6*np.sin(phase)+.54*np.sin(phase*2)+.34*np.sin(phase*3))
            return np.sin(phase)+.19*np.sin(3*phase)*np.exp(-15*t)

        self.layer(start, length, level, tone, 4.1 if kind=="glass" else 3.25,
                   .009 if kind=="brass" else .003)

    def tap(self, start, pitch, level):
        def click(t):
            x = rng.normal(size=len(t))
            y = sosfilt(butter(2, [pitch*.58, pitch*1.8], fs=SR, btype="bandpass", output="sos"), x)
            return y / np.std(y)
        self.layer(start, .045, level*.33, click, 7, .0005)
        self.layer(start, .072, level, lambda t: np.sin(tau*pitch*(.25*t+.0011*(1-np.exp(-224*t)))), 6, .001)

    def save(self, name):
        x = self.mix.copy()
        x[-360:] *= np.linspace(1, 0, 360)
        x = .85*np.tanh(x * (.205/np.sqrt(np.mean(x*x))))
        write(OUT/(name+".wav"), SR, np.round(32767*x).astype(np.int16))


def render():
    # Compact pair of tactile taps, then a distinct tonal signature per mount.
    for i, (length, latch) in enumerate([(.265, 1800), (.365, 780), (.31, 2470), (.285, 1340)]):
        c = Cue(length)
        c.tap(0, latch, .84)
        c.tap(.043, latch*.66, .69)
        if i==0:
            c.note(.023, 74, .17, .65, "glass")
            c.note(.086, 81, .172, .54, "glass")
        elif i==1:
            c.note(.008, 50, .33, .82, "brass", .62)
            c.note(.09, 57, .23, .68, "brass", -.13)
            c.tap(.085, 1180, .91)
        elif i==2:
            for j, n in enumerate([78, 85, 90]):
                c.note(.012+j*.062, n, .154, .6, "pulse", -.06)
        else:
            for j, start in enumerate([0, .063, .108, .143]):
                c.tap(start, 1250+290*j, .65)
            c.note(.008, 69, .26, .72, "brass", -.84)
        c.save(["mount_ahead","mount_cannon","mount_missile","mount_gatling"][i])

    # Q: a curling high arpeggio. E: a low octave leap. F: three spaced drops.
    c=Cue(.68)
    for j,n in enumerate([74,81,85,90]):
        c.note(.069*j,n,.44,.64-j*.045,"chime",-.085)
    c.save("ready_charm")
    c=Cue(.56)
    c.note(0,62,.28,.73,"brass",-.12)
    c.note(.132,74,.416,.8,"brass")
    c.note(.135,81,.34,.39)
    c.save("ready_sky")
    c=Cue(.6)
    for j,n in enumerate([88,83,79]):
        c.tap(.111*j,2210-300*j,.39)
        c.note(.111*j,n,.171 if j<2 else .37,.81,"glass")
    c.save("ready_cluster")

    c=Cue(.89)
    for start,n in [(0,62),(.082,66),(.164,69),(.246,74),(.398,81)]:
        c.note(start,n,.49,.61,"chime")
    for n in (62,69,78):c.note(.398,n,.48,.25,"pulse")
    c.save("perk_ready")
    c=Cue(.64)
    c.note(0,57,.44,.68,"brass",.09)
    for j,n in enumerate([69,73,76]):c.note(.085+j*.079,n,.38,.55)
    c.save("elite_reward")

    c=Cue(.092)
    c.tap(0,2760,.74)
    c.tap(.021,1680,.3)
    c.note(.001,84,.088,.45,"pulse",.27)
    c.save("ui_click")
    c=Cue(.128)
    c.note(0,79,.123,.65,"pulse",-.13)
    c.save("ui_step")
    for name,notes,duration in [
            ("ui_open",[69,76],.238), ("ui_back",[74,66],.213),
            ("ui_apply",[74,81,86],.37), ("ui_roll",[81,78,74,83],.424)]:
        c=Cue(duration)
        for j,n in enumerate(notes):
            c.note(.061*j,n,duration-.061*j,.6,"glass" if j else "pulse")
        c.save(name)


if __name__=="__main__":
    render()
