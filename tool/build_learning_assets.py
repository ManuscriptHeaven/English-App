#!/usr/bin/env python3
"""Builds everything in assets/learn/: lesson content, pictures and recorded voice.

Edit TOPICS below (Level 1) or level2.py (Level 2) to add or change words, then run:

  python tool/build_learning_assets.py --emoji <fluentui-emoji checkout> \
      --kokoro <kokoro-v1.0.onnx> --voices <voices-v1.0.bin> [--jobs 3]

Pictures: Microsoft Fluent Emoji (MIT). Voice: Kokoro-82M (Apache 2.0).
Needs: pip install kokoro-onnx soundfile pillow numpy, plus ffmpeg.
Clips that already exist are kept; delete one to record it again.
"""
import argparse, json, math, re, subprocess, tempfile, zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import level2, together

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "learn"
VOICE, SPEED = "af_heart", 0.8  # Pip
# Other people in the Level 2 talks. Their clips are called <person>_<line>.
PEOPLE = dict(man="am_michael", woman="af_bella", friend="af_sky")

# Each topic: id, title, cover picture, colour, sentence and question patterns,
# then lessons, each a list of (word, picture[, sentence override]).
AN = lambda w: ("an " if w[0] in "aeiou" else "a ") + w
IT_IS = lambda w: f"It is {AN(w)}."
THIS_IS_A = lambda w: f"This is {AN(w)}."
MY = lambda w: f"This is my {w}."
WHERE = lambda w: f"Where is the {w}?"

