"""Standalone OST export. WAV masters come straight from the game synthesizer.
Use python tools/ost.py render, then encode, then album --artist NAME.
Number the cover sources 01.png ... 17.png in preview/OST-master.
"""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

import numpy as np
from scipy.io import wavfile

import music
import encore


ROOT = Path(__file__).resolve().parents[1]
MASTERS = ROOT / "preview" / "OST-master"
DEST = ROOT / "mp3"
ALBUM = "害虫防御 · SWARMFALL (Original Game Soundtrack)"
TRACKS = [
    ("valley", "山谷", "Valley", "序曲"),
    ("ignition", "点火线", "Ignition", "01A"),
    ("flare", "信号焰", "Flare", "01B"),
    ("overrun", "蜂群超速", "Overrun", "02A"),
    ("slipstream", "尾流追逐", "Slipstream", "02B"),
    ("last_stand", "决战黎明", "Last Stand", "03A"),
    ("standard", "迎风战旗", "Standard", "03B"),
    ("breach", "破甲冲锋", "Breach", "04A"),
    ("arcflash", "电弧过载", "Arcflash", "04B"),
    ("updraft", "逆风升空", "Updraft", "05A"),
    ("aurora", "极光航线", "Aurora", "05B"),
    ("daybreak", "守到天明", "Daybreak", "06A"),
    ("horizon", "天际线", "Horizon", "06B"),
    ("abyss", "深渊王座", "Abyss", "虫后 A"),
    ("eclipse", "日蚀", "Eclipse", "虫后 B"),
    ("victory", "破晓凯旋", "Victory", "胜利"),
    ("defeat", "最后一盏灯", "Defeat", "失守"),
]


def write_master(name, samples, beat=None):
    assert samples.shape[1] == 2 and np.isfinite(samples).all()
    if beat is not None:
        # Smooth the last two bars of looping material for independent playback.
        frames = round(8 * beat * music.SR)
        samples[-frames:] *= np.cos(np.linspace(0, np.pi/2, frames)[:, None])**2
        samples[:200] *= np.linspace(0, 1, 200)[:, None]
    wavfile.write(MASTERS / (name + ".wav"), music.SR, samples.astype("<f4"))
    print(name, round(len(samples) / music.SR, 2), "s", flush=True)


class MasterTrack(music.Track):
    def encode(self, name, mix):
        write_master(name, mix, self.beat if self.loop else None)


def render(selection):
    MASTERS.mkdir(parents=True, exist_ok=True)
    # Both score modules resolve Track when the arrangement is played.
    game_track = music.Track
    music.Track = encore.Track = MasterTrack
    try:
        for name, *_ in TRACKS:
            if selection and name not in selection:
                continue
            if name == "valley":
                temp = MASTERS / "menu-stereo.wav"
                subprocess.run([sys.executable, "-B", str(ROOT / "tools" / "soundtrack.py"),
                                "--ost", str(temp)], check=True)
                rate, x = wavfile.read(temp)
                assert rate == music.SR
                write_master(name, x, .5)
                temp.unlink()
            else:
                getattr(music if hasattr(music, name) else encore, name)()
    finally:
        music.Track = encore.Track = game_track


def meter(path):
    result = subprocess.run(["ffmpeg","-hide_banner","-nostats","-i",str(path),
                             "-map","0:a:0","-af","ebur128=peak=true:framelog=verbose",
                             "-f","null","-"], capture_output=True, check=True)
    report = result.stderr.decode("utf8", errors="replace").split("Summary:")[-1]
    return tuple(float(re.search(pattern,report)[1]) for pattern in
                 (r"I:\s+([-\d.]+) LUFS", r"Peak:\s+([-\d.]+) dBFS"))


