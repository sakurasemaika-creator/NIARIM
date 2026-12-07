# Store listing images and video

Images and the promo video for the Google Play listing, in the seven store languages. Every
screen in them is the app's own screen, captured from the current build with a sample work (a
windmill on a hill, eight frames in three layers, no characters) and no banner ad (a premium
member's screens). Headlines are set in the app's heading fonts (Kuramubon; Noto Sans KR/SC/TC
Black for Korean and Chinese) and the body font (Hakkou Mincho; Noto Serif KR/SC).

| Folder / file                  | Play Console field                          | Size                    |
| ------------------------------ | ------------------------------------------- | ----------------------- |
| `play-icon-512.png`            | App icon                                    | 512×512, 32-bit PNG     |
| `feature-graphic/<locale>.png` | Feature graphic                             | 1024×500, 24-bit PNG    |
| `phone/<locale>/*.png`         | Phone screenshots (8)                       | 1080×1920, 24-bit PNG   |
| `tablet-7/<locale>/*.png`      | 7-inch tablet screenshots (8)               | 1440×2560, 24-bit PNG   |
| `tablet-10/<locale>/*.png`     | 10-inch tablet screenshots (6)              | 2560×1440, 24-bit PNG   |
| `chromebook/<locale>/*.png`    | Chromebook screenshots (6)                  | 2560×1440, 24-bit PNG   |
| `promo-video/<locale>.mp4`     | Video (uploaded to YouTube, URL in Console) | 1920×1080, 30 fps, 26 s |

Locales: ja-JP, en-US, es-ES, fr-FR, ko-KR, zh-CN, zh-TW. Every image is a 24-bit PNG, 16:9 or
9:16, each side 1080–7680 px and under 8 MB, with 4 to 8 screenshots per device type, as
Google Play asks for screenshots it can feature (Play Console Help, "Add preview assets to
showcase your app"). Android TV, Wear OS, Android Automotive and Android XR take images only
from apps built for them, and NIARIM is not.

What each device type shows:

- **Phone and 7-inch tablet** (portrait, the phone layout): onion skin on the canvas, the
  timeline, layers, brushes, colours, the save tree, export and the project list.
- **10-inch tablet** (landscape, with a pen) and **Chromebook** (with a mouse): the PC workspace
  with docked panels on the canvas, onion skin, the timeline, the save tree, export and the
  project list.
- **Feature graphic**: the app icon, the app's name and the tagline beside the sample work by day
  and by night. When the listing has a video, Google Play puts a play button in the middle of the
  feature graphic, so nothing important sits there.
- **Promo video** (no sound): title, drawing the lines, colours and shading, frame by frame with
  onion skin, the animation playing, the timeline, export, title. Upload each language's file to
  YouTube (public or unlisted, ads off, not age-restricted) and put the URL in that
  language's listing.

Taglines: ja-JP「描いて、動かす。」, en-US "Draw it. Bring it to life.", fr-FR "Dessinez. Animez.",
es-ES "Dibuja. Dale vida.", ko-KR「그리다, 움직이다.」, zh-CN「画出来，动起来。」,
zh-TW「畫出來，動起來。」. The headlines of every image are in `tool/store_listing/captions.json`.

The premium plans screen is not included: its prices come from Google Play on a device.

## Making them again

The tools are in `tool/store_listing/` (Python with Pillow, Node with Playwright, Flutter,
ffmpeg):

```bash
# 1. The sample work: SVG layers, then PNG
python3 tool/store_listing/art.py build/store-art
node tool/store_listing/render_svg.cjs build/store-art

# 2. The app's screens, one run per device type and language
#    (CAP_SET: phone, tablet7, tablet10, chromebook, video;
#     CAP_LANG: ja, en, es, fr, ko, zh, zh_Hant)
CAP_SET=phone CAP_LANG=ja ART_DIR=build/store-art CAP_OUT=build/store-cap/phone/ja \
  flutter test tool/store_listing/store_capture_test.dart

# 3. Lay out the images and the video stills (Noto Sans KR/SC/TC Black from @fontsource:
#    npm install @fontsource/noto-sans-kr @fontsource/noto-sans-sc @fontsource/noto-sans-tc)
FONTSOURCE_DIR=<folder>/node_modules/@fontsource \
  node tool/store_listing/compose.cjs build/store-cap build/store-art build/store-out

# 4. 24-bit PNGs, then one video per language
python3 tool/store_listing/promo_video.py flatten build/store-out
python3 tool/store_listing/promo_video.py video build/store-out/video-stills/ja build/store-out/promo-video/ja-JP.mp4
```

Headlines break only between phrases: Japanese with the browser's phrase breaking, the other
languages at spaces with balanced lines, and a no-break space in `captions.json` where two words
must stay together. Check every headline after changing a caption.