TOPICS = [
    ("abc", "ABC", "letter:Abc", "FF6B6B", None, lambda w: f"Find the letter {w}.", [
        [("A", "Red apple", "apple"), ("B", "Soccer ball", "ball"), ("C", "Cat", "cat"), ("D", "Dog", "dog")],
        [("E", "Egg", "egg"), ("F", "Fish", "fish"), ("G", "Goat", "goat"), ("H", "House", "house")],
        [("I", "Soft ice cream", "ice cream"), ("J", "Jeans", "jeans"), ("K", "Kite", "kite"), ("L", "Lion", "lion")],
        [("M", "Full moon face", "moon"), ("N", "Nose", "nose"), ("O", "Tangerine", "orange"), ("P", "Pencil", "pencil")],
        [("Q", "Princess", "queen"), ("R", "Rabbit", "rabbit"), ("S", "Sun", "sun"), ("T", "Deciduous tree", "tree")],
        [("U", "Umbrella", "umbrella"), ("V", "Minibus", "van"), ("W", "Watermelon", "watermelon")],
        [("X", "Fox", "fox"), ("Y", "Yo-yo", "yo-yo"), ("Z", "Zebra", "zebra")],
    ]),
    ("hello", "Nice Words", "Waving hand", "FF9F43", None, lambda w: f"Which one is {w}?", [
        [("hello", "Waving hand", "Hello, my friend!"), ("please", "Palms up together", "Yes, please."),
         ("thank you", "Folded hands", "Thank you very much."), ("sorry", "Pensive face", "I am sorry.")],
        [("yes", "Thumbs up", "Yes, I can."), ("no", "Thumbs down", "No, thank you."),
         ("good morning", "Sunrise", "Good morning, Mom!"), ("good night", "Night with stars", "Good night, Dad!")],
    ]),
    ("numbers", "Numbers", "number:3", "4D9DE0", lambda w: f"I see {w}.", lambda w: f"Find {w}.", [
        [(w, f"number:{i}", f"I see {w} apple{'s' if i > 1 else ''}.") for i, w in
         enumerate(["one", "two", "three", "four", "five"], 1)],
        [(w, f"number:{i}", f"I see {w} apples.") for i, w in
         enumerate(["six", "seven", "eight", "nine", "ten"], 6)],
    ]),
    ("colors", "Colors", "Artist palette", "9B5DE5", lambda w: f"It is {w}.", lambda w: f"Find the color {w}.", [
        [("red", "color:E53935"), ("blue", "color:1E88E5"), ("yellow", "color:FDD835"), ("green", "color:43A047")],
        [("orange", "color:FB8C00"), ("purple", "color:8E24AA"), ("black", "color:2B2B2B"), ("white", "color:FFFFFF")],
    ]),
    ("animals", "Animals", "Lion", "43AA8B", IT_IS, WHERE, [
        [("cat", "Cat"), ("dog", "Dog"), ("bird", "Bird"), ("fish", "Fish")],
        [("cow", "Cow"), ("horse", "Horse"), ("sheep", "Ewe"), ("duck", "Duck")],
        [("lion", "Lion"), ("elephant", "Elephant"), ("monkey", "Monkey"), ("rabbit", "Rabbit")],
    ]),
    ("family", "My Family", "Man:Woman:Boy:Girl", "F15BB5", MY, WHERE, [
        [("mother", "Woman"), ("father", "Man"), ("sister", "Girl"), ("brother", "Boy")],
        [("grandmother", "Old woman"), ("grandfather", "Old man"), ("baby", "Baby", "It is a baby."),
         ("friend", "Child")],
    ]),
    ("body", "My Body", "Eye", "FF8FA3", MY, WHERE, [
        [("eye", "Eye"), ("ear", "Ear"), ("nose", "Nose"), ("mouth", "Mouth")],
        [("hand", "Hand with fingers splayed"), ("foot", "Foot"), ("leg", "Leg"), ("tooth", "Tooth")],
    ]),
    ("food", "Food", "Red apple", "E76F51", None, WHERE, [
        [("apple", "Red apple", "I like apples."), ("banana", "Banana", "I like bananas."),
         ("bread", "Bread", "I like bread."), ("milk", "Glass of milk", "I like milk.")],
        [("egg", "Egg", "I like eggs."), ("rice", "Cooked rice", "I like rice."),
         ("carrot", "Carrot", "I like carrots."), ("cheese", "Cheese wedge", "I like cheese.")],
        [("grapes", "Grapes", "I like grapes."), ("cake", "Shortcake", "I like cake."),
         ("tomato", "Tomato", "I like tomatoes."), ("mango", "Mango", "I like mangoes.")],
    ]),
    ("home", "My Home", "House with garden", "6A994E", THIS_IS_A, WHERE, [
        [("house", "House"), ("door", "Door"), ("bed", "Bed"), ("chair", "Chair")],
        [("window", "Window"), ("clock", "Mantelpiece clock"), ("key", "Key"), ("spoon", "Spoon")],
    ]),
    ("school", "School", "Backpack", "3A86FF", lambda w: f"I have {AN(w)}.", WHERE, [
        [("book", "Orange book"), ("pencil", "Pencil"), ("bag", "Backpack"), ("ruler", "Straight ruler")],
        [("crayon", "Crayon"), ("teacher", "Woman teacher"), ("bell", "Bell", "I hear a bell."),
         ("school", "School", "I like my school.")],
    ]),
    ("clothes", "Clothes", "T-shirt", "00A6A6", lambda w: f"I have {AN(w)}.", WHERE, [
        [("shirt", "T-shirt"), ("dress", "Dress"), ("shoe", "Running shoe"), ("cap", "Billed cap")],
        [("coat", "Coat"), ("sock", "Socks", "I have socks."), ("scarf", "Scarf"), ("glove", "Gloves", "I have gloves.")],
    ]),
    ("go", "Things That Go", "Automobile", "F3722C", lambda w: f"I see {AN(w)}.", WHERE, [
        [("car", "Automobile"), ("bus", "Bus"), ("bike", "Bicycle"), ("train", "Locomotive")],
        [("boat", "Sailboat"), ("plane", "Airplane"), ("truck", "Delivery truck"), ("rocket", "Rocket")],
    ]),
    ("outside", "Outside", "Rainbow", "4CC9F0", lambda w: f"I see the {w}.", WHERE, [
        [("sun", "Sun"), ("moon", "Crescent moon"), ("star", "Star"), ("cloud", "Cloud")],
        [("tree", "Deciduous tree"), ("flower", "Tulip"), ("rain", "Cloud with rain"), ("snow", "Snowflake")],
    ]),
    ("feelings", "Feelings", "Grinning face with smiling eyes", "FFB703", lambda w: f"I am {w}.", lambda w: f"Find the {w} face.", [
        [("happy", "Grinning face with smiling eyes"), ("sad", "Crying face"), ("angry", "Pouting face"), ("sleepy", "Sleeping face")],
        [("hungry", "Face savoring food"), ("scared", "Face screaming in fear"), ("sick", "Face with thermometer"), ("cold", "Cold face")],
    ]),
    ("actions", "I Can", "Person running", "8338EC", lambda w: f"I can {w}.", lambda w: f"Who can {w}?", [
        [("run", "Person running"), ("walk", "Person walking"), ("swim", "Person swimming"), ("sleep", "Person in bed")],
        [("dance", "Woman dancing"), ("climb", "Person climbing"), ("ride", "Person biking"), ("write", "Writing hand")],
    ]),
]

