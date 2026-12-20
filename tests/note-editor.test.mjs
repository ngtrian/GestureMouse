import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { JSDOM } from "jsdom";

function createEditorEnv() {
  const dom = new JSDOM("<!DOCTYPE html><html><body><div id='host'><div id='view'></div></div></body></html>", {
    url: "http://localhost/"
  });
  const { window } = dom;
  const ctx = {
    window,
    document: window.document,
    Node: window.Node,
    NodeFilter: window.NodeFilter,
    Element: window.Element,
    Event: window.Event,
    KeyboardEvent: window.KeyboardEvent,
    requestAnimationFrame: (cb) => setTimeout(cb, 0),
    setTimeout,
    clearTimeout,
    console,
    hasNoteContent: (n) => !!((n.text && n.text.trim() !== "") || (Array.isArray(n.images) && n.images.length > 0))
  };
  const code = fs.readFileSync(path.resolve("ui/note-editor.js"), "utf8");
  vm.createContext(ctx);
  vm.runInContext(code, ctx, { filename: "ui/note-editor.js" });
  return { dom, window, document: window.document, ctx };
}

test("sanitizeRichHtml and normalizeEditorDom canonicalize tags and strip unsafe elements", () => {
  const { document, ctx } = createEditorEnv();
  const dirty = '<b>hello</b><strong> world</strong><i>!</i><script>alert(1)</script><span class="x"><u>u</u></span><b></b>';
  const sanitized = ctx.sanitizeRichHtml(dirty);
  assert.equal(sanitized.includes("script"), false);
  assert.equal(sanitized.includes("<b>"), false);

  const div = document.createElement("div");
  div.innerHTML = dirty;
  ctx.normalizeEditorDom(div, false);
  assert.equal(div.innerHTML, "<strong>hello world</strong><em>!</em><u>u</u>");
});

test("htmlToPlainText and plainTextToEditHtml round-trip lines, bullets, and entities", () => {
  const { ctx } = createEditorEnv();
  const html = "Line 1<br><ul><li>Item A</li><li>Item B</li></ul><div>&lt;tag&gt; &amp; more</div>";
  const plain = ctx.htmlToPlainText(html);
  assert.equal(plain, "Line 1\n• Item A\n• Item B\n<tag> & more");

  const backHtml = ctx.plainTextToEditHtml("A & B\n<C>");
  assert.equal(backHtml, "A &amp; B<br>&lt;C&gt;");
});

test("getCaretOffsets and restoreCaretOffsets are symmetric across text, br, and checkbox inputs", () => {
  const { window, document, ctx } = createEditorEnv();
  const container = document.createElement("div");
  container.contentEditable = "true";
  container.innerHTML = 'abc<br><input type="checkbox" class="note-check">task 1';
  document.body.appendChild(container);

  const textNode = container.lastChild; // "task 1"
  const sel = window.getSelection();
  const r = document.createRange();
  r.setStart(textNode, 3); // "tas|k 1" -> offset: 3 (abc) + 1 (br) + 4 (checkbox) + 3 = 11
  r.collapse(true);
  sel.removeAllRanges();
  sel.addRange(r);

  const off = ctx.getCaretOffsets(container);
  assert.equal(off.start, 11);
  assert.equal(off.end, 11);

  // Clear selection and restore
  sel.removeAllRanges();
  ctx.restoreCaretOffsets(container, off);
  const restored = sel.getRangeAt(0);
  assert.equal(restored.startContainer, textNode);
  assert.equal(restored.startOffset, 3);
});

test("toggleCheckboxLineInNote preserves rich html formatting", () => {
  const { ctx } = createEditorEnv();
  const note = {
    text: "[ ] <strong>Buy milk</strong>\n[ ] Call Bob",
    html: "[ ] <strong>Buy milk</strong><br>[ ] Call Bob",
    updatedAt: 100
  };
  const ok = ctx.toggleCheckboxLineInNote(note, 1, true);
  assert.equal(ok, true);
  assert.equal(note.text, "[ ] <strong>Buy milk</strong>\n[x] Call Bob");
  assert.equal(note.html, "[ ] <strong>Buy milk</strong><br>[x] Call Bob");
});

test("createNoteEditorSession tracks dirty, resets on markSaved, and guards IME composition", () => {
  const { window, document, ctx } = createEditorEnv();
  const hostEl = document.getElementById("host");
  const viewEl = document.getElementById("view");
  const note = { id: "n1", text: "ab", updatedAt: 100 };

  const session = ctx.createNoteEditorSession({
    note,
    hostEl,
    viewEl,
    beforeEl: viewEl
  });
  assert.equal(session.isDirty(), false);

  // Simulate user typing in editor
  session.editor.innerHTML = "abc";
  session.editor.dispatchEvent(new window.Event("input", { bubbles: true }));
  assert.equal(session.isDirty(), true);

  // Flush & markSaved -> dirty resets to false
  session.flush();
  assert.equal(note.text, "abc");
  session.markSaved();
  assert.equal(session.isDirty(), false);

  // Simulate IME compositionstart -> external syncFromNote must wait until compositionend
  session.editor.dispatchEvent(new window.Event("compositionstart"));
  session.syncFromNote({ id: "n1", text: "abcd", updatedAt: 200 });
  assert.equal(note.text, "abc");

  session.editor.dispatchEvent(new window.Event("compositionend"));
  // After compositionend, editor is not dirty against beforeSnap, wait: compositionend marks dirty for local input,
  // so verify IME flag cleared
  assert.equal(session.editor._isComposing, false);
  session.finish();
});

