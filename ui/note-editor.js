/* Shared NoteEditor & RichText Engine for QuickNote (Main, Pop-out, Composer) */
const SAFE_TAGS = new Set(["B", "STRONG", "I", "EM", "U", "UL", "OL", "LI", "BR", "P", "DIV", "A"]);

function sanitizeNode(node) {
  if (node.nodeType === Node.TEXT_NODE) {
    return document.createTextNode(node.nodeValue || "");
  }
  if (node.nodeType !== Node.ELEMENT_NODE) return null;
  const tag = node.tagName.toUpperCase();
  if (tag === "SCRIPT" || tag === "STYLE" || tag === "IFRAME" || tag === "OBJECT") return null;
  if (!SAFE_TAGS.has(tag)) {
    const frag = document.createDocumentFragment();
    Array.from(node.childNodes).forEach(c => {
      const sc = sanitizeNode(c);
      if (sc) frag.appendChild(sc);
    });
    return frag;
  }
  const el = document.createElement(tag.toLowerCase());
  if (tag === "A") {
    const href = node.getAttribute("href") || "";
    if (/^https?:\/\//i.test(href)) {
      el.setAttribute("href", href);
    }
  }
  Array.from(node.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) el.appendChild(sc);
  });
  return el;
}

function sanitizeRichHtml(rawHtml) {
  const tmp = document.createElement("div");
  tmp.innerHTML = rawHtml || "";
  const out = document.createElement("div");
  Array.from(tmp.childNodes).forEach(c => {
    const sc = sanitizeNode(c);
    if (sc) out.appendChild(sc);
  });
  return out.innerHTML;
}

function hasRichFormatting(html) {
  return /<(?:b|strong|i|em|u|ul|ol|li)\b/i.test(html || "");
}

function htmlToPlainText(html) {
  const tmp = document.createElement("div");
  tmp.innerHTML = sanitizeRichHtml(html);
  const parts = [];
  const walk = (node, inBlock) => {
    if (node.nodeType === Node.TEXT_NODE) {
      parts.push(node.nodeValue || "");
      return;
    }
    if (node.nodeType !== Node.ELEMENT_NODE) return;
    const tag = node.tagName;
    if (tag === "BR") {
      parts.push("\n");
      return;
    }
    const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
    if (isBlock && parts.length > 0 && parts[parts.length - 1] !== "\n") {
      parts.push("\n");
    }
    if (tag === "LI") {
      parts.push("• ");
    }
    const kids = node.childNodes;
    for (let i = 0; i < kids.length; i++) {
      walk(kids[i], isBlock || inBlock);
    }
  };
  walk(tmp, false);
  return parts
    .join("")
    .replace(/\r\n?/g, "\n")
    .replace(/\u00A0/g, " ")
    .replace(/\n{3,}/g, "\n\n")
    .trim();
}

