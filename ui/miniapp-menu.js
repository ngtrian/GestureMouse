(() => {
  const wv = window.chrome && window.chrome.webview;
  const post = (obj) => {
    if (wv) wv.postMessage(obj);
  };

  const el = {
    btnSizeSmall: document.getElementById("btnSizeSmall"),
    btnSizeMed: document.getElementById("btnSizeMed"),
    btnSizeLarge: document.getElementById("btnSizeLarge"),
    btnViewMode: document.getElementById("btnViewMode"),
    lblViewMode: document.getElementById("lblViewMode"),
    valViewMode: document.getElementById("valViewMode"),
    viewSubmenu: document.getElementById("viewSubmenu"),
    vmAuto: document.getElementById("vmAuto"),
    vmMobile: document.getElementById("vmMobile"),
    vmDesktop: document.getElementById("vmDesktop"),
    lblVmAuto: document.getElementById("lblVmAuto"),
    lblVmMobile: document.getElementById("lblVmMobile"),
    lblVmDesktop: document.getElementById("lblVmDesktop"),
    btnFullscreen: document.getElementById("btnFullscreen"),
    lblFullscreen: document.getElementById("lblFullscreen"),
    btnAlwaysOnTop: document.getElementById("btnAlwaysOnTop"),
    lblAlwaysOnTop: document.getElementById("lblAlwaysOnTop"),
    btnPinTray: document.getElementById("btnPinTray"),
    lblPinTray: document.getElementById("lblPinTray"),
    btnOpenBrowser: document.getElementById("btnOpenBrowser"),
    lblOpenBrowser: document.getElementById("lblOpenBrowser"),
    btnCopyUrl: document.getElementById("btnCopyUrl"),
    lblCopyUrl: document.getElementById("lblCopyUrl"),
    btnCloseApp: document.getElementById("btnCloseApp"),
    lblCloseApp: document.getElementById("lblCloseApp")
  };

  function resizeToContent() {
    const measure = () => {
      const card = document.querySelector(".menu-card");
      if (card) {
        const h = Math.max(card.scrollHeight, Math.ceil(card.getBoundingClientRect().height));
        post({ action: "resizeMenu", height: h });
      }
    };
    requestAnimationFrame(measure);
    setTimeout(measure, 50);
  }

  document.querySelectorAll(".size-pill").forEach((btn) => {
    btn.addEventListener("click", () => {
      post({ action: "presetSize", size: btn.dataset.size });
    });
  });

  el.btnViewMode.addEventListener("click", () => {
    const isHidden = el.viewSubmenu.classList.toggle("hidden");
    el.btnViewMode.classList.toggle("open", !isHidden);
    resizeToContent();
  });

  document.querySelectorAll(".sub-item").forEach((btn) => {
    btn.addEventListener("click", () => {
      post({ action: "viewMode", mode: btn.dataset.mode });
    });
  });

  el.btnFullscreen.addEventListener("click", () => post({ action: "fullscreen" }));
  el.btnAlwaysOnTop.addEventListener("click", () => post({ action: "alwaysOnTop" }));
  el.btnPinTray.addEventListener("click", () => post({ action: "pinTray" }));
  el.btnOpenBrowser.addEventListener("click", () => post({ action: "openBrowser" }));
  el.btnCopyUrl.addEventListener("click", () => post({ action: "copyUrl" }));
  el.btnCloseApp.addEventListener("click", () => post({ action: "closeApp" }));

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") post({ action: "dismiss" });
  });

  if (wv) {
    wv.addEventListener("message", (event) => {
      const d = event.data;
      if (!d || d.type !== "menuState") return;
      document.documentElement.classList.toggle("dark", d.theme === "dark");
      const s = d.strings || {};
      el.btnSizeSmall.textContent = s.small || "Nhỏ";
      el.btnSizeMed.textContent = s.medium || "Vừa";
      el.btnSizeLarge.textContent = s.large || "Lớn";
      el.lblViewMode.textContent = s.viewMode || "Giao diện";
      el.lblVmAuto.textContent = s.viewAuto || "Tự động";
      el.lblVmMobile.textContent = s.viewMobile || "Điện thoại";
      el.lblVmDesktop.textContent = s.viewDesktop || "Máy tính";
      el.lblFullscreen.textContent = s.fullscreen || "Toàn màn hình";
      el.lblAlwaysOnTop.textContent = s.alwaysOnTop || "Ghim nổi trên cùng";
      el.lblPinTray.textContent = s.pinTray || "Thêm vào System Tray";
      el.lblOpenBrowser.textContent = s.openBrowser || "Mở bằng trình duyệt";
      el.lblCopyUrl.textContent = s.copyUrl || "Sao chép URL";
      el.lblCloseApp.textContent = s.close || "Đóng";

      el.btnSizeSmall.classList.toggle("active", d.sizePreset === "small");
      el.btnSizeMed.classList.toggle("active", d.sizePreset === "medium");
      el.btnSizeLarge.classList.toggle("active", d.sizePreset === "large");

      el.vmAuto.classList.toggle("checked", d.viewMode === "auto");
      el.vmMobile.classList.toggle("checked", d.viewMode === "mobile");
      el.vmDesktop.classList.toggle("checked", d.viewMode === "desktop");
      el.valViewMode.textContent =
        d.viewMode === "mobile"
          ? (s.viewMobile || "Điện thoại")
          : d.viewMode === "desktop"
          ? (s.viewDesktop || "Máy tính")
          : (s.viewAuto || "Tự động");

      el.btnFullscreen.classList.toggle("checked", !!d.isFullscreen);
      el.btnAlwaysOnTop.classList.toggle("checked", !!d.alwaysOnTop);
      el.btnPinTray.classList.toggle("checked", !!d.pinTray);

      el.viewSubmenu.classList.add("hidden");
      el.btnViewMode.classList.remove("open");
      resizeToContent();
    });
  }

  post({ action: "ready" });
})();