# Avoid a pause near the start of a line: it is where the lead-in is cut off.
# Things Pip says that are not tied to one word.
PHRASES = [
    "I am Pip. Let's learn English!", "Look and listen.", "Now you say it!",
    "Listen and tap.", "Read and tap.", "Make the sentence.", "Yes!", "Great job!",
    "Well done!", "Try again.", "You got a star!", "What letter does it start with?",
    "Spell the word.", "Yes", "No", "Words", "Talking",
    "Now it is your turn.", "Good talking!", "I can not hear you. Try again.",
    "Who is playing today?", "What is your name?", "I heard you! You said it!",
    "So close! Listen to me.", "Now you say it again.", "Good trying!",
    "You finished today! See you tomorrow!",
    "Talk together", "Who will talk with you?", "Now change parts!", "You did it together!",
]
# Letters are spelled the way they sound so the voice never reads "A" as "uh".
LETTER_SOUND = dict(zip("ABCDEFGHIJKLMNOPQRSTUVWXYZ", (
    "Eh,Bee,See,Dee,E,Eff,Gee,Aitch,Eye,Jay,Kay,Ell,Em,En,Oh,Pee,Cue,Are,Ess,Tee,You,Vee,"
    "Double you,Ex,Why,Zee").split(",")))


# How Arabic words sound, in the voice's own sound alphabet. Read as English
# they come out badly wrong. notEnglish in speech_check.dart lists the same words.
ARABIC = dict(
    assalamu="ɐsːɐlˈɑːmuː", alaikum="ɐlˈeɪkʊm", wa="wɐ", assalam="ɐsːɐlˈɑːm", salam="sɐlˈɑːm",
    bismillah="bɪsmɪlˈɑː", alhamdulillah="ɐlhˌʌmdʊlɪlˈɑː", allah="ɐlˈɑː", mashaallah="mɑːʃˌɑːɐlˈɑː",
    inshaallah="ɪnʃˌɑːɐlˈɑː", jazakallah="dʒɐzˌɑːkɐlˈɑː", khair="kˈeɪɹ", eid="ˈiːd", mubarak="mʊbˈɑːɹɐk",
    ramadan="ɹˌʌmɐdˈɑːn")


def sounds(text):
    """The line in sounds when it has Arabic words, else None."""
    parts = re.split(r"\b(" + "|".join(ARABIC) + r")\b", text, flags=re.I)
    if len(parts) == 1:
        return None
    say = lambda t: re.sub(r"\S.*\S|\S", lambda m: _k.tokenizer.phonemize(m[0], "en-us") if re.search(r"\w", m[0]) else m[0], t)
    return "".join(ARABIC[p.lower()] if i % 2 else say(p) for i, p in enumerate(parts))


def slug(text):
    """Must match audioSlug() in lib/features/learn/content.dart."""
    name = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    # Composed pictures have long recipes; a short stable code names the file.
    return name if len(name) <= 90 else f"{name[:40]}_{zlib.crc32(name.encode()):08x}"


