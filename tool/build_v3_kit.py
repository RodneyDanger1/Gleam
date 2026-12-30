import collections
import io
import math
import os
import subprocess
from urllib.parse import quote
from PIL import Image, ImageDraw, ImageFilter

ARTIFACT_DIR = (
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/"
    "49be3965-1b14-45da-a494-710373a11973"
)
ROOT = "/home/antigravity/prism_cascade"
SHADERS_DIR = f"{ROOT}/shaders"
OUT_BOARD = f"{ROOT}/assets/ui/board"
OUT_AVATARS = f"{ROOT}/assets/ui/avatars"
OUT_BACKDROPS = f"{ROOT}/assets/backdrops"
OUT_PARTICLES = f"{ROOT}/assets/ui/kenney/particles"
OUT_MEDALS = f"{ROOT}/assets/ui/kenney/medals"
OUT_RUNES = f"{ROOT}/assets/ui/kenney/runes"
OUT_SCIFI = f"{ROOT}/assets/ui/kenney/scifi"


def gh_download_raw(repo: str, repo_path: str) -> bytes:
    encoded = "/".join(quote(part, safe="") for part in repo_path.split("/"))
    url = f"repos/{repo}/contents/{encoded}"
    res = subprocess.run(
        ["gh", "api", url, "-H", "Accept: application/vnd.github.raw"],
        check=True,
        capture_output=True,
    )
    return res.stdout


def extract_quadrant_rgba(
    img: Image.Image,
    row: int,
    col: int,
    target_size: int,
    pad_frac: float = 0.04,
    bg_tol_low: float = 22.0,
    bg_tol_high: float = 46.0,
) -> Image.Image:
    w, h = img.size
    hw, hh = w // 2, h // 2
    crop = img.crop((col * hw, row * hh, (col + 1) * hw, (row + 1) * hh)).convert("RGBA")
    cw, ch = crop.size
    px = crop.load()

    samples = []
    for x in range(cw):
        for y in (0, 1, ch - 2, ch - 1):
            r, g, b, _ = px[x, y]
            samples.append((r, g, b))
    for y in range(ch):
        for x in (0, 1, cw - 2, cw - 1):
            r, g, b, _ = px[x, y]
            samples.append((r, g, b))
    bg_r = sum(s[0] for s in samples) / len(samples)
    bg_g = sum(s[1] for s in samples) / len(samples)
    bg_b = sum(s[2] for s in samples) / len(samples)

    def dist(r: int, g: int, b: int) -> float:
        return math.sqrt((r - bg_r) ** 2 + (g - bg_g) ** 2 + (b - bg_b) ** 2)

    visited = bytearray(cw * ch)
    alpha_map = [255] * (cw * ch)
    q = collections.deque()

    for x in range(cw):
        for y in (0, ch - 1):
            idx = y * cw + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if dist(r, g, b) <= bg_tol_high:
                    visited[idx] = 1
                    q.append((x, y))
    for y in range(ch):
        for x in (0, cw - 1):
            idx = y * cw + x
            if not visited[idx]:
                r, g, b, _ = px[x, y]
                if dist(r, g, b) <= bg_tol_high:
                    visited[idx] = 1
                    q.append((x, y))

    while q:
        x, y = q.popleft()
        idx = y * cw + x
        r, g, b, _ = px[x, y]
        d = dist(r, g, b)
        if d <= bg_tol_low:
            alpha_map[idx] = 0
        else:
            t = (d - bg_tol_low) / (bg_tol_high - bg_tol_low)
            alpha_map[idx] = max(0, min(255, int(t * 255)))

        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < cw and 0 <= ny < ch:
                nidx = ny * cw + nx
                if not visited[nidx]:
                    nr, ng, nb, _ = px[nx, ny]
                    if dist(nr, ng, nb) <= bg_tol_high:
                        visited[nidx] = 1
                        q.append((nx, ny))

    min_x, min_y, max_x, max_y = cw, ch, -1, -1
    for y in range(ch):
        row_off = y * cw
        for x in range(cw):
            a = alpha_map[row_off + x]
            r, g, b, _ = px[x, y]
            if a == 0:
                px[x, y] = (0, 0, 0, 0)
            else:
                if a < 255:
                    px[x, y] = (r, g, b, a)
                if a >= 40:
                    min_x = min(min_x, x)
                    min_y = min(min_y, y)
                    max_x = max(max_x, x)
                    max_y = max(max_y, y)

    if max_x <= min_x or max_y <= min_y:
        return crop.resize((target_size, target_size), Image.Resampling.LANCZOS)

    trimmed = crop.crop((min_x, min_y, max_x + 1, max_y + 1))
    tw, th = trimmed.size
    inner_box = int(target_size * (1.0 - 2.0 * pad_frac))
    scale = min(inner_box / tw, inner_box / th)
    nw = max(1, int(round(tw * scale)))
    nh = max(1, int(round(th * scale)))
    resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    ox = (target_size - nw) // 2
    oy = (target_size - nh) // 2
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def extract_avatar_portrait(img: Image.Image, row: int, col: int, size: int = 256) -> Image.Image:
    w, h = img.size
    hw, hh = w // 2, h // 2
    margin = int(min(hw, hh) * 0.04)
    crop = img.crop(
        (col * hw + margin, row * hh + margin, (col + 1) * hw - margin, (row + 1) * hh - margin)
    ).convert("RGBA")
    crop = crop.resize((size, size), Image.Resampling.LANCZOS)

    # Crisp circular badge vignette alpha mask so avatars embed into League Medals seamlessly
    mask = Image.new("L", (size, size), 0)
    draw = ImageDraw.Draw(mask)
    inset = int(size * 0.04)
    draw.ellipse((inset, inset, size - inset, size - inset), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(radius=1.4))
    crop.putalpha(mask)
    return crop


