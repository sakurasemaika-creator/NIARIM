// Renders SVG files to PNG with Chromium (keeps transparency).
//   node render_svg.cjs <dir> [prefix]  -> each <dir>/<prefix>*.svg becomes .png
const { chromium } = require("playwright");
const { readdirSync, readFileSync } = require("node:fs");
const { join } = require("node:path");

(async () => {
  const dir = process.argv[2];
  const prefix = process.argv[3] || "";
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 1 });
  const names = readdirSync(dir)
    .filter((n) => n.endsWith(".svg") && n.startsWith(prefix))
    .sort();
  for (const name of names) {
    const svg = readFileSync(join(dir, name), "utf8");
    const w = Number(/width="(\d+)"/.exec(svg)[1]);
    const h = Number(/height="(\d+)"/.exec(svg)[1]);
    await page.setViewportSize({ width: w, height: h });
    await page.setContent(
      `<html><body style="margin:0;background:transparent">${svg}</body></html>`,
    );
    await page.screenshot({
      path: join(dir, name.replace(/\.svg$/, ".png")),
      omitBackground: true,
      clip: { x: 0, y: 0, width: w, height: h },
    });
  }
  await browser.close();
})();
