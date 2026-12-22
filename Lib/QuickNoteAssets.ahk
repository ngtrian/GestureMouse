; ========================================================
; QuickNoteAssets.ahk - Tài nguyên UI dùng chung & FileInstall cho Quick Note
; ========================================================

SN_GetSharedCtxMenuCss() {
    return '
(
.sn-ctx-menu {
  position: fixed;
  min-width: 162px;
  background: var(--menu-bg);
  border: 1px solid var(--border);
  border-radius: 9px;
  box-shadow: 0 8px 22px rgba(0, 0, 0, 0.22);
  padding: 5px;
  z-index: 95;
  display: none;
  flex-direction: column;
  gap: 2px;
}
.sn-ctx-menu.open { display: flex; }
.sn-ctx-fmt {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 3px;
  padding: 2px 2px 4px 2px;
}
.sn-ctx-sep {
  height: 1px;
  background: var(--border);
  margin: 2px 3px;
}
.sn-ctx-item {
  border: none;
  background: transparent;
  color: var(--text);
  font-family: inherit;
  font-size: 12px;
  padding: 6px 8px;
  border-radius: 6px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  cursor: pointer;
  text-align: left;
}
.sn-ctx-item:hover:not(:disabled) { background: var(--hover); }
.sn-ctx-item:disabled { opacity: 0.42; cursor: default; }
.sn-ctx-k { font-size: 10.5px; color: var(--muted); }
)'
}

SN_EnsureNoteEditorAssets() {
    global AppVersion
    ver := IsSet(AppVersion) ? AppVersion : "dev"
    uiDir := EnvGet("LOCALAPPDATA") . "\GestureMouse\ui_v" . ver . "\ui"
    DirCreate(uiDir)
    FileInstall("ui\note-editor.css", uiDir . "\note-editor.css", 1)
    FileInstall("ui\note-editor.js",  uiDir . "\note-editor.js",  1)
    FileInstall("ui\quicknote.html",  uiDir . "\quicknote.html",  1)
    FileInstall("ui\quicknote-popout.html", uiDir . "\quicknote-popout.html", 1)
    return uiDir
}

SN_LoadNoteEditorAsset(filename) {
    localPath := A_ScriptDir . "\ui\" . filename
    if (!FileExist(localPath) && A_IsCompiled) {
        uiDir := SN_EnsureNoteEditorAssets()
        localPath := uiDir . "\" . filename
    }
    if (FileExist(localPath))
        return FileRead(localPath, "UTF-8")
    return ""
}

SN_GetSharedNoteEditorCss() {
    return "`n" . SN_LoadNoteEditorAsset("note-editor.css") . "`n"
}

SN_GetSharedNoteEditorJs() {
    return "`n" . SN_LoadNoteEditorAsset("note-editor.js") . "`n"
}