def sync_shaders() -> None:
    os.makedirs(SHADERS_DIR, exist_ok=True)
    files = [
        "shimmer.frag",
        "gradient_border.frag",
        "fire.frag",
        "snow.frag",
        "aurora.frag",
        "mesh_gradient.frag",
        "water.frag",
        "glow_orb.frag",
    ]
    for f in files:
        raw = gh_download_raw("erykkruk/flutter_shaders_ui", f"shaders/{f}")
        dest = f"{SHADERS_DIR}/{f}"
        with open(dest, "wb") as fp:
            fp.write(raw)
        print(f"Downloaded MIT shader shaders/{f} ({len(raw)}B)")


def sync_kenney_v3_packs() -> None:
    os.makedirs(OUT_PARTICLES, exist_ok=True)
    os.makedirs(OUT_MEDALS, exist_ok=True)
    os.makedirs(OUT_RUNES, exist_ok=True)
    os.makedirs(OUT_SCIFI, exist_ok=True)

    particle_files = [
        "flare_01.png",
        "star_04.png",
        "star_08.png",
        "magic_02.png",
        "magic_04.png",
        "spark_03.png",
        "spark_06.png",
        "trace_01.png",
        "smoke_04.png",
        "circle_05.png",
        "light_01.png",
    ]
    for pf in particle_files:
        raw = gh_download_raw(
            "shorepine/kenney", f"2d/Particle Pack/PNG (Transparent)/{pf}"
        )
        im = Image.open(io.BytesIO(raw)).convert("RGBA")
        im.resize((128, 128), Image.Resampling.LANCZOS).save(
            f"{OUT_PARTICLES}/{pf}", optimize=True
        )
        print(f"Synced CC0 particle {pf}")

    for i in range(1, 10):
        mf = f"shaded_medal{i}.png"
        raw = gh_download_raw("shorepine/kenney", f"2d/Medals/{mf}")
        im = Image.open(io.BytesIO(raw)).convert("RGBA")
        im.resize((96, 96), Image.Resampling.LANCZOS).save(
            f"{OUT_MEDALS}/{mf}", optimize=True
        )
    print("Synced CC0 medals shaded_medal1..9")

    for i in range(1, 7):
        rf = f"runeBlue_slabOutline_00{i}.png"
        raw = gh_download_raw(
            "shorepine/kenney", f"2d/Rune Pack/Blue/Slab (outline)/{rf}"
        )
        im = Image.open(io.BytesIO(raw)).convert("RGBA")
        im.resize((96, 96), Image.Resampling.LANCZOS).save(
            f"{OUT_RUNES}/{rf}", optimize=True
        )
    print("Synced CC0 runes 001..006")

    scifi_map = {
        "panel_glass_notches.png": "ui/UI Pack - Sci-fi/Extra/Double/panel_glass_notches.png",
        "crosshair_a.png": "ui/UI Pack - Sci-fi/Extra/Double/crosshair_a.png",
        "cursor_hand.png": "ui/UI Pack - Sci-fi/Blue/cursor_hand.png",
    }
    for name, src in scifi_map.items():
        # Double-check fallback if cursor_hand isn't in Blue subfolder
        try:
            raw = gh_download_raw("shorepine/kenney", src)
        except subprocess.CalledProcessError:
            raw = gh_download_raw(
                "shorepine/kenney", "ui/UI Pack - Sci-fi/Extra/Double/cursor_a.png"
            )
        with open(f"{OUT_SCIFI}/{name}", "wb") as fp:
            fp.write(raw)
        print(f"Synced CC0 scifi/{name}")


