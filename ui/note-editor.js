/* Shared NoteEditor & RichText Engine for QuickNote (Main, Pop-out, Composer) */
const SAFE_TAGS = new Set(["B", "STRONG", "I", "EM", "U", "UL", "OL", "LI", "BR", "P", "DIV", "A"]);
const CANONICAL_TAG_MAP = { B: "strong", I: "em" };
const INLINE_FORMAT_TAGS = new Set(["STRONG", "EM", "U"]);

function reportEditorError(context, err) {
  try {
    if (typeof window !== "undefined" && typeof window._snReportError === "function") {
      window._snReportError(context, err);
    } else if (typeof console !== "undefined" && console.error) {
      console.error("[NoteEditor:" + context + "]", err);
    }
  } catch {}
}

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
  const outTag = CANONICAL_TAG_MAP[tag] || tag.toLowerCase();
  const el = document.createElement(outTag);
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

function normalizeEditorDom(rootEl, preserveCaret = false) {
  if (!rootEl || rootEl._isComposing) return;
  const sel = preserveCaret ? window.getSelection() : null;
  const hasFocus = !!(preserveCaret && sel && sel.rangeCount > 0 && rootEl.contains(sel.anchorNode));
  const savedCaret = hasFocus ? getCaretOffsets(rootEl) : null;

  const unwrapNode = (el) => {
    const parent = el.parentNode;
    if (!parent) return;
    while (el.firstChild) parent.insertBefore(el.firstChild, el);
    parent.removeChild(el);
  };

  const replaceTag = (el, newTag) => {
    const rep = document.createElement(newTag);
    while (el.firstChild) rep.appendChild(el.firstChild);
    el.parentNode.replaceChild(rep, el);
    return rep;
  };

  const walkClean = (container) => {
    const kids = Array.from(container.childNodes);
    for (let i = 0; i < kids.length; i++) {
      const n = kids[i];
      if (n.nodeType !== Node.ELEMENT_NODE) continue;
      const tag = n.tagName.toUpperCase();
      if (tag === "SCRIPT" || tag === "STYLE" || tag === "IFRAME" || tag === "OBJECT") {
        n.remove();
        continue;
      }
      if (!SAFE_TAGS.has(tag)) {
        walkClean(n);
        unwrapNode(n);
        continue;
      }
      let cur = n;
      if (CANONICAL_TAG_MAP[tag]) {
        cur = replaceTag(n, CANONICAL_TAG_MAP[tag]);
      }
      walkClean(cur);
      const curTag = cur.tagName.toUpperCase();
      if ((curTag === "DIV" || curTag === "P") && !cur.closest("ul, ol")) {
        const hasPrev = !!cur.previousSibling && cur.previousSibling.nodeName !== "BR";
        if (hasPrev) {
          cur.parentNode.insertBefore(document.createElement("br"), cur);
        }
        unwrapNode(cur);
        continue;
      }
      if (INLINE_FORMAT_TAGS.has(curTag) && cur.textContent === "" && !cur.querySelector("br")) {
        cur.remove();
      }
    }

    // Merge adjacent identical inline formatting tags
    let child = container.firstChild;
    while (child) {
      const next = child.nextSibling;
      if (
        next &&
        child.nodeType === Node.ELEMENT_NODE &&
        next.nodeType === Node.ELEMENT_NODE &&
        INLINE_FORMAT_TAGS.has(child.tagName.toUpperCase()) &&
        child.tagName === next.tagName
      ) {
        while (next.firstChild) child.appendChild(next.firstChild);
        next.remove();
        continue;
      }
      child = next;
    }
  };

  walkClean(rootEl);
  rootEl.normalize();

  if (savedCaret) {
    restoreCaretOffsets(rootEl, savedCaret);
  }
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

function _ensureEditorRange(editorEl) {
  const sel = window.getSelection();
  if (!sel) return null;
  if (sel.rangeCount > 0) {
    const r = sel.getRangeAt(0);
    if (editorEl.contains(r.commonAncestorContainer)) return { sel, range: r };
  }
  const r = document.createRange();
  r.selectNodeContents(editorEl);
  r.collapse(false);
  sel.removeAllRanges();
  sel.addRange(r);
  return { sel, range: r };
}

function insertPlainTextAtCaret(editorEl, rawText) {
  if (!editorEl) return;
  editorEl.focus({ preventScroll: true });
  editorEl._history?.record(true);
  const norm = (rawText || "").replace(/\r\n?/g, "\n");
  const sr = _ensureEditorRange(editorEl);
  if (!sr) return;
  const { sel, range } = sr;
  range.deleteContents();

  const frag = document.createDocumentFragment();
  const lines = norm.split("\n");
  for (let i = 0; i < lines.length; i++) {
    if (i > 0) frag.appendChild(document.createElement("br"));
    if (lines[i].length > 0) frag.appendChild(document.createTextNode(lines[i]));
  }
  const marker = document.createElement("span");
  marker.id = "_sn_paste_m_" + Date.now();
  frag.appendChild(marker);

  range.insertNode(frag);
  if (marker.parentNode) {
    if (typeof marker.scrollIntoView === "function") {
      marker.scrollIntoView({ block: "nearest", inline: "nearest" });
    }
    const nextRange = document.createRange();
    nextRange.setStartBefore(marker);
    nextRange.collapse(true);
    sel.removeAllRanges();
    sel.addRange(nextRange);
    marker.remove();
  }
  normalizeEditorDom(editorEl, true);
  editorEl.dispatchEvent(new Event("input", { bubbles: true }));
}

function deleteSelectionInEditor(editorEl) {
  if (!editorEl) return;
  editorEl.focus({ preventScroll: true });
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return;
  const range = sel.getRangeAt(0);
  if (!editorEl.contains(range.commonAncestorContainer)) return;
  editorEl._history?.record(true);
  range.deleteContents();
  normalizeEditorDom(editorEl, true);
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
      if (node.nodeType === Node.ELEMENT_NODE) {
        const tag = node.tagName;
        const isBlock = (tag === "DIV" || tag === "P" || tag === "LI");
        if (isBlock && node !== containerEl && node.previousSibling && node.previousSibling.nodeName !== "BR") {
          total += 1;
        }
      }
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

function createHistoryManager(editorEl) {
  const MAX_HISTORY = 80;
  const undoStack = [];
  const redoStack = [];
  let lastPushTime = 0;
  const snap = () => ({
    html: editorEl.innerHTML,
    caret: getCaretOffsets(editorEl)
  });
  let committed = snap();

  return {
    reset: () => {
      undoStack.length = 0;
      redoStack.length = 0;
      committed = snap();
      lastPushTime = 0;
    },
    record: (force = false) => {
      const curHtml = editorEl.innerHTML;
      if (curHtml === committed.html) return;
      const now = Date.now();
      if (force || undoStack.length === 0 || (now - lastPushTime) >= 350) {
        undoStack.push(committed);
        if (undoStack.length > MAX_HISTORY) undoStack.shift();
        redoStack.length = 0;
        lastPushTime = now;
      }
      committed = snap();
    },
    undo: () => {
      if (undoStack.length === 0) return false;
      redoStack.push(snap());
      const prev = undoStack.pop();
      editorEl._applyingHistory = true;
      editorEl.innerHTML = prev.html;
      committed = prev;
      if (prev.caret) restoreCaretOffsets(editorEl, prev.caret);
      editorEl.dispatchEvent(new Event("input", { bubbles: true }));
      editorEl._applyingHistory = false;
      return true;
    },
    redo: () => {
      if (redoStack.length === 0) return false;
      undoStack.push(snap());
      const next = redoStack.pop();
      editorEl._applyingHistory = true;
      editorEl.innerHTML = next.html;
      committed = next;
      if (next.caret) restoreCaretOffsets(editorEl, next.caret);
      editorEl.dispatchEvent(new Event("input", { bubbles: true }));
      editorEl._applyingHistory = false;
      return true;
    }
  };
}

const FORMAT_TAG_BY_CMD = {
  bold: "STRONG",
  italic: "EM",
  underline: "U"
};

function _findAncestorTag(node, editorEl, tagNames) {
  let cur = node && node.nodeType === Node.TEXT_NODE ? node.parentElement : node;
  while (cur && cur !== editorEl) {
    if (cur.nodeType === Node.ELEMENT_NODE && tagNames.has(cur.tagName.toUpperCase())) return cur;
    cur = cur.parentElement;
  }
  return null;
}

function queryEditorFormatState(editorEl, cmd) {
  if (!editorEl || !cmd || cmd === "insertCheckbox") return false;
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return false;
  const range = sel.getRangeAt(0);
  if (!editorEl.contains(range.startContainer)) return false;
  const targetNode = (!range.collapsed && range.startContainer.nodeType === Node.TEXT_NODE && range.startOffset >= (range.startContainer.nodeValue?.length || 0) && range.endOffset > 0)
    ? range.endContainer
    : range.startContainer;
  if (cmd === "insertUnorderedList") {
    return !!_findAncestorTag(targetNode, editorEl, new Set(["UL"]));
  }
  const tag = FORMAT_TAG_BY_CMD[cmd];
  if (!tag) return false;
  const matchSet = tag === "STRONG" ? new Set(["STRONG", "B"]) : tag === "EM" ? new Set(["EM", "I"]) : new Set(["U"]);
  return !!_findAncestorTag(targetNode, editorEl, matchSet);
}

function updateFmtBarState(barEl, editorEl) {
  if (!barEl) return;
  barEl.querySelectorAll(".fmt-btn[data-cmd]").forEach(btn => {
    const cmd = btn.getAttribute("data-cmd");
    btn.classList.toggle("active", queryEditorFormatState(editorEl, cmd));
  });
}

function _unwrapElement(el) {
  const parent = el.parentNode;
  if (!parent) return;
  while (el.firstChild) parent.insertBefore(el.firstChild, el);
  parent.removeChild(el);
}

function _toggleInlineRangeFormat(editorEl, tagName) {
  const sr = _ensureEditorRange(editorEl);
  if (!sr) return;
  const { sel, range } = sr;
  const matchSet = tagName === "STRONG" ? new Set(["STRONG", "B"]) : tagName === "EM" ? new Set(["EM", "I"]) : new Set(["U"]);
  const activeAncestor = _findAncestorTag(range.startContainer, editorEl, matchSet);
  const saved = getCaretOffsets(editorEl);

  if (activeAncestor) {
    _unwrapElement(activeAncestor);
    normalizeEditorDom(editorEl, false);
    if (saved) restoreCaretOffsets(editorEl, saved);
    return;
  }

  const el = document.createElement(tagName.toLowerCase());
  if (range.collapsed) {
    el.appendChild(document.createTextNode("\u200B"));
    range.insertNode(el);
    const nextR = document.createRange();
    nextR.setStart(el.firstChild, 1);
    nextR.collapse(true);
    sel.removeAllRanges();
    sel.addRange(nextR);
  } else {
    const frag = range.extractContents();
    el.appendChild(frag);
    range.insertNode(el);
    normalizeEditorDom(editorEl, false);
    if (saved) restoreCaretOffsets(editorEl, saved);
  }
}

function _toggleListRangeFormat(editorEl) {
  const sr = _ensureEditorRange(editorEl);
  if (!sr) return;
  const { range } = sr;
  const ul = _findAncestorTag(range.startContainer, editorEl, new Set(["UL"]));
  const saved = getCaretOffsets(editorEl);

  if (ul) {
    const frag = document.createDocumentFragment();
    const items = Array.from(ul.children).filter(c => c.tagName === "LI");
    items.forEach((li, idx) => {
      if (idx > 0) frag.appendChild(document.createElement("br"));
      while (li.firstChild) frag.appendChild(li.firstChild);
    });
    ul.parentNode.replaceChild(frag, ul);
    normalizeEditorDom(editorEl, false);
    if (saved) restoreCaretOffsets(editorEl, saved);
    return;
  }

  const newUl = document.createElement("ul");
  if (range.collapsed) {
    const li = document.createElement("li");
    li.appendChild(document.createTextNode("\u200B"));
    newUl.appendChild(li);
    range.insertNode(newUl);
    const sel = window.getSelection();
    const nextR = document.createRange();
    nextR.setStart(li.firstChild, 1);
    nextR.collapse(true);
    sel.removeAllRanges();
    sel.addRange(nextR);
  } else {
    const frag = range.extractContents();
    const tmp = document.createElement("div");
    tmp.appendChild(frag);
    const parts = tmp.innerHTML.split(/<br\s*\/?>/i);
    parts.forEach(part => {
      const li = document.createElement("li");
      li.innerHTML = part || "";
      newUl.appendChild(li);
    });
    range.insertNode(newUl);
    normalizeEditorDom(editorEl, false);
    if (saved) restoreCaretOffsets(editorEl, saved);
  }
}

function _indentListItem(editorEl, outdent) {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return false;
  const li = _findAncestorTag(sel.anchorNode, editorEl, new Set(["LI"]));
  if (!li) return false;
  const saved = getCaretOffsets(editorEl);
  if (outdent) {
    const parentUl = li.parentElement;
    const outerLi = parentUl?.parentElement;
    if (outerLi && outerLi.tagName === "LI" && outerLi.parentElement) {
      outerLi.parentElement.insertBefore(li, outerLi.nextSibling);
      if (parentUl.children.length === 0) parentUl.remove();
      if (saved) restoreCaretOffsets(editorEl, saved);
      return true;
    }
    return false;
  }
  const prevLi = li.previousElementSibling;
  if (prevLi && prevLi.tagName === "LI") {
    let subUl = prevLi.querySelector(":scope > ul");
    if (!subUl) {
      subUl = document.createElement("ul");
      prevLi.appendChild(subUl);
    }
    subUl.appendChild(li);
    if (saved) restoreCaretOffsets(editorEl, saved);
    return true;
  }
  return false;
}

function applyEditorFormat(cmd, editorEl, barEl) {
  if (!editorEl || !cmd) return;
  try {
    editorEl.focus({ preventScroll: true });
    if (cmd === "insertCheckbox") {
      insertPlainTextAtCaret(editorEl, "[ ] ");
    } else if (cmd === "insertUnorderedList") {
      editorEl._history?.record(true);
      _toggleListRangeFormat(editorEl);
      editorEl.dispatchEvent(new Event("input", { bubbles: true }));
    } else if (FORMAT_TAG_BY_CMD[cmd]) {
      editorEl._history?.record(true);
      _toggleInlineRangeFormat(editorEl, FORMAT_TAG_BY_CMD[cmd]);
      editorEl.dispatchEvent(new Event("input", { bubbles: true }));
    }
    updateFmtBarState(barEl, editorEl);
  } catch (err) {
    reportEditorError("applyEditorFormat:" + cmd, err);
  }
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
  editor._isComposing = false;
  editor._applyingHistory = false;
  if (!editor._history) editor._history = createHistoryManager(editor);
  const syncCaret = () => {
    if (editor._isComposing) return;
    const off = getCaretOffsets(editor);
    if (off) {
      editor._savedCaret = off;
      if (opts.onCaretChange) opts.onCaretChange(off);
    }
    if (opts.onFmtState) opts.onFmtState(editor);
  };

  editor.addEventListener("input", () => {
    if (!editor._applyingHistory && !editor._isComposing) {
      editor._history.record(false);
    }
  });

  editor.addEventListener("compositionstart", () => {
    editor._isComposing = true;
  });
  editor.addEventListener("compositionend", () => {
    editor._isComposing = false;
    syncCaret();
    if (opts.onCompositionEnd) opts.onCompositionEnd(editor);
  });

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
    if (editor._isComposing) return;
    const mod = e.ctrlKey || e.metaKey;
    const k = e.key.toLowerCase();
    const doFormat = opts.onFormat || ((cmd, ed) => applyEditorFormat(cmd, ed, opts.barEl || null));
    if (mod && !e.shiftKey && k === "z") {
      if (editor._history && editor._history.undo()) {
        e.preventDefault();
        syncCaret();
      }
    } else if (mod && (k === "y" || (e.shiftKey && k === "z"))) {
      if (editor._history && editor._history.redo()) {
        e.preventDefault();
        syncCaret();
      }
    } else if (mod && !e.shiftKey && k === "b") {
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
      const li = sel && sel.rangeCount > 0 ? _findAncestorTag(sel.anchorNode, editor, new Set(["LI"])) : null;
      if (li) {
        e.preventDefault();
        editor._history?.record(true);
        if (_indentListItem(editor, e.shiftKey)) {
          editor.dispatchEvent(new Event("input", { bubbles: true }));
        }
      }
    } else if (e.key === "Enter" && !e.shiftKey) {
      const sel = window.getSelection();
      if (sel && sel.rangeCount > 0 && sel.isCollapsed) {
        const li = _findAncestorTag(sel.anchorNode, editor, new Set(["LI"]));
        if (li && (li.textContent || "").replace(/\u200B/g, "").trim() === "" && !li.querySelector("ul, ol")) {
          e.preventDefault();
          editor._history?.record(true);
          const ul = li.parentElement;
          const br = document.createElement("br");
          if (ul && ul.parentNode) {
            if (li.nextElementSibling) {
              const tailUl = document.createElement(ul.tagName.toLowerCase());
              while (li.nextElementSibling) tailUl.appendChild(li.nextElementSibling);
              ul.parentNode.insertBefore(tailUl, ul.nextSibling);
            }
            ul.parentNode.insertBefore(br, ul.nextSibling);
            li.remove();
            if (ul.children.length === 0) ul.remove();
            const nr = document.createRange();
            nr.setStartAfter(br);
            nr.collapse(true);
            sel.removeAllRanges();
            sel.addRange(nr);
            editor.dispatchEvent(new Event("input", { bubbles: true }));
          }
        }
      }
    } else if (e.key === "Backspace") {
      const sel = window.getSelection();
      if (sel && sel.rangeCount > 0 && sel.isCollapsed) {
        const range = sel.getRangeAt(0);
        const li = _findAncestorTag(range.startContainer, editor, new Set(["LI"]));
        if (li) {
          const checkR = document.createRange();
          checkR.selectNodeContents(li);
          checkR.setEnd(range.startContainer, range.startOffset);
          if (checkR.toString().replace(/\u200B/g, "") === "") {
            e.preventDefault();
            editor._history?.record(true);
            const ul = li.parentElement;
            if (ul && ul.parentNode) {
              const br = document.createElement("br");
              const frag = document.createDocumentFragment();
              if (li.previousElementSibling) frag.appendChild(br);
              while (li.firstChild) frag.appendChild(li.firstChild);
              const firstInserted = frag.firstChild;
              if (!li.previousElementSibling) {
                ul.parentNode.insertBefore(frag, ul);
              } else {
                const tailUl = document.createElement(ul.tagName.toLowerCase());
                while (li.nextElementSibling) tailUl.appendChild(li.nextElementSibling);
                if (tailUl.children.length > 0) ul.parentNode.insertBefore(tailUl, ul.nextSibling);
                ul.parentNode.insertBefore(frag, ul.nextSibling);
              }
              li.remove();
              if (ul.children.length === 0) ul.remove();
              if (firstInserted) {
                const nr = document.createRange();
                if (firstInserted.nodeName === "BR") nr.setStartAfter(firstInserted);
                else nr.setStart(firstInserted, 0);
                nr.collapse(true);
                sel.removeAllRanges();
                sel.addRange(nr);
              }
              editor.dispatchEvent(new Event("input", { bubbles: true }));
            }
          }
        }
      }
    } else if (!mod && e.key.length === 1) {
      // Link boundary guard: if caret is at the very end of an <a>, step outside so new text doesn't stick to the link
      const sel = window.getSelection();
      if (sel && sel.rangeCount > 0 && sel.isCollapsed) {
        const r = sel.getRangeAt(0);
        const anchorEl = _findAncestorTag(r.startContainer, editor, new Set(["A"]));
        if (anchorEl && anchorEl.parentNode) {
          const tailR = document.createRange();
          tailR.selectNodeContents(anchorEl);
          tailR.setStart(r.startContainer, r.startOffset);
          if (tailR.toString() === "") {
            const sp = document.createTextNode("");
            anchorEl.parentNode.insertBefore(sp, anchorEl.nextSibling);
            const nr = document.createRange();
            nr.setStart(sp, 0);
            nr.collapse(true);
            sel.removeAllRanges();
            sel.addRange(nr);
          }
        }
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
  let pendingExternalNote = null;
  const prevScroll = scrollEl ? (scrollEl.scrollTop || opts.fallbackScrollTop || 0) : 0;

  viewEl.style.display = "none";
  const editor = document.createElement("div");
  editor.className = opts.editorClass || "note-editor";
  editor.contentEditable = "true";
  editor.spellcheck = false;
  editor.innerHTML = (note.html && hasRichFormatting(note.html))
    ? sanitizeRichHtml(note.html)
    : plainTextToEditHtml(note.text || "");
  normalizeEditorDom(editor, false);

  if (opts.beforeEl && opts.beforeEl.parentNode === hostEl) {
    hostEl.insertBefore(editor, opts.beforeEl);
  } else {
    hostEl.appendChild(editor);
  }

  const flushModel = (preserveCaret = true) => {
    clearTimeout(syncTimer);
    syncTimer = 0;
    if (!editor.parentNode || editor._isComposing) return;
    try {
      normalizeEditorDom(editor, preserveCaret);
      const cleanHtml = sanitizeRichHtml(editor.innerHTML);
      note.text = htmlToPlainText(cleanHtml);
      if (hasRichFormatting(cleanHtml)) note.html = cleanHtml;
      else delete note.html;
      if (snapOf(note) !== beforeSnap) note.updatedAt = Date.now();
    } catch (err) {
      reportEditorError("flushModel", err);
    }
  };

  const syncCaret = attachRichEditorBehavior(editor, {
    barEl: opts.barEl || null,
    onImagePaste: opts.onImagePaste,
    onCaretChange: opts.onCaretChange,
    onFocus: opts.onFocus,
    onFmtState: opts.onFmtState,
    onFormat: opts.onFormat,
    onCompositionEnd: () => {
      dirty = true;
      clearTimeout(syncTimer);
      syncTimer = setTimeout(flushModel, 140);
      if (opts.onChange) opts.onChange(note, editor);
      if (opts.onSaveSchedule) opts.onSaveSchedule();
      if (pendingExternalNote && !session.isDirty()) {
        const ext = pendingExternalNote;
        pendingExternalNote = null;
        session.syncFromNote(ext);
      }
    },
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
    if (editor._isComposing) {
      if (opts.onChange) opts.onChange(note, editor);
      return;
    }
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
      if (newNote.updatedAt && note.updatedAt && newNote.updatedAt < note.updatedAt) return;
      if (editor._isComposing) {
        pendingExternalNote = newNote;
        return;
      }
      pendingExternalNote = null;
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
      normalizeEditorDom(editor, false);
      editor._history?.reset();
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
        if (!isAbort) flushModel(false);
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
