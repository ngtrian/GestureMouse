import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";

const rootDir = process.cwd();

function extractScripts(html) {
  const scripts = [];
  const re = /<script\b[^>]*>([\s\S]*?)<\/script>/gi;
  let m;
  while ((m = re.exec(html)) !== null) {
    scripts.push(m[1]);
  }
  return scripts;
}

test("QuickNote HTML templates have valid JS syntax and required placeholders", () => {
  const noteEditorJs = fs.readFileSync(path.join(rootDir, "ui", "note-editor.js"), "utf8");
  const templates = [
    {
      file: "ui/quicknote.html",
      required: [
        "{{SHARED_CTX_MENU_CSS}}",
        "{{SHARED_NOTE_EDITOR_CSS}}",
        "{{SHARED_KEEP_THUMBS_CSS}}",
        "{{SHARED_LIGHTBOX_CSS}}",
        "{{SHARED_LIGHTBOX_HTML}}",
        "{{SHARED_IMAGE_JS}}",
        "{{SHARED_LIGHTBOX_JS}}",
        "{{SHARED_NOTE_EDITOR_JS}}"
      ]
    },
    {
      file: "ui/quicknote-popout.html",
      required: [
        "{{SHARED_KEEP_THUMBS_CSS}}",
        "{{SHARED_CTX_MENU_CSS}}",
        "{{SHARED_NOTE_EDITOR_CSS}}",
        "{{SHARED_LIGHTBOX_CSS}}",
        "{{SHARED_LIGHTBOX_HTML}}",
        "{{SHARED_IMAGE_JS}}",
        "{{SHARED_LIGHTBOX_JS}}",
        "{{SHARED_NOTE_EDITOR_JS}}"
      ]
    }
  ];

  for (const tpl of templates) {
    const html = fs.readFileSync(path.join(rootDir, tpl.file), "utf8");
    for (const ph of tpl.required) {
      assert.ok(html.includes(ph), `${tpl.file} missing placeholder ${ph}`);
    }
    const hydrated = html
      .replace("{{SHARED_IMAGE_JS}}", "")
      .replace("{{SHARED_LIGHTBOX_JS}}", "")
      .replace("{{SHARED_NOTE_EDITOR_JS}}", noteEditorJs);

    const scripts = extractScripts(hydrated);
    assert.ok(scripts.length > 0, `${tpl.file} should contain at least one <script>`);
    scripts.forEach((code, idx) => {
      assert.doesNotThrow(() => {
        new vm.Script(code, { filename: `${tpl.file}#script-${idx}` });
      });
    });
  }
});

test("QuickNoteAssets.ahk declares FileInstall for all QuickNote UI files", () => {
  const assetsAhk = fs.readFileSync(path.join(rootDir, "Lib", "QuickNoteAssets.ahk"), "utf8");
  const requiredAssets = [
    "note-editor.css",
    "note-editor.js",
    "quicknote.html",
    "quicknote-popout.html"
  ];
  for (const asset of requiredAssets) {
    assert.ok(
      assetsAhk.includes(`ui\\${asset}`),
      `Lib/QuickNoteAssets.ahk missing FileInstall for ui\\${asset}`
    );
  }
});