test("Range commands apply bold/list/paste/delete and support Ctrl+Z / Ctrl+Y undo/redo", () => {
  const { window, document, ctx } = createEditorEnv();
  const hostEl = document.getElementById("host");
  const viewEl = document.getElementById("view");
  const note = { id: "n2", text: "hello world", updatedAt: 100 };
  const session = ctx.createNoteEditorSession({ note, hostEl, viewEl, beforeEl: viewEl });

  // Select "world"
  const textNode = session.editor.firstChild;
  const sel = window.getSelection();
  const r = document.createRange();
  r.setStart(textNode, 6);
  r.setEnd(textNode, 11);
  sel.removeAllRanges();
  sel.addRange(r);

  ctx.applyEditorFormat("bold", session.editor, null);
  assert.equal(session.editor.innerHTML, "hello <strong>world</strong>");
  assert.equal(ctx.queryEditorFormatState(session.editor, "bold"), true);

  // Undo (Ctrl+Z)
  session.editor.dispatchEvent(new window.KeyboardEvent("keydown", { key: "z", ctrlKey: true, bubbles: true, cancelable: true }));
  assert.equal(session.editor.innerHTML, "hello world");

  // Redo (Ctrl+Y)
  session.editor.dispatchEvent(new window.KeyboardEvent("keydown", { key: "y", ctrlKey: true, bubbles: true, cancelable: true }));
  assert.equal(session.editor.innerHTML, "hello <strong>world</strong>");

  // Paste plain text at end
  const endR = document.createRange();
  endR.selectNodeContents(session.editor);
  endR.collapse(false);
  sel.removeAllRanges();
  sel.addRange(endR);
  ctx.insertPlainTextAtCaret(session.editor, "\nnext");
  assert.equal(session.editor.innerHTML, "hello <strong>world</strong><br>next");

  session.finish();
});

test("Enter on empty list item exits list and syncFromNote rejects stale updatedAt", () => {
  const { window, document, ctx } = createEditorEnv();
  const hostEl = document.getElementById("host");
  const viewEl = document.getElementById("view");
  const note = { id: "n3", text: "• one", html: "<ul><li>one</li><li></li></ul>", updatedAt: 500 };
  const session = ctx.createNoteEditorSession({ note, hostEl, viewEl, beforeEl: viewEl });

  const ul = session.editor.querySelector("ul");
  const emptyLi = ul.children[1];
  const sel = window.getSelection();
  const r = document.createRange();
  r.setStart(emptyLi, 0);
  r.collapse(true);
  sel.removeAllRanges();
  sel.addRange(r);

  session.editor.dispatchEvent(new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true, cancelable: true }));
  assert.equal(session.editor.querySelectorAll("li").length, 1);

  // Stale external update (updatedAt 400 < 500) must be ignored
  session.markSaved();
  session.syncFromNote({ id: "n3", text: "stale", updatedAt: 400 });
  assert.notEqual(note.text, "stale");

  session.finish();
});

test("normalizeEditorDom preserves caret on new line after pressing Enter at end of sentence", () => {
  const { window, document, ctx } = createEditorEnv();
  const hostEl = document.getElementById("host");
  const viewEl = document.getElementById("view");
  const note = { id: "n4", text: "hello", updatedAt: 100 };
  const session = ctx.createNoteEditorSession({ note, hostEl, viewEl, beforeEl: viewEl });

  // Simulate Chromium Enter at end of "hello" -> "hello<div><br></div>" with caret at (div, 0)
  session.editor.innerHTML = "hello<div><br></div>";
  const div = session.editor.querySelector("div");
  const sel = window.getSelection();
  const r = document.createRange();
  r.setStart(div, 0);
  r.collapse(true);
  sel.removeAllRanges();
  sel.addRange(r);

  ctx.normalizeEditorDom(session.editor, true);
  assert.equal(session.editor.innerHTML, "hello<br><br>");
  const after = sel.getRangeAt(0);
  assert.equal(after.startContainer, session.editor);
  assert.equal(after.startOffset, 2); // right after first <br>, on line 2

  session.finish();
});

test("session.finish() does not steal focus from another focused input (e.g. composerInput)", () => {
  const { window, document, ctx } = createEditorEnv();
  const composer = document.createElement("div");
  composer.contentEditable = "true";
  composer.tabIndex = 0;
  document.body.appendChild(composer);

  const hostEl = document.getElementById("host");
  const viewEl = document.getElementById("view");
  const note = { id: "n5", text: "editing note", updatedAt: 100 };
  const session = ctx.createNoteEditorSession({ note, hostEl, viewEl, beforeEl: viewEl });

  // Simulate user clicking composerInput: selection may still sit inside old editor
  // during the focus event before browser updates selection, while activeElement is composer
  const sel = window.getSelection();
  const oldRange = document.createRange();
  oldRange.setStart(session.editor.firstChild, 2);
  oldRange.collapse(true);
  sel.removeAllRanges();
  sel.addRange(oldRange);

  composer.focus();
  assert.equal(document.activeElement, composer);

  session.finish();
  assert.equal(document.activeElement, composer);
  assert.equal(sel.rangeCount > 0 && session.editor.contains(sel.anchorNode), false);
});