function plainTextToEditHtml(text) {
  const lines = (text || "").replace(/\r\n?/g, "\n").split("\n");
  return lines.map(l => l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")).join("<br>");
}

function insertPlainTextAtCaret(editorEl, rawText) {
  if (!editorEl) return;
  editorEl.focus({ preventScroll: true });
  const norm = (rawText || "").replace(/\r\n?/g, "\n");
  const html = norm.split("\n").map(l => l.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")).join("<br>");
  const sel = window.getSelection();
  if (sel && sel.rangeCount > 0) {
    const markerId = "_sn_paste_m_" + Date.now();
    const ok = document.execCommand("insertHTML", false, html + `<span id="${markerId}"></span>`);
    const marker = document.getElementById(markerId);
    if (marker) {
      marker.scrollIntoView({ block: "nearest", inline: "nearest" });
      const r = document.createRange();
      r.setStartBefore(marker);
      r.collapse(true);
      sel.removeAllRanges();
      sel.addRange(r);
      marker.remove();
    } else if (!ok) {
      document.execCommand("insertText", false, norm);
    }
  } else {
    document.execCommand("insertText", false, norm);
  }
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
}

function deleteSelectionInEditor(editorEl) {
  if (!editorEl) return;
  editorEl.focus({ preventScroll: true });
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return;
  if (!document.execCommand("delete")) {
    const range = sel.getRangeAt(0);
    if (editorEl.contains(range.commonAncestorContainer)) {
      range.deleteContents();
    }
  }
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
}

function placeCaretAtPoint(containerEl, x, y) {
  if (!containerEl) return;
  const sel = window.getSelection();
  if (!sel) return;
  let range = null;
  if (typeof document.caretRangeFromPoint === "function" && Number.isFinite(x) && Number.isFinite(y)) {
    try {
      const r = document.caretRangeFromPoint(x, y);
      if (r && containerEl.contains(r.startContainer)) range = r;
    } catch {}
  }
  if (!range) {
    range = document.createRange();
    range.selectNodeContents(containerEl);
    range.collapse(false);
  }
  sel.removeAllRanges();
  sel.addRange(range);
}

function _isEditorCheckboxInput(node) {
  return !!(node && node.nodeType === Node.ELEMENT_NODE && node.tagName === "INPUT" &&
    (node.classList.contains("note-check") || node.classList.contains("pop-check")));
}

function getCaretOffsets(containerEl) {
  if (!containerEl) return null;
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return null;
  const range = sel.getRangeAt(0);
  if (!containerEl.contains(range.startContainer) || !containerEl.contains(range.endContainer)) return null;
  const measurePoint = (targetNode, targetOffset) => {
    let total = 0;
    let done = false;
    const walk = (node) => {
      if (done) return;
      if (node === targetNode) {
        if (node.nodeType === Node.TEXT_NODE) {
          total += targetOffset;
          done = true;
          return;
        }
        const kids = node.childNodes;
        for (let i = 0; i < targetOffset && i < kids.length; i++) {
          walk(kids[i]);
          if (done) return;
        }
        done = true;
        return;
      }
      if (node.nodeType === Node.TEXT_NODE) {
        total += node.nodeValue ? node.nodeValue.length : 0;
        return;
      }
      if (node.nodeType === Node.ELEMENT_NODE) {
        const tag = node.tagName;
        if (tag === "BR") {
          total += 1;
          return;
        }
        if (_isEditorCheckboxInput(node)) {
          total += 4;
          return;
        }
        const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
        if (isBlock && node !== containerEl && node.previousSibling) {
          total += 1;
        }
        const kids = node.childNodes;
        for (let i = 0; i < kids.length; i++) {
          walk(kids[i]);
          if (done) return;
        }
      }
    };
    walk(containerEl);
    return total;
  };
  return {
    start: measurePoint(range.startContainer, range.startOffset),
    end: measurePoint(range.endContainer, range.endOffset)
  };
}

function restoreCaretOffsets(containerEl, offsets) {
  if (!containerEl || !offsets) return;
  const sel = window.getSelection();
  if (!sel) return;
  const targetStart = Math.max(0, Number(offsets.start) || 0);
  const targetEnd = Math.max(targetStart, Number(offsets.end) || targetStart);
  let pos = 0;
  let startPt = null;
  let endPt = null;
  const resolvePoint = (node) => {
    if (startPt && endPt) return;
    if (node.nodeType === Node.TEXT_NODE) {
      const len = node.nodeValue ? node.nodeValue.length : 0;
      if (!startPt && pos + len >= targetStart) startPt = { node, offset: targetStart - pos };
      if (!endPt && pos + len >= targetEnd) endPt = { node, offset: targetEnd - pos };
      pos += len;
      return;
    }
    if (node.nodeType === Node.ELEMENT_NODE) {
      const tag = node.tagName;
      if (tag === "BR") {
        const parent = node.parentNode;
        const idx = Array.prototype.indexOf.call(parent.childNodes, node);
        if (!startPt && pos === targetStart) startPt = { node: parent, offset: idx };
        if (!endPt && pos === targetEnd) endPt = { node: parent, offset: idx };
        pos += 1;
        if (!startPt && pos === targetStart) startPt = { node: parent, offset: idx + 1 };
        if (!endPt && pos === targetEnd) endPt = { node: parent, offset: idx + 1 };
        return;
      }
      if (_isEditorCheckboxInput(node)) {
        const parent = node.parentNode;
        const idx = Array.prototype.indexOf.call(parent.childNodes, node);
        if (!startPt && pos <= targetStart && pos + 4 > targetStart) startPt = { node: parent, offset: idx + 1 };
        if (!endPt && pos <= targetEnd && pos + 4 > targetEnd) endPt = { node: parent, offset: idx + 1 };
        pos += 4;
        return;
      }
      const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
      if (isBlock && node !== containerEl && node.previousSibling) {
        if (!startPt && pos === targetStart) startPt = { node, offset: 0 };
        if (!endPt && pos === targetEnd) endPt = { node, offset: 0 };
        pos += 1;
      }
      const kids = node.childNodes;
      for (let i = 0; i < kids.length; i++) {
        resolvePoint(kids[i]);
        if (startPt && endPt) return;
      }
    }
  };
  resolvePoint(containerEl);
  const range = document.createRange();
  if (startPt) {
    range.setStart(startPt.node, startPt.offset);
    if (endPt) range.setEnd(endPt.node, endPt.offset);
    else range.collapse(true);
  } else {
    range.selectNodeContents(containerEl);
    range.collapse(false);
  }
  sel.removeAllRanges();
  sel.addRange(range);
}

function updateFmtBarState(barEl, editorEl) {
  if (!barEl) return;
  barEl.querySelectorAll(".fmt-btn[data-cmd]").forEach(btn => {
    const cmd = btn.getAttribute("data-cmd");
    let active = false;
    if (cmd && cmd !== "insertCheckbox") {
      try { active = !!document.queryCommandState(cmd); } catch {}
    }
    btn.classList.toggle("active", active);
  });
}

function applyEditorFormat(cmd, editorEl, barEl) {
  if (!editorEl || !cmd) return;
  editorEl.focus({ preventScroll: true });
  if (cmd === "insertCheckbox") {
    insertPlainTextAtCaret(editorEl, "[ ] ");
  } else {
    document.execCommand(cmd, false, null);
    editorEl.dispatchEvent(new Event("input", { bubbles: true }));
  }
  updateFmtBarState(barEl, editorEl);
}

function wireFmtBar(barEl, editorEl) {
  if (!barEl) return;
  barEl.addEventListener("mousedown", (e) => {
    if (e.target.closest(".fmt-btn")) e.preventDefault();
  });
  barEl.addEventListener("click", (e) => {
    const btn = e.target.closest(".fmt-btn[data-cmd]");
    if (!btn) return;
    e.stopPropagation();
    applyEditorFormat(btn.getAttribute("data-cmd"), editorEl, barEl);
  });
}

function toggleCheckboxLineInNote(note, lineIdx, checked) {
  if (!note) return false;
  const lines = (note.text || "").replace(/\r\n?/g, "\n").split("\n");
  if (lines[lineIdx] === undefined) return false;
  const m = lines[lineIdx].match(/^(\s*(?:-\s*)?)\[([ xX])\](.*)$/);
  if (!m) return false;
  const nextMark = checked ? "x" : " ";
  lines[lineIdx] = `${m[1]}[${nextMark}]${m[3]}`;
  note.text = lines.join("\n");
  if (note.html) {
    if (hasRichFormatting(note.html)) {
      let seen = 0;
      note.html = note.html.replace(/\[([ xX])\]/g, (full) => (seen++ === lineIdx ? `[${nextMark}]` : full));
    } else {
      delete note.html;
    }
  }
  note.updatedAt = Date.now();
  return true;
}

function attachRichEditorBehavior(editor, opts = {}) {
  const syncCaret = () => {
    const off = getCaretOffsets(editor);
    if (off) {
      editor._savedCaret = off;
      if (opts.onCaretChange) opts.onCaretChange(off);
    }
    if (opts.onFmtState) opts.onFmtState(editor);
  };

  editor.addEventListener("paste", (e) => {
    const items = e.clipboardData?.items;
    if (items && opts.onImagePaste) {
      const imgFiles = [];
      for (let i = 0; i < items.length; i++) {
        if (items[i].type && items[i].type.startsWith("image/")) {
          const f = items[i].getAsFile();
          if (f) imgFiles.push(f);
        }
      }
      if (imgFiles.length > 0) {
        e.preventDefault();
        imgFiles.forEach(f => opts.onImagePaste(f));
        return;
      }
    }
    e.preventDefault();
    const txt = e.clipboardData?.getData("text/plain") || "";
    insertPlainTextAtCaret(editor, txt);
  });

  editor.addEventListener("keyup", syncCaret);
  editor.addEventListener("mouseup", syncCaret);
  editor.addEventListener("blur", syncCaret);
  editor.addEventListener("focus", () => {
    if (opts.onFocus) opts.onFocus(editor);
    if (opts.onFmtState) opts.onFmtState(editor);
  });

  editor.addEventListener("keydown", (e) => {
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    const doFormat = opts.onFormat || ((cmd, ed) => applyEditorFormat(cmd, ed, opts.barEl || null));
    if (mod && !e.shiftKey && k === "b") {
      e.preventDefault();
      doFormat("bold", editor);
    } else if (mod && !e.shiftKey && k === "i") {
      e.preventDefault();
      doFormat("italic", editor);
    } else if (mod && !e.shiftKey && k === "u") {
      e.preventDefault();
      doFormat("underline", editor);
    } else if (mod && e.shiftKey && k === "l") {
      e.preventDefault();
      doFormat("insertUnorderedList", editor);
    } else if (e.key === "Tab") {
      const sel = window.getSelection();
      const anchor = sel?.anchorNode;
      const inList = !!(anchor && (anchor.nodeType === Node.ELEMENT_NODE ? anchor : anchor.parentElement)?.closest("li"));
      if (inList) {
        e.preventDefault();
        document.execCommand(e.shiftKey ? "outdent" : "indent", false, null);
        editor.dispatchEvent(new Event("input", { bubbles: true }));
      }
    } else if (e.key === "Escape" && opts.onEscape) {
      opts.onEscape(e);
    }
  });

  return syncCaret;
}

function setupRichEditor(editorEl, barEl, onImagePaste) {
  const syncCaret = attachRichEditorBehavior(editorEl, {
    barEl,
    onImagePaste,
    onFmtState: (ed) => updateFmtBarState(barEl, ed),
    onFocus: (ed) => { if (typeof lastFocusedEditor !== "undefined") lastFocusedEditor = ed; },
    onFormat: (cmd, ed) => applyEditorFormat(cmd, ed, barEl)
  });
  editorEl.addEventListener("input", syncCaret);
}

function createNoteEditorSession(opts) {
  const note = opts.note;
  const hostEl = opts.hostEl;
  const viewEl = opts.viewEl;
  const scrollEl = opts.scrollEl || null;
  if (!note || !hostEl || !viewEl) return null;

  const snapOf = (n) => `${n.text || ""}\0${n.html || ""}\0${JSON.stringify(n.images || [])}`;
  let beforeSnap = snapOf(note);
  let dirty = false;
  let syncTimer = 0;
  const prevScroll = scrollEl ? (scrollEl.scrollTop || opts.fallbackScrollTop || 0) : 0;

  viewEl.style.display = "none";
  const editor = document.createElement("div");
  editor.className = opts.editorClass || "note-editor";
  editor.contentEditable = "true";
  editor.spellcheck = false;
  editor.innerHTML = (note.html && hasRichFormatting(note.html))
    ? sanitizeRichHtml(note.html)
    : plainTextToEditHtml(note.text || "");

  if (opts.beforeEl && opts.beforeEl.parentNode === hostEl) {
    hostEl.insertBefore(editor, opts.beforeEl);
  } else {
    hostEl.appendChild(editor);
  }

  const flushModel = () => {
    clearTimeout(syncTimer);
    syncTimer = 0;
    if (!editor.parentNode) return;
    const cleanHtml = sanitizeRichHtml(editor.innerHTML);
    note.text = htmlToPlainText(cleanHtml);
    if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
    else delete note.html;
    if (snapOf(note) !== beforeSnap) note.updatedAt = Date.now();
  };

  const syncCaret = attachRichEditorBehavior(editor, {
    barEl: opts.barEl || null,
    onImagePaste: opts.onImagePaste,
    onCaretChange: opts.onCaretChange,
    onFocus: opts.onFocus,
    onFmtState: opts.onFmtState,
    onFormat: opts.onFormat,
    onEscape: (e) => {
      if (opts.onEscapeBeforeClose && opts.onEscapeBeforeClose()) {
        e.preventDefault();
        e.stopPropagation();
        return;
      }
      e.stopPropagation();
      session.finish({ fromEscape: true });
    }
  });

  const applyInitialCaret = () => {
    if (!editor.isConnected) return;
    if (scrollEl && prevScroll > 0) scrollEl.scrollTop = prevScroll;
    editor.focus({ preventScroll: true });
    if (opts.savedOffsets) {
      restoreCaretOffsets(editor, opts.savedOffsets);
    } else if (opts.point && Number.isFinite(opts.point.x) && Number.isFinite(opts.point.y)) {
      placeCaretAtPoint(editor, opts.point.x, opts.point.y);
    } else {
      const sel = window.getSelection();
      if (sel) {
        const range = document.createRange();
        range.selectNodeContents(editor);
        range.collapse(false);
        sel.removeAllRanges();
        sel.addRange(range);
      }
      if (!scrollEl && opts.editorScrollTop) editor.scrollTop = opts.editorScrollTop;
    }
    syncCaret();
  };

  applyInitialCaret();
  requestAnimationFrame(() => {
    if (!editor.isConnected || session.finished) return;
    const selNow = window.getSelection();
    if (document.activeElement !== editor || !selNow || selNow.rangeCount === 0 || !editor.contains(selNow.anchorNode)) {
      applyInitialCaret();
    }
  });

  editor.addEventListener("input", () => {
    dirty = true;
    syncCaret();
    clearTimeout(syncTimer);
    syncTimer = setTimeout(flushModel, 140);
    if (opts.onChange) opts.onChange(note, editor);
    if (opts.onSaveSchedule) opts.onSaveSchedule();
  });

  const session = {
    editor,
    note,
    finished: false,
    flush: () => {
      if (!session.finished) flushModel();
    },
    markSaved: () => {
      dirty = false;
      beforeSnap = snapOf(note);
    },
    isDirty: () => (dirty && (syncTimer !== 0 || snapOf(note) !== beforeSnap)) || (snapOf(note) !== beforeSnap),
    syncFromNote: (newNote) => {
      if (session.finished || !newNote) return;
      clearTimeout(syncTimer);
      syncTimer = 0;
      dirty = false;
      note.text = newNote.text || "";
      if (newNote.html) note.html = newNote.html;
      else delete note.html;
      if (Array.isArray(newNote.images)) note.images = [...newNote.images];
      else delete note.images;
      if (newNote.updatedAt) note.updatedAt = newNote.updatedAt;
      beforeSnap = snapOf(note);
      const saved = getCaretOffsets(editor);
      editor.innerHTML = (note.html && hasRichFormatting(note.html))
        ? sanitizeRichHtml(note.html)
        : plainTextToEditHtml(note.text || "");
      if (saved) restoreCaretOffsets(editor, saved);
    },
    finish: (finishOpts) => {
      if (session.finished) return;
      session.finished = true;
      clearTimeout(syncTimer);
      syncTimer = 0;
      const curScroll = scrollEl ? scrollEl.scrollTop : (editor.scrollTop || 0);
      if (opts.onBeforeFinish) opts.onBeforeFinish(editor);
      const isAbort = !!(finishOpts && finishOpts.abort);
      if (editor.parentNode) {
        if (!isAbort) flushModel();
        editor.remove();
      }
      const changed = !isAbort && (snapOf(note) !== beforeSnap);
      if (changed) note.updatedAt = Date.now();
      viewEl.style.display = "";
      if (opts.onFinish) opts.onFinish({ changed, empty: !hasNoteContent(note), scrollTop: curScroll, finishOpts });
      if (scrollEl && curScroll > 0) scrollEl.scrollTop = curScroll;
    }
  };

  return session;
}
