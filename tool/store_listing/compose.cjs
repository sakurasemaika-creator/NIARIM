// Lays out the Google Play listing images from the app's own screens.
//
//   node tool/store_listing/compose.cjs <capture-dir> <art-dir> <out-dir> [lang ...]
//
// <capture-dir> holds `<set>/<lang>` from store_capture_test.dart (sets
// phone, tablet7, tablet10, chromebook, video), <art-dir> the rendered art
// of art.py. Writes, for each language, one folder per Google Play device
// type:
//   phone/<locale>/NN_<id>.png        1080×1920
//   tablet-7/<locale>/NN_<id>.png     1440×2560, a 7-inch tablet in portrait
//   tablet-10/<locale>/NN_<id>.png    2560×1440, a 10-inch tablet in landscape
//   chromebook/<locale>/NN_<id>.png   2560×1440, a Chromebook
//   feature-graphic/<locale>.png      1024×500
//   video-stills/<lang>/*.png         the stills promo_video.py puts together
// The PNGs keep an alpha channel; promo_video.py flatten makes them 24-bit.
//
// Headlines break between phrases: Japanese with the browser's phrase
// breaking, the others at spaces and punctuation, every line balanced; a
// `|` in a caption marks one more place a line may break.
//
// Korean and Chinese headings use Noto Sans KR/SC/TC Black from @fontsource
// (`npm install @fontsource/noto-sans-kr @fontsource/noto-sans-sc
// @fontsource/noto-sans-tc` in a folder, given as FONTSOURCE_DIR); the
// app's own subsets do not carry every letter of the captions.

const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "../..");
const [captureDir, artDir, outDir, ...only] = process.argv.slice(2);
if (!captureDir || !artDir || !outDir) {
  console.error(
    "usage: compose.cjs <capture-dir> <art-dir> <out-dir> [lang ...]",
  );
  process.exit(2);
}
const fontsource = process.env.FONTSOURCE_DIR;
if (!fontsource) {
  console.error("FONTSOURCE_DIR: the node_modules/@fontsource folder");
  process.exit(2);
}

const captions = JSON.parse(
  fs.readFileSync(path.join(__dirname, "captions.json"), "utf8"),
);
const LOCALES = {
  ja: "ja-JP",
  en: "en-US",
  es: "es-ES",
  fr: "fr-FR",
  ko: "ko-KR",
  zh: "zh-CN",
  zh_Hant: "zh-TW",
};
const langs = only.length ? only : Object.keys(LOCALES);

const url = (p) => "file://" + path.resolve(p);
const font = (name) => url(path.join(root, "assets/fonts", name));
const HEAD = {
  ja: "Kuramubon",
  en: "Kuramubon",
  es: "Kuramubon",
  fr: "Kuramubon",
  ko: "'Noto Sans KR'",
  zh: "'Noto Sans SC'",
  zh_Hant: "'Noto Sans TC'",
};
const BODY = {
  ja: "Hakkou",
  en: "Hakkou",
  es: "Hakkou",
  fr: "Hakkou",
  ko: "SerifKR",
  zh: "SerifSC",
  zh_Hant: "SerifSC",
};
const HTML_LANG = {
  ja: "ja",
  en: "en",
  es: "es",
  fr: "fr",
  ko: "ko",
  zh: "zh-Hans",
  zh_Hant: "zh-Hant",
};

const INK = "#3A3047";
const SUB = "#6E5C6B";
const ACCENT = "#FF5C7A";
const SKY = "#CDE8F6";

const titleLogo = (color) =>
  "data:image/svg+xml;base64," +
  Buffer.from(
    fs
      .readFileSync(path.join(root, "assets/logo/title_logo.svg"), "utf8")
      .replaceAll("#4A4636", color),
  ).toString("base64");
const icon = url(path.join(root, "assets/icon/app_icon.png"));