SN_GetSharedKeepThumbsCss() {
    return '
(
.keep-row {
  display: grid;
  gap: 2px;
  width: 100%;
}
.keep-row.cols-1 { grid-template-columns: 1fr; }
.keep-row.cols-2 { grid-template-columns: repeat(2, 1fr); }
.keep-row.cols-3 { grid-template-columns: repeat(3, 1fr); }
.keep-row.cols-4 { grid-template-columns: repeat(4, 1fr); }
.keep-row.cols-5 { grid-template-columns: repeat(5, 1fr); }
.keep-row.cols-6 { grid-template-columns: repeat(6, 1fr); }
.thumb-item {
  position: relative;
  overflow: hidden;
  background: rgba(128,128,128,0.10);
  cursor: zoom-in;
  width: 100%;
}
.note-thumbs .keep-row.cols-1 .thumb-item {
  height: auto;
  max-height: 280px;
}
.note-thumbs .keep-row.cols-1 .thumb-item img {
  height: auto;
  max-height: 280px;
  object-fit: contain;
}
.note-thumbs .keep-row:not(.cols-1) .thumb-item {
  aspect-ratio: 4 / 3;
  max-height: 210px;
}
.note-thumbs .keep-row.cols-4 .thumb-item,
.note-thumbs .keep-row.cols-5 .thumb-item,
.note-thumbs .keep-row.cols-6 .thumb-item {
  aspect-ratio: 1 / 1;
  max-height: 170px;
}
.thumb-item img {
  display: block;
  width: 100%;
  height: 100%;
  object-fit: cover;
  object-position: center 22%;
  transition: transform 0.16s ease;
}
.thumb-item:hover img { transform: scale(1.02); }
.thumb-del {
  position: absolute;
  top: 4px;
  right: 4px;
  width: 20px;
  height: 20px;
  border-radius: 50%;
  border: none;
  background: rgba(0,0,0,0.68);
  color: #fff;
  font-size: 13px;
  line-height: 1;
  display: flex;
  align-items: center;
  justify-content: center;
  cursor: pointer;
  padding: 0;
  z-index: 2;
}
.thumb-del:hover { background: #ef4444; }
)'
}

SN_GetSharedImageJs() {
    return '
(
const pendingImgUrls = Object.create(null);
function getNoteImgSrc(fileName) {
  return pendingImgUrls[fileName] || ("https://sn-images.local/" + encodeURIComponent(fileName));
}
function hasNoteContent(n) {
  return !!n && (((n.text || "").trim() !== "") || (Array.isArray(n.images) && n.images.length > 0));
}
async function compressAndSaveImage(fileOrBlob) {
  if (!fileOrBlob) return null;
  let bmp = null;
  try {
    bmp = await createImageBitmap(fileOrBlob);
  } catch {
    return null;
  }
  const maxDim = 1280;
  let w = bmp.width, h = bmp.height;
  if (w > maxDim || h > maxDim) {
    const scale = Math.min(maxDim / w, maxDim / h);
    w = Math.max(1, Math.round(w * scale));
    h = Math.max(1, Math.round(h * scale));
  }
  const canvas = document.createElement("canvas");
  canvas.width = w;
  canvas.height = h;
  const ctx = canvas.getContext("2d");
  ctx.drawImage(bmp, 0, 0, w, h);
  if (bmp.close) bmp.close();

  let dataUrl = "";
  let ext = "webp";
  try {
    dataUrl = canvas.toDataURL("image/webp", 0.82);
    if (!dataUrl.startsWith("data:image/webp")) {
      dataUrl = canvas.toDataURL("image/png");
      ext = "png";
    }
  } catch {
    return null;
  }
  const fileName = "img_" + Date.now() + "_" + Math.random().toString(36).slice(2, 6) + "." + ext;
  pendingImgUrls[fileName] = dataUrl;
  post({ action: "saveImage", fileName, dataUrl });
  return fileName;
}
function getKeepRowSizes(count, maxPerRow = 3) {
  if (count <= 0) return [];
  if (count <= maxPerRow) return [count];
  if (maxPerRow <= 3) {
    if (count === 4) return [2, 2];
    if (count === 5) return [2, 3];
  }
  const rows = [];
  let rem = count;
  while (rem > 0) {
    if (maxPerRow <= 3 && rem === 4) { rows.push(2, 2); break; }
    if (maxPerRow <= 3 && rem === 5) { rows.push(2, 3); break; }
    const take = Math.min(maxPerRow, rem);
    rows.push(take);
    rem -= take;
  }
  return rows;
}
function buildKeepThumbsDom(container, images, editable, onRemove, maxPerRow, onImgClick, onImgLoad) {
  container.innerHTML = "";
  if (!Array.isArray(images) || images.length === 0) return;
  const rowSizes = getKeepRowSizes(images.length, maxPerRow || 3);
  let cursor = 0;
  rowSizes.forEach(cols => {
    const row = document.createElement("div");
    row.className = "keep-row cols-" + cols;
    for (let c = 0; c < cols && cursor < images.length; c++, cursor++) {
      const idx = cursor;
      const fn = images[idx];
      const item = document.createElement("div");
      item.className = "thumb-item";
      const img = document.createElement("img");
      img.loading = "lazy";
      img.dataset.fn = fn;
      img.dataset.imgIdx = String(idx);
      img.src = getNoteImgSrc(fn);
      img.alt = "";
      if (onImgLoad) img.addEventListener("load", onImgLoad);
      if (onImgClick) {
        img.addEventListener("click", (e) => {
          e.stopPropagation();
          onImgClick(images, idx);
        });
      }
      item.appendChild(img);
      if (editable) {
        const del = document.createElement("button");
        del.type = "button";
        del.className = "thumb-del";
        del.innerHTML = "&times;";
        del.addEventListener("mousedown", (e) => e.preventDefault());
        del.addEventListener("click", (e) => {
          e.stopPropagation();
          onRemove && onRemove(idx);
        });
        item.appendChild(del);
      }
      row.appendChild(item);
    }
    container.appendChild(row);
  });
}
)'
}

SN_GetSharedLightboxCss() {
    return '
(
.sn-lightbox {
  position: fixed;
  inset: 0;
  z-index: 200;
  background: rgba(0,0,0,0.82);
  display: none;
  align-items: center;
  justify-content: center;
  padding: 18px;
}
.sn-lightbox.open { display: flex; }
.sn-lightbox img {
  max-width: 100%;
  max-height: 100%;
  border-radius: 8px;
  box-shadow: 0 12px 36px rgba(0,0,0,0.45);
  object-fit: contain;
}
.sn-lightbox-actions {
  position: absolute;
  top: 10px;
  right: 12px;
  display: flex;
  align-items: center;
  gap: 6px;
}
.sn-lightbox-btn {
  width: 28px;
  height: 28px;
  border-radius: 50%;
  border: none;
  background: rgba(255,255,255,0.16);
  color: #fff;
  font-size: 18px;
  line-height: 1;
  cursor: pointer;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 0;
  transition: background 0.14s ease, color 0.14s ease;
}
.sn-lightbox-btn:hover { background: rgba(255,255,255,0.28); }
.sn-lightbox-btn svg { width: 14px; height: 14px; }
.sn-lightbox-btn.copied {
  background: rgba(34, 197, 94, 0.85);
  color: #fff;
}
.sn-lightbox-counter {
  position: absolute;
  top: 12px;
  left: 12px;
  z-index: 2;
  padding: 4px 10px;
  border-radius: 999px;
  background: rgba(0, 0, 0, 0.45);
  color: rgba(255, 255, 255, 0.92);
  font-size: 11px;
  font-weight: 600;
  letter-spacing: 0.2px;
  user-select: none;
  display: none;
}
.sn-lightbox.has-multi .sn-lightbox-counter { display: block; }
.sn-lightbox-nav {
  position: absolute;
  top: 50%;
  transform: translateY(-50%);
  z-index: 2;
  width: 32px;
  height: 32px;
  border-radius: 50%;
  border: none;
  background: rgba(255,255,255,0.16);
  color: #fff;
  cursor: pointer;
  display: none;
  align-items: center;
  justify-content: center;
  padding: 0;
  transition: background 0.14s ease, transform 0.14s ease;
}
.sn-lightbox.has-multi .sn-lightbox-nav { display: flex; }
.sn-lightbox-nav:hover { background: rgba(255,255,255,0.3); }
.sn-lightbox-nav.prev { left: 10px; }
.sn-lightbox-nav.next { right: 10px; }
.sn-lightbox-nav svg { width: 16px; height: 16px; }
)'
}

SN_GetSharedLightboxHtml() {
    return '
(
<div class="sn-lightbox" id="snLightbox">
  <div class="sn-lightbox-counter" id="snLightboxCounter"></div>
  <div class="sn-lightbox-actions">
    <button type="button" class="sn-lightbox-btn" id="snLightboxCopyBtn" title="Copy image"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg></button>
    <button type="button" class="sn-lightbox-btn" id="snLightboxClose">&times;</button>
  </div>
  <button type="button" class="sn-lightbox-nav prev" id="snLightboxPrev"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 18 9 12 15 6"/></svg></button>
  <img id="snLightboxImg" alt="" />
  <button type="button" class="sn-lightbox-nav next" id="snLightboxNext"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><polyline points="9 18 15 12 9 6"/></svg></button>
</div>
)'
}

SN_GetSharedLightboxJs() {
    return '
(
const snLightbox = document.getElementById("snLightbox");
const snLightboxImg = document.getElementById("snLightboxImg");
const snLightboxCounter = document.getElementById("snLightboxCounter");
const snLightboxPrev = document.getElementById("snLightboxPrev");
const snLightboxNext = document.getElementById("snLightboxNext");
const snLightboxCopyBtn = document.getElementById("snLightboxCopyBtn");
const snLightboxClose = document.getElementById("snLightboxClose");
let lightboxCopyTimer = 0;
let lightboxImages = [];
let lightboxIndex = 0;
const COPY_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="13" height="13" rx="2"/><path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1"/></svg>';
const CHECK_ICON_SVG = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"/></svg>';
function copyImageElementToClipboard(imgEl) {
  if (!imgEl || !imgEl.naturalWidth) return false;
  try {
    const canvas = document.createElement("canvas");
    canvas.width = imgEl.naturalWidth;
    canvas.height = imgEl.naturalHeight;
    canvas.getContext("2d").drawImage(imgEl, 0, 0);
    const dataUrl = canvas.toDataURL("image/png");
    post({ action: "copyImage", dataUrl });
    return true;
  } catch {
    const fn = imgEl.dataset?.fn || "";
    if (fn) {
      post({ action: "readImageForCopy", fileName: fn });
      return true;
    }
    return false;
  }
}
function flashLightboxCopyOk() {
  snLightboxCopyBtn.classList.add("copied");
  snLightboxCopyBtn.innerHTML = CHECK_ICON_SVG;
  clearTimeout(lightboxCopyTimer);
  lightboxCopyTimer = setTimeout(() => {
    snLightboxCopyBtn.classList.remove("copied");
    snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  }, 1200);
}
function copyLightboxImage() {
  copyImageElementToClipboard(snLightboxImg);
}
function renderLightboxImage() {
  if (!lightboxImages.length) return;
  const fn = lightboxImages[lightboxIndex] || "";
  const src = getNoteImgSrc(fn);
  if (!src) return;
  clearTimeout(lightboxCopyTimer);
  snLightboxCopyBtn.classList.remove("copied");
  snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  snLightboxImg.dataset.fn = fn;
  snLightboxImg.src = src;
  const multi = lightboxImages.length > 1;
  snLightbox.classList.toggle("has-multi", multi);
  snLightboxCounter.textContent = multi ? ((lightboxIndex + 1) + " / " + lightboxImages.length) : "";
}
function openLightbox(imagesOrSrc, indexOrFn) {
  if (Array.isArray(imagesOrSrc)) {
    lightboxImages = imagesOrSrc.slice();
    const len = lightboxImages.length;
    if (!len) return;
    lightboxIndex = Math.max(0, Math.min(len - 1, Number(indexOrFn) || 0));
    renderLightboxImage();
    snLightbox.classList.add("open");
    return;
  }
  if (!imagesOrSrc) return;
  lightboxImages = [];
  lightboxIndex = 0;
  snLightbox.classList.remove("has-multi");
  snLightboxCounter.textContent = "";
  snLightboxCopyBtn.classList.remove("copied");
  snLightboxCopyBtn.innerHTML = COPY_ICON_SVG;
  snLightboxImg.dataset.fn = indexOrFn || "";
  snLightboxImg.src = imagesOrSrc;
  snLightbox.classList.add("open");
}
function stepLightbox(delta) {
  const len = lightboxImages.length;
  if (len <= 1) return;
  lightboxIndex = (lightboxIndex + delta + len) % len;
  renderLightboxImage();
}
function closeLightbox() {
  snLightbox.classList.remove("open", "has-multi");
  snLightboxImg.src = "";
  lightboxImages = [];
  lightboxIndex = 0;
  snLightboxCounter.textContent = "";
}
snLightboxPrev.addEventListener("click", (e) => {
  e.stopPropagation();
  stepLightbox(-1);
});
snLightboxNext.addEventListener("click", (e) => {
  e.stopPropagation();
  stepLightbox(1);
});
snLightboxCopyBtn.addEventListener("click", (e) => {
  e.stopPropagation();
  copyLightboxImage();
});
snLightboxClose.addEventListener("click", (e) => {
  e.stopPropagation();
  closeLightbox();
});
snLightbox.addEventListener("click", (e) => {
  if (e.target === snLightbox) closeLightbox();
});
)'
}
