# Store listing images

Images for the Google Play listing, made from the app's own brand assets
(`assets/icon/app_icon.png`, `assets/logo/app_logo.svg`, `assets/logo/title_logo.svg`,
the Kuramubon font, and Noto Sans KR/SC Black subsets for Korean and Chinese).

| File                           | Play Console field                     | Size                  |
| ------------------------------ | -------------------------------------- | --------------------- |
| `play-icon-512.png`            | App icon                               | 512×512, 32-bit PNG   |
| `feature-graphic/<locale>.png` | Feature graphic (per store language)   | 1024×500              |
| `screenshots/<locale>/*.png`   | Phone screenshots (per store language) | 1080×1920, 24-bit PNG |

Taglines: ja-JP「描いて、動かす。」, en-US "Draw it. Bring it to life.", fr-FR
"Dessinez. Animez.", es-ES "Dibuja. Dale vida.", ko-KR「그리다, 움직이다.」, zh-CN
「画出来，动起来。」, zh-TW「畫出來，動起來。」.

The phone screenshots are candidates made from the current app's own screens in its default
colours (`tool/store_screenshots/`, dev_branch 0aecff2): onion skin on the canvas, the layer
panel, the timeline, the save tree, export and the project list, with the website's five-frame
bouncing ball as the work and no banner ad (a premium member's screens). The premium plans
screen is not included: its prices come from Google Play on a device. Screenshots of richer
artwork captured on a device can replace them; tablet screenshots are still to be made.
