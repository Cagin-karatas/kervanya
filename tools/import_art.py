#!/usr/bin/env python3
"""AI ile üretilmiş görselleri oyuna hazırlar.

Kullanım: python3 tools/import_art.py <gelen_klasör>   (ör. assets/incoming)

- Macenta (#FF00FF) arka planı saydam yapar; macentaya karışmış kenar ve gölge
  piksellerini temizler (gölge siyah yarı saydam olur).
- Boş kenarları kırpar, oyunun ihtiyacı olan boyuta küçültür.
- Yol ve nehir için "yarım şerit + orta disk" parçaları üretir: oyun bunları
  döndürerek düz, köşe, kavşak ve nehrin her şeklini tutarlı çizer.
Çıktı: assets/art/...  (Godot bu PNG'leri doğrudan yükler)
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw

SRC = sys.argv[1] if len(sys.argv) > 1 else "assets/incoming"
OUT = "assets/art"


def load(name):
    return Image.open(os.path.join(SRC, name)).convert("RGB")


def key(im):
    """Macenta arka planı saydamlaştırır. Dönen görüntü RGBA."""
    a = np.asarray(im).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    k = np.clip(np.minimum(r, b) - g, 0, 255)          # macenta gücü
    alpha = 1.0 - np.clip((k - 45.0) / (215.0 - 45.0), 0, 1)
    # Macenta katkısını renkten çıkar (kenar ve gölge pembeliği gider)
    r2 = np.clip(r - k, 0, 255)
    b2 = np.clip(b - k, 0, 255)
    out = np.dstack([r2, g, b2, alpha * 255]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def trim(im, pad=4):
    bbox = im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if bbox is None:
        return im
    x0, y0, x1, y1 = bbox
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
    x1, y1 = min(im.width, x1 + pad), min(im.height, y1 + pad)
    return im.crop((x0, y0, x1, y1))


def fit(im, size):
    """En uzun kenarı size olacak şekilde küçültür (büyütmez)."""
    s = min(1.0, size / max(im.width, im.height))
    if s < 1.0:
        im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
    return im


def save(im, rel):
    path = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, optimize=True)
    print(f"{rel:38s} {im.size[0]}x{im.size[1]}")


def sprite(name, rel, size, do_trim=True):
    im = key(load(name))
    if do_trim:
        im = trim(im)
    save(fit(im, size), rel)


def strip_parts(name, prefix, size=256):
    """Dikey şerit karosundan üst yarım şerit ve orta disk üretir."""
    im = key(load(name))
    w, h = im.size
    half = im.crop((0, 0, w, h // 2))
    a = np.asarray(im.getchannel("A")) > 128
    cols = np.where(a[h // 2])[0]
    radius = (cols.max() - cols.min()) / 2.0 if len(cols) else w * 0.15
    cx = (cols.max() + cols.min()) / 2.0 if len(cols) else w / 2.0
    # Orta disk: şeridin ortasındaki dolgu (kenar çizgisi hariç)
    inner = radius * 0.92
    box = (int(cx - radius), int(h / 2 - radius), int(cx + radius), int(h / 2 + radius))
    disk = im.crop(box)
    mask = Image.new("L", disk.size, 0)
    ImageDraw.Draw(mask).ellipse((radius - inner, radius - inner, radius + inner, radius + inner), fill=255)
    da = Image.fromarray(np.minimum(np.asarray(disk.getchannel("A")), np.asarray(mask)))
    disk.putalpha(da)
    s = size / w
    save(half.resize((size, size // 2), Image.LANCZOS), f"tiles/{prefix}_half.png")
    save(disk.resize((max(1, round(disk.width * s)), max(1, round(disk.height * s))), Image.LANCZOS),
         f"tiles/{prefix}_center.png")
    print(f"   {prefix}: şerit genişliği = {2 * radius / w:.2f} × kare")


def main():
    # Tahta
    save(load("tile_ground.png").resize((256, 256), Image.LANCZOS).convert("RGBA"), "tiles/ground.png")
    sprite("tile_rock.png", "tiles/rock.png", 256, do_trim=False)
    save(trim(key(load("tile_ground_alt.png")), pad=0).resize((256, 256), Image.LANCZOS), "tiles/dune.png")
    strip_parts("road_straight.png", "road")
    strip_parts("water_straight.png", "water")
    save(fit(key(load("bridge.png")), 256), "tiles/bridge.png")
    for n in ["village", "market", "city"]:
        sprite(f"hub_{n}.png", f"hubs/{n}.png", 256)
    # Kervan ve yolculuk
    sprite("caravan_topdown.png", "caravan/topdown.png", 256)
    sprite("camel_side.png", "caravan/camel_side.png", 512)
    sprite("merchant.png", "caravan/merchant.png", 512)
    for n in ["rock", "cactus", "sandstorm"]:
        sprite(f"obstacle_{n}.png", f"journey/obstacle_{n}.png", 256)
    sprite("pickup_coin.png", "journey/coin.png", 128)
    sprite("pickup_rare.png", "journey/rare.png", 128)
    # Kasaba
    for b in ["kervansaray", "pazar", "kuyu"]:
        for lv in range(4):
            sprite(f"{b}_{lv}.png", f"town/{b}_{lv}.png", 512)
    # Arayüz
    for n in ["star_full", "star_empty", "gold", "goods", "settings", "back", "undo", "restart", "lock", "ad"]:
        sprite(f"icon_{n}.png", f"ui/{n}.png", 128)
    sprite("ui_button.png", "ui/button.png", 360)
    sprite("ui_button_secondary.png", "ui/button_secondary.png", 360)
    sprite("ui_panel.png", "ui/panel.png", 512)
    sprite("logo_mark.png", "ui/logo.png", 512)
    # Uygulama ikonu (saydamlıksız kalmalı)
    icon = load("app_icon.png").resize((1024, 1024), Image.LANCZOS)
    icon.save("assets/icons/app_icon_1024.png", optimize=True)
    print("assets/icons/app_icon_1024.png       1024x1024 (RGB)")


if __name__ == "__main__":
    main()