def encode():
    for name, *_ in TRACKS:
        master = MASTERS / (name + ".wav")
        track = MASTERS / (name + ".mp3")
        integrated, peak = meter(master)
        # A static gain, without dynamic compression or limiting. Leave room
        # for codec overshoot and keep the quiet closing cue more restrained.
        target = -16 if name == "defeat" else -14
        gain = min(target - integrated, -1.6 - peak)
        for attempt in range(3):
            subprocess.run(["ffmpeg","-y","-v","error","-i",str(master),
                            "-map_metadata","-1","-af",f"volume={gain:.3f}dB:precision=double",
                            "-c:a","libmp3lame","-b:a","320k","-compression_level","0",
                            "-write_xing","1","-id3v2_version","3",str(track)],check=True)
            loudness, true_peak = meter(track)
            if true_peak <= -1:
                break
            gain -= true_peak + 1.3
        if true_peak > -1:
            raise ValueError(f"Peak too high for {name}")
        print(f"{name}  {loudness:.1f} LUFS  {true_peak:.1f} dBTP",flush=True)


def album(artist):
    from mutagen.id3 import ID3, APIC, TIT2, TPE1, TPE2, TALB, TRCK, TIT1, TCON, TXXX
    from mutagen.mp3 import MP3
    import io
    from PIL import Image

    art = DEST / "Artwork"
    art.mkdir(exist_ok=True,parents=True)
    (DEST / ".gdignore").touch()
    playlist = ["#EXTM3U"]
    booklet = []
    for i,(name,cn,en,group) in enumerate(TRACKS,1):
        title = f"{cn} ({en})"
        stem = f"{i:02} - {group} - {title}"
        cover = art / (stem + ".png")
        source = MASTERS / f"{i:02}.png"
        if source.exists():
            shutil.copyfile(source,cover)
        jpg = io.BytesIO()
        with Image.open(cover) as image:
            if image.width != image.height:
                raise ValueError(f"Expected square cover: {cover}")
            image.convert("RGB").save(jpg, "JPEG", quality=95, subsampling=0, optimize=True)
        song = DEST / (stem+".mp3")
        shutil.copyfile(MASTERS / (name+".mp3"),song)
        tags = ID3()
        for frame, value in [(TIT2,title),(TPE1,artist),(TPE2,artist),(TALB,ALBUM),
                             (TRCK,f"{i:02}/{len(TRACKS)}"),(TCON,"Soundtrack"),(TIT1,group)]:
            if value:
                tags.add(frame(encoding=1,text=value))
        if 2 <= i <= 15:
            tags.add(TXXX(encoding=1,desc="Artwork",text="A / Cartoon" if i%2==0 else "B / Photoreal"))
        tags.add(APIC(encoding=1,mime="image/jpeg",type=3,desc="Cover",data=jpg.getvalue()))
        tags.save(song,v2_version=3)
        mp = MP3(song)
        assert mp.info.bitrate == 320000 and mp.info.channels == 2
        assert mp.info.sample_rate == music.SR
        assert mp.tags.getall("APIC")[0].data == jpg.getvalue()
        playlist.extend([f"#EXTINF:{round(mp.info.length)},{artist} - {title}",song.name])
        booklet.append([cn,en,group,stem,mp.info.length])
    (DEST / "SWARMFALL.m3u8").write_text("\n".join(playlist)+"\n",encoding="utf-8")
    template = Path(__file__).with_name("ost.html").read_text(encoding="utf-8")
    (DEST / "曲册.html").write_text(template.replace("/*TRACKS*/[]",json.dumps(booklet,ensure_ascii=False)),
                                  encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["render", "encode", "album"])
    parser.add_argument("tracks", nargs="*")
    parser.add_argument("--artist", default="SWARMFALL")
    args = parser.parse_args()
    if args.command == "render":
        invalid = set(args.tracks).difference(row[0] for row in TRACKS)
        if invalid:
            parser.error("Unknown track " + str(invalid))
        render(args.tracks)
    elif args.command == "encode":
        encode()
    else:
        album(args.artist)


if __name__ == "__main__":
    main()