def build_content():
    topics, clips = [], {p: p for p in PHRASES}
    for tid, title, cover, color, sentence, ask, lessons in TOPICS:
        letters = tid == "abc"
        clips[title] = "A, B, C." if letters else title + "."
        out = []
        for lesson in lessons:
            words = []
            for word, pic, *extra in lesson:
                if letters:
                    ex = extra[0]
                    line = f"{word} is for {ex}." if word != "X" else "Fox ends with X."
                    w = dict(word=word, example=ex, sentence=line, ask=ask(word))
                    snd = LETTER_SOUND[word]
                    clips[word] = snd + "."
                    clips[line] = line.replace(f"{word} is", f"{snd} is") if word != "X" else "Fox ends with ex."
                    clips[w["ask"]] = f"Find the letter {snd}."
                    clips[ex] = ex + "."
                else:
                    line = extra[0] if extra else sentence(word)
                    w = dict(word=word, sentence=line, ask=ask(word))
                    clips[word] = word + "."
                    clips[line] = line
                    clips[w["ask"]] = w["ask"]
                    for tile in re.findall(r"[A-Za-z']+", line):
                        clips.setdefault(tile, tile + ".")
                w["id"] = f"{tid}_{slug(word)}"
                w["picture"] = slug(pic)
                words.append(w)
            out.append(words)
        topics.append(dict(id=tid, title=title, picture=slug(cover), color=color, letters=letters, lessons=out))
    for tid, title, cover, color, lessons in level2.TOPICS:
        clips[title] = title
        out = []
        for name, steps in lessons:
            done = []
            for st in steps:
                st = {k: v for k, v in st.items() if v is not None}
                if "picture" in st:
                    st["picture"] = slug(st["picture"])
                if "choices" in st:
                    st["choices"] = [{**c, "picture": slug(c["picture"])} if "picture" in c else c for c in st["choices"]]
                if "who" in st:
                    st["who"] = slug(st["who"])
                heard = "cue" if "cue" in st else "ask"
                if "by" in st:
                    clips[f"{st['by']} {st[heard]}"] = st[heard]
                lines = [st.get(k) for k in ("word", "sentence", "text", "then", "tip", *(() if "by" in st else ("ask",)))] + [c["text"] for c in st.get("choices", [])]
                for line in filter(None, lines):
                    clips.setdefault(line, line if line[-1] in ".?!" else line + ".")
                for line in filter(None, (st.get("sentence"), st.get("text"))):
                    for tile in re.findall(r"[A-Za-z']+", line):  # words can be tapped to hear them
                        clips.setdefault(tile, tile + ".")
                done.append(st)
            out.append(dict(title=name or title, steps=done))
        topics.append(dict(id=tid, title=title, picture=slug(cover), color=color, level=2, lessons=out))
    duos = []
    for title, picture, first, second, lines in together.TOGETHER:
        assert len(lines) % 2 == 0, title
        duos.append(dict(title=title, picture=slug(picture), parts=[first, second], lines=lines))
        clips.update((line, line) for line in lines)
    by_file = {}
    for text, say in clips.items():
        by_file.setdefault(slug(text), say)
    by_file["i"], by_file["a"] = "Eye.", "Eh."
    return dict(topics=topics, together=duos), by_file


# ---------------------------------------------------------------- pictures
def emoji_file(root, name):
    listing = subprocess.run(["git", "-C", root, "ls-tree", "-r", "--name-only", "HEAD", f"assets/{name}/"],
                             capture_output=True, text=True, check=True).stdout.splitlines()
    files = [f for f in listing if "/3D/" in f and f.endswith(".png")]
    for want in ("/Medium/", "/Medium-Light/", ""):
        for f in files:
            if want in f:
                return subprocess.run(["git", "-C", root, "show", f"HEAD:{f}"], capture_output=True, check=True).stdout
    raise SystemExit(f"No picture called {name}")


def scene(spec, emoji):
    """A square picture made of a simple background and several emoji."""
    from PIL import Image, ImageDraw
    k, big = 512, 1024
    place, *things = spec.split("|")
    look = dict(grass=("#BDE8FF", "#8FD16A", .66), room=("#FFE9C9", "#E0B27F", .74), night=("#27346B", "#3F6B4F", .74),
                sea=("#BDE8FF", "#3FA7DC", .56), beach=("#BDE8FF", "#F6DDA0", .58), rain=("#A9BFD0", "#7FB36A", .68))
    img = Image.new("RGBA", (big, big))
    if place != "none":
        sky, ground, line = look[place]
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, big, big), fill=sky)
        if place == "room":
            d.rectangle((0, big * line, big, big), fill=ground)
        else:
            d.ellipse((-big * .5, big * line, big * 1.5, big * 2.2), fill=ground)
        if place == "rain":
            for i in range(46):
                x, y = (i * 211) % big, (i * 367) % int(big * .8)
                d.line((x, y, x - 10, y + 44), fill="#E4F1FB", width=6)
        mask = Image.new("L", (big, big))
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), 110, fill=255)
        img.putalpha(mask)
    img = img.resize((k, k), Image.LANCZOS)
    for thing in things:
        name, pos = thing.split("@")
        x, y, size = (float(v) * k / 100 for v in pos.split(","))
        e = emoji(name).resize((int(size), int(size)), Image.LANCZOS)
        img.alpha_composite(e, (max(0, min(k - e.width, int(x - size / 2))), max(0, min(k - e.height, int(y - size / 2)))))
    return img