function page(lang, width, height, css, body) {
  return `<!doctype html><html lang="${HTML_LANG[lang]}"><head><meta charset="utf-8">
<link rel="stylesheet" href="${url(path.join(fontsource, "noto-sans-kr/900.css"))}">
<link rel="stylesheet" href="${url(path.join(fontsource, "noto-sans-sc/900.css"))}">
<link rel="stylesheet" href="${url(path.join(fontsource, "noto-sans-tc/900.css"))}">
<style>
@font-face{font-family:Kuramubon;src:url(${font("Kuramubon.otf")})}
@font-face{font-family:Hakkou;src:url(${font("HakkouMincho.ttf")})}
@font-face{font-family:SerifSC;src:url(${font("NotoSerifSCSubset.ttf")})}
@font-face{font-family:SerifKR;src:url(${font("NotoSerifKRSubset.ttf")})}
*{box-sizing:border-box}
html,body{margin:0;width:${width}px;height:${height}px;overflow:hidden}
body{position:relative;background:#FFF6F3}
h1,p{margin:0}
h1{font-family:${HEAD[lang]};font-weight:${HEAD[lang] === "Kuramubon" ? 400 : 900};color:${INK};line-break:strict;word-break:keep-all;overflow-wrap:anywhere}
p{font-family:${BODY[lang]};color:${SUB};line-break:strict;word-break:keep-all;overflow-wrap:anywhere}
h1,p{text-wrap:balance}
:lang(ja) h1,:lang(ja) p{word-break:auto-phrase}
.bg{position:absolute;inset:0;overflow:hidden}
.bg i{position:absolute;border-radius:50%;background:rgba(255,255,255,.55)}
.bar{width:64px;height:10px;border-radius:5px;background:${ACCENT}}
.device{position:absolute;background:#2E2735;box-shadow:0 30px 70px rgba(58,48,71,.28),0 6px 18px rgba(58,48,71,.18)}
.device img{display:block;width:100%;height:100%;object-fit:cover}
${css}
</style></head><body>${body}
<script>
// Shrinks each [data-fit] element's text until it fits its box.
window.fitText = () => {
  for (const el of document.querySelectorAll('[data-fit]')) {
    let size = parseFloat(getComputedStyle(el).fontSize);
    const min = parseFloat(el.dataset.min || 20);
    const maxH = parseFloat(el.dataset.fit);
    while ((el.scrollHeight > maxH || el.scrollWidth > el.clientWidth) && size > min) {
      size -= 2;
      el.style.fontSize = size + 'px';
    }
  }
};
</script></body></html>`;
}

const esc = (s) =>
  s
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replaceAll("|", "<wbr>");

// Kuramubon gives its accented letters wider side bearings than the plain
// letters (è sits 0.04em further from its neighbours than e), so a word like
// "arrière" reads as two. Pull each accented letter back to the plain
// letter's spacing, in em, as measured from the font's outlines.
const KURAMUBON_ACCENTS = {
  á: [-0.028, -0.027],
  à: [-0.029, -0.028],
  â: [-0.029, -0.027],
  é: [-0.039, -0.023],
  è: [-0.04, -0.023],
  ê: [-0.039, -0.023],
  ë: [-0.039, -0.023],
  ó: [-0.041, -0.04],
  ô: [-0.041, -0.04],
  ú: [-0.028, -0.019],
  ù: [-0.027, -0.018],
  û: [-0.027, -0.019],
  ñ: [-0.017, -0.018],
  ç: [-0.023, -0.025],
};
const heading = (lang, s) =>
  HEAD[lang] === "Kuramubon"
    ? esc(s).replace(/[áàâéèêëóôúùûñç]/g, (c) => {
        const [l, r] = KURAMUBON_ACCENTS[c];
        return `<span style="margin:0 ${r}em 0 ${l}em">${c}</span>`;
      })
    : esc(s);

