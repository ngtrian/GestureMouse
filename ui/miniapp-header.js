(() => {
  const wv = window.chrome && window.chrome.webview;
  const post = (obj) => {
    if (wv) wv.postMessage(obj);
  };

  const el = {
    hdrBar: document.getElementById("hdrBar"),
    btnBack: document.getElementById("btnBack"),
    btnFwd: document.getElementById("btnFwd"),
    btnReload: document.getElementById("btnReload"),
    titlePill: document.getElementById("titlePill"),
    pillIcon: document.getElementById("pillIcon"),
    pillTitle: document.getElementById("pillTitle"),
    btnPillMenu: document.getElementById("btnPillMenu"),
    btnPin: document.getElementById("btnPin"),
    btnMore: document.getElementById("btnMore")
  };

  function renderIcon(favicon, title) {
    el.pillIcon.innerHTML = "";
    const initial = (title || "?").trim().charAt(0).toUpperCase() || "?";
    if (favicon) {
      const img = document.createElement("img");
      img.src = favicon;
      img.alt = "";
      img.onerror = () => {
        el.pillIcon.textContent = initial;
      };
      el.pillIcon.appendChild(img);
    } else {
      el.pillIcon.textContent = initial;
    }
  }

  el.btnBack.addEventListener("click", () => post({ action: "back" }));
  el.btnFwd.addEventListener("click", () => post({ action: "forward" }));
  el.btnReload.addEventListener("click", () => post({ action: "reload" }));
  el.btnPin.addEventListener("click", () => post({ action: "togglePin" }));
  el.btnMore.addEventListener("click", () => post({ action: "menu" }));
  el.btnPillMenu.addEventListener("click", (e) => {
    e.stopPropagation();
    post({ action: "menu" });
  });

  // Drag window when pressing on header empty space or title pill
  el.hdrBar.addEventListener("mousedown", (e) => {
    if (e.button !== 0) return;
    if (e.target.closest("button")) return;
    post({ action: "drag" });
  });

  if (wv) {
    wv.addEventListener("message", (event) => {
      const data = event.data;
      if (!data || data.type !== "headerState") return;
      el.pillTitle.textContent = data.title || "Mini App";
      el.btnPin.classList.toggle("active", !!data.alwaysOnTop);
      renderIcon(data.favicon || "", data.title || "");
    });
  }

  post({ action: "ready" });
})();