def build_pictures(root):
    import io
    from PIL import Image, ImageDraw, ImageFilter, ImageFont
    out = OUT / "pictures"
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.webp"):
        old.unlink()
    font = lambda size: ImageFont.truetype(str(ROOT / "google_fonts/Fredoka-Bold.ttf"), size)
    emoji = lambda n: Image.open(io.BytesIO(emoji_file(root, n))).convert("RGBA").resize((256, 256))
    names = {"Parrot", "Star", "Trophy", "Man", *(t[1] for t in together.TOGETHER)}
    for t in TOPICS:
        names.add(t[2])
        names |= {w[1] for lesson in t[6] for w in lesson}
    for t in level2.TOPICS:
        names.add(t[2])
        for _, steps in t[4]:
            for st in steps:
                names |= {p for p in [st.get("picture"), st.get("who"), *(c.get("picture") for c in st.get("choices", []))] if p}
    for name in sorted(names):
        path = out / f"{slug(name)}.webp"
        if name.startswith("number:"):
            n = int(name[7:])
            img = Image.new("RGBA", (256, 256))
            cols = {1: 1, 2: 2, 3: 3, 4: 2}.get(n, 3 if n < 7 else (4 if n < 9 else 5))
            rows = math.ceil(n / cols)
            size = min(236 // cols, 128 // rows)
            apple = emoji("Red apple").resize((size, size), Image.LANCZOS)
            for i in range(n):
                r, c = divmod(i, cols)
                in_row = min(cols, n - r * cols)
                img.alpha_composite(apple, (int(128 - in_row * size / 2 + c * size), int(190 - rows * size / 2 + r * size)))
            ImageDraw.Draw(img).text((128, 60), str(n), font=font(120), fill="#2D6CB5", anchor="mm")
        elif name.startswith("color:"):
            big = Image.new("RGBA", (768, 768))
            d = ImageDraw.Draw(big)
            rgb = tuple(int(name[6:][i:i + 2], 16) for i in (0, 2, 4))
            edge = tuple(int(v * .78) for v in rgb)
            for pad, fill in ((0, edge), (22, rgb)):
                pts = []
                for k in range(360):
                    a = math.radians(k)
                    rad = 300 + 38 * math.sin(5 * a) + 22 * math.sin(3 * a + 1) - pad
                    pts.append((384 + rad * math.cos(a), 384 + rad * math.sin(a)))
                d.polygon(pts, fill=fill + (255,))
            shine = Image.new("RGBA", big.size)
            ImageDraw.Draw(shine).ellipse((210, 190, 380, 290), fill=(255, 255, 255, 110))
            big.alpha_composite(shine.filter(ImageFilter.GaussianBlur(8)))
            img = big.resize((256, 256), Image.LANCZOS)
        elif name.startswith("letter:"):
            img = Image.new("RGBA", (256, 256))
            d = ImageDraw.Draw(img)
            for ch, x, y, c in (("A", 62, 100, "#E53935"), ("B", 188, 100, "#1E88E5"), ("C", 126, 190, "#43A047")):
                d.text((x, y), ch, font=font(130), fill=c, anchor="mm", stroke_width=6, stroke_fill="white")
        elif name.startswith("scene:"):
            img = scene(name[6:], emoji)
        elif ":" in name:
            img = Image.new("RGBA", (256, 256))
            for part, (x, y) in zip(name.split(":"), ((0, 0), (116, 0), (20, 116), (112, 116))):
                img.alpha_composite(emoji(part).resize((140, 140), Image.LANCZOS), (x, y))
        else:
            img = emoji(name)
        img.save(path, "WEBP", quality=88)
    print(len(names), "pictures")


# ------------------------------------------------------------------- voice
_k = None


def _load(model, voices):
    global _k
    import onnxruntime as rt
    from kokoro_onnx import Kokoro
    opts = rt.SessionOptions()
    opts.intra_op_num_threads = 1
    _k = Kokoro.from_session(rt.InferenceSession(model, opts, providers=["CPUExecutionProvider"]), voices)


def _end_of_first_pause(samples, rate):
    import numpy as np
    step = rate // 100
    level = [np.abs(samples[i:i + step]).max() for i in range(0, len(samples), step)]
    quiet = 0
    for i, v in enumerate(level[:120]):  # later pauses belong to the line itself
        if i > 25 and v < 0.02:
            quiet += 1
        elif quiet >= 7:
            return max(0, i - 6) * step
        else:
            quiet = 0
    return None


def _record(item):
    import numpy as np
    import soundfile as sf
    name, say = item
    who = name.split("_")[0]
    voice, speed = (PEOPLE[who], 0.85) if who in PEOPLE and len(say.split()) > 1 else (VOICE, SPEED)
    # The voice adds a stray "uh" at the very start of a recording, which turns
    # "ball" into "a ball". So it says "Listen." first and that part is cut off.
    # Not every lead-in leaves a clear pause before every word, so try a few.
    for lead_in in ("Listen.", "Okay.", "Ready?", "Hello.", "Good.", "Yes.", "Look.", "Stop.", "Hello!", "Next.", "Now, listen.", "Good boy.", "One."):
        line = f"{lead_in} {say[0].upper()}{say[1:]}"
        as_sounds = sounds(line)
        samples, rate = _k.create(as_sounds or line, voice=voice, speed=speed, lang="en-us", is_phonemes=bool(as_sounds))
        cut = _end_of_first_pause(samples, rate)
        if cut:
            break
    else:
        return say  # reported at the end; reword the line
    samples = samples[cut:]
    loud = np.where(np.abs(samples) > 0.01)[0]
    samples = samples[max(0, loud[0] - rate // 20): loud[-1] + rate // 8]
    samples = samples * (0.85 / np.abs(samples).max())
    fade = np.linspace(0, 1, rate // 100)
    samples[:len(fade)] *= fade
    samples[-len(fade):] *= fade[::-1]
    samples = np.concatenate([np.zeros(rate // 25), samples, np.zeros(rate // 12)])
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        sf.write(f.name, samples, rate)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", f.name, "-ac", "1", "-b:a", "48k",
                        str(OUT / "voice" / f"{name}.mp3")], check=True)


def build_effects():
    import numpy as np
    import soundfile as sf
    rate = 44100
    def notes(seq, name):
        total = np.zeros(int(rate * (max(s for s, _, _ in seq) + .7)))
        for start, freq, vol in seq:
            t = np.arange(int(rate * .6)) / rate
            tone = (np.sin(2 * np.pi * freq * t) + .25 * np.sin(4 * np.pi * freq * t)) * np.exp(-7 * t) * vol
            tone[:200] *= np.linspace(0, 1, 200)
            i = int(start * rate)
            total[i:i + len(tone)] += tone
        with tempfile.NamedTemporaryFile(suffix=".wav") as f:
            sf.write(f.name, total * .5, rate)
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", f.name, "-ac", "1", "-b:a", "64k",
                            str(OUT / "effects" / f"{name}.mp3")], check=True)
    (OUT / "effects").mkdir(exist_ok=True)
    notes([(0, 784, .7), (.1, 1175, .7)], "correct")
    notes([(0, 330, .5), (.14, 262, .5)], "try_again")
    notes([(0, 523, .6), (.13, 659, .6), (.26, 784, .6), (.4, 1047, .8), (.4, 1319, .4)], "star")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--emoji")
    ap.add_argument("--kokoro")
    ap.add_argument("--voices")
    ap.add_argument("--jobs", type=int, default=3)
    a = ap.parse_args()
    content, clips = build_content()
    (OUT / "voice").mkdir(parents=True, exist_ok=True)
    (OUT / "content.json").write_text(json.dumps(content, indent=1) + "\n")
    if a.emoji:
        build_pictures(a.emoji)
    if a.kokoro:
        build_effects()
        todo = [(n, s) for n, s in clips.items() if not (OUT / "voice" / f"{n}.mp3").exists()]
        print(len(clips), "clips,", len(todo), "to record")
        with ProcessPoolExecutor(a.jobs, initializer=_load, initargs=(a.kokoro, a.voices)) as ex:
            failed = [say for say in ex.map(_record, todo, chunksize=4) if say]
        if failed:
            print("No clean recording, please reword:", *failed, sep="\n  ")
    for old in (OUT / "voice").glob("*.mp3"):
        if old.stem not in clips:
            old.unlink()


if __name__ == "__main__":
    main()