// The devices, in output pixels. `screen` is the app's screen inside the
// frame; its shape is the captured window's.
const DEVICES = {
  phone: {
    width: 1080,
    height: 1920,
    head: { top: 96, height: 330, side: 70, size: 88, hero: 104, sub: 44 },
    frame: {
      left: 132,
      top: 470,
      width: 816,
      height: 1424,
      pad: 18,
      radius: 72,
      inner: 54,
    },
  },
  tablet7: {
    width: 1440,
    height: 2560,
    head: { top: 120, height: 430, side: 110, size: 112, hero: 132, sub: 56 },
    frame: {
      left: 144,
      top: 640,
      width: 1152,
      height: 1800,
      pad: 36,
      radius: 64,
      inner: 28,
    },
  },
  tablet10: {
    width: 2560,
    height: 1440,
    head: {
      top: 56,
      height: 196,
      side: 200,
      size: 88,
      hero: 100,
      sub: 44,
      line: true,
    },
    frame: {
      left: 432,
      top: 284,
      width: 1696,
      height: 1090,
      pad: 40,
      radius: 54,
      inner: 20,
    },
  },
  chromebook: {
    width: 2560,
    height: 1440,
    head: {
      top: 56,
      height: 196,
      side: 200,
      size: 88,
      hero: 100,
      sub: 44,
      line: true,
    },
    frame: {
      left: 412,
      top: 284,
      width: 1736,
      height: 1009,
      pad: 28,
      chin: 36,
      radius: 30,
      inner: 6,
    },
    laptop: true,
  },
};

