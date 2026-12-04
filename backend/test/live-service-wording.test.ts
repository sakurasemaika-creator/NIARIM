// The app and the admin page are written as a service that is running in
// full (owner decision 2026-11-25). The server's own messages follow the
// same rule: a switched-off feature says it is temporarily stopped
// (一時的に停止しています), never that it is being prepared or planned.
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import { expect, it } from "vitest";

const FORBIDDEN = /準備中|予定|近日|未完成|開発ビルド|公開後に|未対応です|現在未対応/;

function sources(dir: string): string[] {
  return readdirSync(dir).flatMap((name) => {
    const path = join(dir, name);
    return statSync(path).isDirectory() ? sources(path) : path.endsWith(".ts") ? [path] : [];
  });
}

/** String literals of a TypeScript source, with comments left out. */
function stringLiterals(text: string): string[] {
  const out: string[] = [];
  let i = 0;
  while (i < text.length) {
    const c = text[i];
    if (c === "/" && text[i + 1] === "/") {
      i = text.indexOf("\n", i);
      if (i < 0) break;
      continue;
    }
    if (c === "/" && text[i + 1] === "*") {
      const end = text.indexOf("*/", i + 2);
      i = end < 0 ? text.length : end + 2;
      continue;
    }
    if (c === "\"" || c === "'" || c === "`") {
      let j = i + 1;
      while (j < text.length && text[j] !== c) j += text[j] === "\\" ? 2 : 1;
      out.push(text.slice(i + 1, j));
      i = j + 1;
      continue;
    }
    i++;
  }
  return out;
}

it("no server message says a feature is being prepared, planned or unsupported", () => {
  const root = join(__dirname, "..", "src");
  const found: string[] = [];
  for (const file of sources(root)) {
    for (const literal of stringLiterals(readFileSync(file, "utf8"))) {
      if (FORBIDDEN.test(literal)) found.push(`${file.slice(root.length + 1)}: ${literal}`);
    }
  }
  expect(found).toEqual([]);
});

it("the literal scanner skips comments and finds every kind of quote", () => {
  expect(stringLiterals("// 準備中\nconst a = \"x\"; /* 予定 */ const b = 'y'; const c = `z`;"))
    .toEqual(["x", "y", "z"]);
});