def extract_custom_v3_art() -> None:
    os.makedirs(OUT_BOARD, exist_ok=True)
    os.makedirs(OUT_AVATARS, exist_ok=True)
    os.makedirs(OUT_BACKDROPS, exist_ok=True)

    pawns = Image.open(f"{ARTIFACT_DIR}/pawns_v3_sheet_1798413953326.jpg")
    pawn_targets = [
        (0, 0, "pawn_scarab.png"),
        (0, 1, "pawn_owl.png"),
        (1, 0, "pawn_drone.png"),
        (1, 1, "pawn_crown.png"),
    ]
    for r, c, fname in pawn_targets:
        out = extract_quadrant_rgba(pawns, r, c, target_size=256, pad_frac=0.05)
        out.save(f"{OUT_BOARD}/{fname}", optimize=True)
        print(f"Extracted {fname} (corner_a={out.getpixel((0, 0))[3]})")

    av_a = Image.open(f"{ARTIFACT_DIR}/avatars_v3_sheet_1798413954455.jpg")
    av_b = Image.open(f"{ARTIFACT_DIR}/avatars_v3_b_sheet_1798413974591.jpg")
    for idx, (sheet, r, c) in enumerate([
        (av_a, 0, 0),
        (av_a, 0, 1),
        (av_a, 1, 0),
        (av_a, 1, 1),
        (av_b, 0, 0),
        (av_b, 0, 1),
        (av_b, 1, 0),
        (av_b, 1, 1),
    ]):
        out = extract_avatar_portrait(sheet, r, c, size=256)
        out.save(f"{OUT_AVATARS}/avatar_{idx}.png", optimize=True)
        print(f"Extracted avatar_{idx}.png")

    backdrops = [
        ("sanctuary_jade_temple_1798413953696.jpg", "ruins_jade_temple.jpg"),
        ("sanctuary_solar_sands_1798413955144.jpg", "ruins_solar_sands.jpg"),
    ]
    for src_name, dst_name in backdrops:
        im = Image.open(f"{ARTIFACT_DIR}/{src_name}").convert("RGB")
        im = im.resize((1280, 720), Image.Resampling.LANCZOS)
        im.save(f"{OUT_BACKDROPS}/{dst_name}", quality=86, optimize=True)
        print(f"Saved backdrop {dst_name}")


def main() -> None:
    sync_shaders()
    sync_kenney_v3_packs()
    extract_custom_v3_art()


if __name__ == "__main__":
    main()