/// A screenshot: the headline above the device with the app's screen.
function deviceShot(lang, spec, item, screen, hero) {
  const [head, sub] = item[lang];
  const h = spec.head;
  const f = spec.frame;
  const oneLine = h.line ? "white-space:nowrap;" : "";
  const base = spec.laptop
    ? `<div class="base"></div><div class="notch"></div>`
    : "";
  const css = `
body{background:${hero ? `linear-gradient(160deg,#FF6B86 0%,#FF9AAE 60%,#FFC4CF 100%)` : `linear-gradient(180deg,#FFF7F4 0%,#FDE6EC 100%)`}}
.head{position:absolute;left:${h.side}px;right:${h.side}px;top:${h.top}px;height:${h.height}px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:${Math.round(h.sub * 0.55)}px;text-align:center}
h1{font-size:${hero ? h.hero : h.size}px;line-height:1.22;width:100%;max-height:${Math.round(h.height * 0.7)}px;${oneLine}${hero ? "color:#fff;text-shadow:0 4px 18px rgba(150,30,60,.25)" : ""}}
p{font-size:${h.sub}px;line-height:1.4;width:100%;max-height:${Math.round(h.height * 0.4)}px;${oneLine}${hero ? "color:#fff;opacity:.95" : ""}}
.bar{${hero ? "background:#fff" : ""}${h.line ? "display:none" : ""}}
.device{left:${f.left}px;top:${f.top}px;width:${f.width}px;height:${f.height}px;border-radius:${f.radius}px;padding:${f.pad}px${f.chin ? ` ${f.pad}px ${f.chin}px` : ""}}
.device img{border-radius:${f.inner}px}
.base{position:absolute;left:${f.left - 150}px;top:${f.top + f.height - 4}px;width:${f.width + 300}px;height:44px;border-radius:0 0 40px 40px;background:linear-gradient(180deg,#D9D3DC 0%,#B9B0BE 100%);box-shadow:0 26px 50px rgba(58,48,71,.25)}
.notch{position:absolute;left:${f.left + f.width / 2 - 130}px;top:${f.top + f.height - 4}px;width:260px;height:16px;border-radius:0 0 18px 18px;background:#A69CAB}`;
  const circle = hero ? "background:rgba(255,255,255,.14);" : "";
  const body = `<div class="bg"><i style="${circle}width:${spec.width * 0.85}px;height:${spec.width * 0.85}px;left:${-spec.width * 0.4}px;top:${-spec.width * 0.38}px"></i><i style="${circle}width:${spec.width * 0.65}px;height:${spec.width * 0.65}px;right:${-spec.width * 0.33}px;top:${spec.height * 0.47}px"></i></div>
<div class="head"><div class="bar"></div><h1 data-fit="${Math.round(h.height * 0.7)}" data-min="40">${heading(lang, head)}</h1><p data-fit="${Math.round(h.height * 0.4)}" data-min="24">${esc(sub)}</p></div>
<div class="device"><img src="${url(screen)}"></div>${base}`;
  return page(lang, spec.width, spec.height, css, body);
}

/// The feature graphic: the icon, the name and the tagline, and the work.
function featureGraphic(lang, tagline) {
  const css = `
body{background:linear-gradient(120deg,#FF5C7A 0%,#FF8DA1 55%,#FFC3CD 100%)}
.icon{position:absolute;left:58px;top:146px;width:150px;height:150px;border-radius:34px;border:5px solid #fff;box-shadow:0 14px 30px rgba(150,30,60,.25)}
.logo{position:absolute;left:236px;top:168px;width:250px}
h1{position:absolute;left:236px;top:232px;width:320px;font-size:38px;line-height:1.3;color:#fff;max-height:100px;text-shadow:0 2px 10px rgba(150,30,60,.25)}
.card{position:absolute;width:262px;height:328px;border-radius:22px;overflow:hidden;border:8px solid #fff;box-shadow:0 16px 36px rgba(110,20,50,.28)}
.card img{display:block;width:100%;height:100%;object-fit:cover}`;
  const body = `<div class="bg"><i style="width:620px;height:620px;right:-140px;top:-260px;background:rgba(255,255,255,.18)"></i><i style="width:420px;height:420px;left:-160px;top:320px;background:rgba(255,255,255,.14)"></i></div>
<img class="icon" src="${icon}"><img class="logo" src="${titleLogo("#FFFFFF")}">
<h1 data-fit="100" data-min="18">${heading(lang, tagline)}</h1>
<div class="card" style="left:742px;top:70px;transform:rotate(7deg)"><img src="${url(path.join(artDir, "var_night_preview.png"))}"></div>
<div class="card" style="left:590px;top:96px;transform:rotate(-5deg)"><img src="${url(path.join(artDir, "f0_preview.png"))}"></div>`;
  return page(lang, 1024, 500, css, body);
}

/// A still of the promo video: the words on the left, the phone on the right.
function videoStill(lang, words, screen, { art = false } = {}) {
  const css = `
body{background:linear-gradient(135deg,#FFF7F4 0%,#FDE6EC 100%)}
.words{position:absolute;left:150px;top:300px;width:900px;height:480px;display:flex;flex-direction:column;justify-content:center;gap:34px}
h1{font-size:112px;line-height:1.2;max-height:420px}
.brand{position:absolute;left:150px;bottom:72px;display:flex;align-items:center;gap:22px}
.brand img.i{width:72px;height:72px;border-radius:18px}
.brand img.l{width:190px}
.device{left:1190px;top:46px;width:576px;height:988px;border-radius:58px;padding:14px}
.device img{border-radius:44px}
.art{position:absolute;left:1150px;top:90px;width:720px;height:900px;border-radius:30px;overflow:hidden;border:12px solid #fff;box-shadow:0 30px 70px rgba(58,48,71,.28)}
.art img{display:block;width:100%;height:100%;object-fit:cover}`;
  const shown = art
    ? `<div class="art"><img src="${url(screen)}"></div>`
    : `<div class="device"><img src="${url(screen)}"></div>`;
  const body = `<div class="bg"><i style="width:900px;height:900px;left:-380px;top:-420px"></i><i style="width:700px;height:700px;left:700px;top:700px"></i></div>
<div class="words"><div class="bar"></div><h1 data-fit="420" data-min="56">${heading(lang, words)}</h1></div>
<div class="brand"><img class="i" src="${icon}"><img class="l" src="${titleLogo(INK)}"></div>${shown}`;
  return page(lang, 1920, 1080, css, body);
}

/// The first and last stills: the name and the tagline over the work.
function videoTitle(lang, tagline, artFile) {
  const css = `
body{background:linear-gradient(120deg,#FF5C7A 0%,#FF8DA1 55%,#FFC3CD 100%)}
.icon{position:absolute;left:170px;top:330px;width:240px;height:240px;border-radius:54px;border:8px solid #fff;box-shadow:0 20px 44px rgba(150,30,60,.25)}
.logo{position:absolute;left:170px;top:620px;width:560px}
h1{position:absolute;left:170px;top:760px;width:820px;font-size:76px;line-height:1.25;color:#fff;max-height:200px}
.art{position:absolute;left:1120px;top:90px;width:720px;height:900px;border-radius:30px;overflow:hidden;border:12px solid #fff;box-shadow:0 30px 70px rgba(110,20,50,.3)}
.art img{display:block;width:100%;height:100%;object-fit:cover}`;
  const body = `<div class="bg"><i style="width:1000px;height:1000px;left:-400px;top:-500px;background:rgba(255,255,255,.16)"></i></div>
<img class="icon" src="${icon}"><img class="logo" src="${titleLogo("#FFFFFF")}">
<h1 data-fit="200" data-min="40">${heading(lang, tagline)}</h1>
<div class="art"><img src="${url(artFile)}"></div>`;
  return page(lang, 1920, 1080, css, body);
}

async function shoot(browser, html, width, height, file) {
  const tmp = path.join(outDir, ".page.html");
  fs.writeFileSync(tmp, html);
  const p = await browser.newPage({ viewport: { width, height } });
  await p.goto(url(tmp));
  await p.evaluate(() => document.fonts.ready);
  await p.evaluate(() => window.fitText());
  await p.waitForTimeout(50);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  await p.screenshot({ path: file });
  await p.close();
}

(async () => {
  fs.mkdirSync(outDir, { recursive: true });
  const browser = await chromium.launch();
  for (const lang of langs) {
    const locale = LOCALES[lang];
    const video = path.join(captureDir, "video", lang);
    const tagline = captions.phone[0][lang][0];

    const sets = [
      ["phone", "phone", captions.phone],
      ["tablet7", "tablet-7", captions.phone],
      ["tablet10", "tablet-10", captions.wide],
      ["chromebook", "chromebook", captions.wide],
    ];
    for (const [set, folder, items] of sets) {
      const shots = path.join(captureDir, set, lang);
      if (!fs.existsSync(shots)) continue;
      const spec = DEVICES[set];
      for (const [n, item] of items.entries()) {
        const screen = path.join(shots, `${item.id}.png`);
        if (!fs.existsSync(screen)) continue;
        const file = path.join(
          outDir,
          folder,
          locale,
          `${String(n + 1).padStart(2, "0")}_${item.id}.png`,
        );
        await shoot(
          browser,
          deviceShot(lang, spec, item, screen, n === 0),
          spec.width,
          spec.height,
          file,
        );
      }
    }
    await shoot(
      browser,
      featureGraphic(lang, tagline),
      1024,
      500,
      path.join(outDir, "feature-graphic", `${locale}.png`),
    );
    if (fs.existsSync(video)) {
      const stills = path.join(outDir, "video-stills", lang);
      const v = captions.video;
      const still = (name, words, screen, opts) =>
        shoot(
          browser,
          videoStill(lang, words, screen, opts),
          1920,
          1080,
          path.join(stills, `${name}.png`),
        );
      for (let i = 0; i < 8; i++) {
        await shoot(
          browser,
          videoTitle(lang, tagline, path.join(artDir, `f${i}_preview.png`)),
          1920,
          1080,
          path.join(stills, `title${i}.png`),
        );
      }
      for (let k = 0; k <= 14; k++) {
        const name = `v_draw${String(k).padStart(2, "0")}`;
        await still(name, v.draw[lang], path.join(video, `${name}.png`));
      }
      await still("v_colour", v.colour[lang], path.join(video, "v_colour.png"));
      await still("v_shade", v.colour[lang], path.join(video, "v_shade.png"));
      for (let i = 0; i < 8; i++) {
        await still(
          `v_frame${i}`,
          v.frames[lang],
          path.join(video, `v_frame${i}.png`),
        );
      }
      await still("v_onion", v.frames[lang], path.join(video, "v_onion.png"));
      for (let i = 0; i < 8; i++) {
        await still(
          `move${i}`,
          v.move[lang],
          path.join(artDir, `f${i}_preview.png`),
          { art: true },
        );
      }
      for (let i = 0; i < 8; i++) {
        await still(
          `v_timeline${i}`,
          v.timeline[lang],
          path.join(video, `v_timeline${i}.png`),
        );
      }
      await still("v_export", v.export[lang], path.join(video, "v_export.png"));
    }
    console.log("composed", lang);
  }
  fs.rmSync(path.join(outDir, ".page.html"), { force: true });
  await browser.close();
})();
