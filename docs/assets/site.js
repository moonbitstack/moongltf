/* moongltf — shared sheet behaviour: lighting, time zone, copy, selection guard. */
(function () {
  "use strict";

  var THEME_KEY = "moongltf-theme";
  var TZ_KEY = "moongltf-tz";
  var MARK_KEY = "moongltf-mark";
  var root = document.documentElement;
  var listeners = [];

  function safeGet(key) {
    try {
      return window.sessionStorage.getItem(key);
    } catch (err) {
      return null;
    }
  }

  function safeSet(key, value) {
    try {
      window.sessionStorage.setItem(key, value);
    } catch (err) {
      /* storage can be unavailable under file:// or private policies */
    }
  }

  function safeRemove(key) {
    try {
      window.sessionStorage.removeItem(key);
    } catch (err) {
      /* ignore */
    }
  }

  var MARK_SRC = {
    a1: { light: "assets/logo.svg", dark: "assets/logo-dark.svg" },
    a2: { light: "assets/logo-a2.svg", dark: "assets/logo-a2-dark.svg" },
    c0: { light: "assets/logo-c0.svg", dark: "assets/logo-c0-dark.svg" }
  };
  var MARK_ICONS = {
    a1: "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 120 120' role='img' aria-label='moongltf'%3E %3Crect x='5.5' y='5.5' width='109' height='109' rx='24' fill='%23f6efdd'/%3E %3Cg stroke='%23f6efdd' stroke-width='3.4' stroke-linejoin='round'%3E %3Cpolygon points='60,13 25,54.5 25,80' fill='%2314395f'/%3E %3Cpolygon points='60,13 25,80 71,73.5' fill='%23247ba0'/%3E %3Cpolygon points='60,13 71,73.5 95,60' fill='%2314808c'/%3E %3Cpolygon points='71,73.5 95,60 60,107' fill='%23a03620'/%3E %3Cpolygon points='71,73.5 60,107 25,80' fill='%23c4432a'/%3E %3C/g%3E %3Crect x='5.5' y='5.5' width='109' height='109' rx='24' fill='none' stroke='%2314395f' stroke-width='4.5'/%3E %3C/svg%3E",
    a2: "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 120 120' role='img' aria-label='moongltf'%3E %3Crect x='5.5' y='5.5' width='109' height='109' rx='24' fill='%23f6efdd'/%3E %3Cpolygon points='60,13 25,54.5 25,80' fill='%2314395f' fill-opacity='.25'/%3E %3Cpolygon points='60,13 25,80 71,73.5' fill='%23247ba0' fill-opacity='.25'/%3E %3Cpolygon points='60,13 71,73.5 95,60' fill='%2314808c' fill-opacity='.25'/%3E %3Cpolygon points='71,73.5 95,60 60,107' fill='%23a03620' fill-opacity='.25'/%3E %3Cpolygon points='71,73.5 60,107 25,80' fill='%23c4432a' fill-opacity='.25'/%3E %3Cg fill='none' stroke='%2314395f' stroke-width='5' stroke-linecap='round'%3E %3Cpath d='M60 13L25 80M60 13L71 73.5M71 73.5L95 60M71 73.5L60 107M71 73.5L25 80'/%3E %3C/g%3E %3Cpath d='M60 13L95 60L60 107L25 80L25 54.5Z' fill='none' stroke='%2314395f' stroke-width='6.8' stroke-linejoin='round' stroke-linecap='round'/%3E %3Crect x='5.5' y='5.5' width='109' height='109' rx='24' fill='none' stroke='%2314395f' stroke-width='4.5'/%3E %3C/svg%3E",
    c0: "data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 120 120' role='img' aria-label='moongltf'%3E %3Crect x='5.5' y='5.5' width='109' height='109' rx='24' fill='%23f6efdd' stroke='%2314395f' stroke-width='4.5'/%3E %3Cpolygon points='60,18.43 95.62,39 60,59.57 24.38,39' fill='%2314808c'/%3E %3Cpolygon points='23.14,41.14 58.76,61.72 58.76,102.86 23.14,82.28' fill='%23247ba0'/%3E %3Cpolygon points='61.24,61.72 96.86,41.14 96.86,82.28 61.24,102.86' fill='%23c4432a'/%3E %3C/svg%3E"
  };
  var MARK_ODDS = { a1: 0.5, a2: 0.25, c0: 0.25 };

  function pickBrandMark() {
    var requested = null;
    try {
      requested = new URLSearchParams(window.location.search).get("mark");
    } catch (err) {
      requested = null;
    }
    if (requested === "a1" || requested === "a2" || requested === "c0") {
      return requested;
    }
    var stored = safeGet(MARK_KEY);
    if (stored === "a1" || stored === "a2" || stored === "c0") {
      return stored;
    }
    var roll = Math.random();
    var mark = roll < MARK_ODDS.a1 ? "a1" : roll < MARK_ODDS.a1 + MARK_ODDS.a2 ? "a2" : "c0";
    safeSet(MARK_KEY, mark);
    return mark;
  }

  function applyBrandMark() {
    var mark = pickBrandMark();
    var night = root.getAttribute("data-theme") === "dark";
    var src = MARK_SRC[mark][night ? "dark" : "light"];
    var marks = document.querySelectorAll('img[src^="assets/logo"]');
    Array.prototype.forEach.call(marks, function (img) {
      if (img.getAttribute("src") !== src) {
        img.setAttribute("src", src);
      }
    });
    var link = document.querySelector('link[rel="icon"]');
    if (link) {
      var icon = MARK_ICONS[mark];
      if (link.getAttribute("href") !== icon) {
        link.setAttribute("href", icon);
      }
    }
  }

  listeners.push(function () {
    applyBrandMark();
  });

  function navigationType() {
    try {
      var entries = performance.getEntriesByType("navigation");
      if (entries && entries.length && entries[0].type) {
        return entries[0].type;
      }
    } catch (err) {
      /* older engines */
    }
    return "navigate";
  }

  if (navigationType() === "reload") {
    safeRemove(THEME_KEY);
    safeRemove(TZ_KEY);
    safeRemove(MARK_KEY);
  }

  function localZone() {
    try {
      return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
    } catch (err) {
      return "UTC";
    }
  }

  function getZone() {
    return safeGet(TZ_KEY) || localZone();
  }

  function zoneHour(zone) {
    try {
      var parts = new Intl.DateTimeFormat("en-GB", {
        timeZone: zone,
        hour: "2-digit",
        hourCycle: "h23"
      }).formatToParts(new Date());
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].type === "hour") {
          return parseInt(parts[i].value, 10);
        }
      }
    } catch (err) {
      return new Date().getHours();
    }
    return new Date().getHours();
  }

  function resolveTheme(mode, zone) {
    if (mode === "light" || mode === "dark") {
      return mode;
    }
    if (mode === "scheduled") {
      var hour = zoneHour(zone);
      return hour >= 7 && hour < 19 ? "light" : "dark";
    }
    var prefersDark = false;
    try {
      prefersDark = window.matchMedia("(prefers-color-scheme: dark)").matches;
    } catch (err) {
      prefersDark = false;
    }
    return prefersDark ? "dark" : "light";
  }

  function getMode() {
    return safeGet(THEME_KEY) || "system";
  }

  function applyTheme() {
    var mode = getMode();
    var zone = getZone();
    var resolved = resolveTheme(mode, zone);
    root.setAttribute("data-theme", resolved);
    root.setAttribute("data-theme-mode", mode);
    root.setAttribute("data-tz", zone);
    for (var i = 0; i < listeners.length; i++) {
      listeners[i](mode, zone, resolved);
    }
  }

  function setMode(mode) {
    if (mode === "system") {
      safeSet(THEME_KEY, mode);
    } else {
      safeSet(THEME_KEY, mode);
    }
    applyTheme();
  }

  function setZone(zone) {
    safeSet(TZ_KEY, zone);
    applyTheme();
  }

  applyTheme();

  try {
    var media = window.matchMedia("(prefers-color-scheme: dark)");
    var onMedia = function () {
      if (getMode() === "system") {
        applyTheme();
      }
    };
    if (media.addEventListener) {
      media.addEventListener("change", onMedia);
    } else if (media.addListener) {
      media.addListener(onMedia);
    }
  } catch (err) {
    /* matchMedia not available */
  }

  window.setInterval(function () {
    if (getMode() === "scheduled") {
      applyTheme();
    }
  }, 30000);

  function ready(fn) {
    if (document.readyState === "loading") {
      document.addEventListener("DOMContentLoaded", fn);
    } else {
      fn();
    }
  }

  function highlightMoonBit(codeEl) {
    if (!codeEl || codeEl.getAttribute("data-highlighted") === "1") {
      return;
    }
    var source = codeEl.textContent || "";
    if (!source || source.length > 14000) {
      return;
    }
    var pattern = /(b?"(?:[^"\\\n]|\\.)*")|(\/\/[^\n]*)|(@[A-Za-z_][\w]*)|(\b(?:let|fn|test|pub\(all\)|pub|if|else|match|try|catch|ignore|async|raise|return|for|in|mut|true|false|where|struct|enum|suberror)\b)|(\b\d+(?:\.\d+)?U?\b)|([A-Za-z_][\w]*(?=\())|(\b[A-Z][A-Za-z0-9_]*\b)/g;
    var esc = function (text) {
      return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    };
    var html = "";
    var last = 0;
    var m;
    while ((m = pattern.exec(source)) !== null) {
      html += esc(source.slice(last, m.index));
      var cls = m[1] ? "tok-str" : m[2] ? "tok-com" : m[3] ? "tok-pkg" : m[4] ? "tok-kw" : m[5] ? "tok-num" : m[6] ? "tok-fn" : "tok-type";
      html += '<span class="' + cls + '">' + esc(m[0]) + "</span>";
      last = pattern.lastIndex;
    }
    html += esc(source.slice(last));
    codeEl.innerHTML = html;
    codeEl.setAttribute("data-highlighted", "1");
  }

  function initCodeHighlight() {
    var blocks = document.querySelectorAll("figure.detail pre code");
    Array.prototype.forEach.call(blocks, highlightMoonBit);
  }

  function initReveal() {
    var items = document.querySelectorAll("[data-reveal]");
    if (!items.length || !("IntersectionObserver" in window)) {
      return;
    }
    var reduce = false;
    try {
      reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    } catch (err) {
      reduce = false;
    }
    if (reduce) {
      return;
    }
    root.classList.add("has-js");
    try {
      var io = new IntersectionObserver(function (entries) {
        entries.forEach(function (entry) {
          if (entry.isIntersecting) {
            entry.target.classList.add("is-visible");
            io.unobserve(entry.target);
          }
        });
      }, { rootMargin: "0px 0px -8% 0px", threshold: 0.08 });
      Array.prototype.forEach.call(items, function (el) {
        io.observe(el);
      });
    } catch (err) {
      root.classList.remove("has-js");
    }
  }

  ready(function () {
    applyBrandMark();
    initCodeHighlight();
    initReveal();
    var toggle = document.getElementById("light-toggle");
    var panel = document.getElementById("light-panel");
    var label = document.getElementById("light-label");
    var choices = Array.prototype.slice.call(document.querySelectorAll("[data-theme-choice]"));
    var tzButton = document.getElementById("tz-button");
    var tzMenu = document.getElementById("tz-menu");

    function paintControls(mode, zone) {
      choices.forEach(function (btn) {
        var on = btn.getAttribute("data-theme-choice") === mode;
        btn.setAttribute("aria-pressed", on ? "true" : "false");
      });
      if (tzButton) {
        tzButton.textContent = zone;
        tzButton.setAttribute("aria-expanded", tzMenu && !tzMenu.hidden ? "true" : "false");
      }
      if (label) {
        label.textContent = mode === "system" ? "SYSTEM" : mode.toUpperCase();
      }
      if (toggle) {
        toggle.setAttribute("aria-label", "Display settings: " + mode + ", " + zone);
      }
      if (tzMenu) {
        var options = tzMenu.querySelectorAll("[role='option']");
        for (var i = 0; i < options.length; i++) {
          options[i].setAttribute("aria-selected", options[i].getAttribute("data-zone") === zone ? "true" : "false");
        }
      }
    }

    listeners.push(paintControls);

    function closePanel() {
      if (panel) {
        panel.hidden = true;
      }
      if (toggle) {
        toggle.setAttribute("aria-expanded", "false");
      }
    }

    if (toggle && panel) {
      toggle.addEventListener("click", function (ev) {
        ev.stopPropagation();
        var open = panel.hidden;
        panel.hidden = !open;
        toggle.setAttribute("aria-expanded", open ? "true" : "false");
        paintControls(getMode(), getZone());
      });
      panel.addEventListener("click", function (ev) {
        ev.stopPropagation();
      });
      document.addEventListener("click", function () {
        if (!panel.hidden && !(tzMenu && !tzMenu.hidden)) {
          closePanel();
        }
      });
      document.addEventListener("keydown", function (ev) {
        if (ev.key === "Escape") {
          if (tzMenu && !tzMenu.hidden) {
            tzMenu.hidden = true;
            paintControls(getMode(), getZone());
          } else if (!panel.hidden) {
            closePanel();
          }
        }
      });
    }

    choices.forEach(function (btn) {
      btn.addEventListener("click", function () {
        setMode(btn.getAttribute("data-theme-choice"));
        paintControls(getMode(), getZone());
      });
    });

    if (tzButton && tzMenu) {
      var zones = [];
      try {
        zones = Intl.supportedValuesOf("timeZone");
      } catch (err) {
        zones = [];
      }
      var current = getZone();
      var local = localZone();
      var unique = [local];
      if (unique.indexOf("UTC") === -1) {
        unique.push("UTC");
      }
      if (zones.length) {
        zones.forEach(function (z) {
          if (unique.indexOf(z) === -1) {
            unique.push(z);
          }
        });
      }
      if (unique.indexOf(current) === -1) {
        unique.unshift(current);
      }
      unique.forEach(function (zone) {
        var item = document.createElement("button");
        item.type = "button";
        item.setAttribute("role", "option");
        item.setAttribute("data-zone", zone);
        item.textContent = zone === local && zone === current ? zone + " (local)" : zone;
        item.addEventListener("click", function () {
          setZone(zone);
          tzMenu.hidden = true;
          paintControls(getMode(), getZone());
        });
        tzMenu.appendChild(item);
      });
      tzButton.addEventListener("click", function (ev) {
        ev.stopPropagation();
        var open = tzMenu.hidden;
        tzMenu.hidden = !open;
        tzButton.setAttribute("aria-expanded", open ? "true" : "false");
        paintControls(getMode(), getZone());
        if (open) {
          var selected = tzMenu.querySelector("[aria-selected='true']");
          if (selected) {
            selected.scrollIntoView({ block: "center" });
          }
        }
      });
    }

    paintControls(getMode(), getZone());

    /* Page scrollbar: thumb hidden at the top, visible after leaving it. */
    var topbar = document.querySelector(".topbar");
    var meter = document.querySelector(".scroll-meter");
    if (!meter && topbar) {
      meter = document.createElement("div");
      meter.className = "scroll-meter";
      meter.setAttribute("aria-hidden", "true");
      var fill = document.createElement("i");
      meter.appendChild(fill);
      topbar.appendChild(meter);
    }
    var mark = function () {
      root.classList.toggle("at-top", window.scrollY === 0);
      var max = Math.max(1, root.scrollHeight - window.innerHeight);
      var ratio = Math.min(1, Math.max(0, window.scrollY / max));
      root.style.setProperty("--read", ratio.toFixed(4));
    };
    window.addEventListener("scroll", mark, { passive: true });
    window.addEventListener("resize", mark);
    mark();

    /* No drag ghosts for media, links or canvases. */
    document.addEventListener("dragstart", function (ev) {
      var target = ev.target;
      if (target && target.closest && target.closest("img, svg, canvas, a")) {
        ev.preventDefault();
      }
    });

    /* Keep Ctrl/Cmd+A inside text fields and, when a code selection started, inside that block. */
    document.addEventListener("keydown", function (ev) {
      if (!(ev.ctrlKey || ev.metaKey) || ev.altKey) {
        return;
      }
      if ((ev.key || "").toLowerCase() !== "a") {
        return;
      }
      var active = document.activeElement;
      var tag = active && active.tagName ? active.tagName.toLowerCase() : "";
      if (tag === "input" || tag === "textarea" || (active && active.isContentEditable)) {
        return;
      }
      ev.preventDefault();
      var sel = window.getSelection ? window.getSelection() : null;
      var anchor = sel && sel.anchorNode;
      if (anchor && anchor.nodeType === 3) {
        anchor = anchor.parentElement;
      }
      var pre = anchor && anchor.closest ? anchor.closest("pre") : null;
      if (pre) {
        var range = document.createRange();
        range.selectNodeContents(pre);
        sel.removeAllRanges();
        sel.addRange(range);
      } else if (sel) {
        sel.removeAllRanges();
      }
    });

    /* Copy controls for code plates and inline command rows. */
    function copyText(text, button) {
      var done = function () {
        var previous = button.getAttribute("data-label") || button.textContent;
        button.setAttribute("data-label", previous);
        button.textContent = "COPIED";
        window.setTimeout(function () {
          button.textContent = previous;
        }, 1400);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(done, function () {
          fallbackCopy(text);
          done();
        });
      } else {
        fallbackCopy(text);
        done();
      }
    }

    function fallbackCopy(text) {
      var area = document.createElement("textarea");
      area.value = text;
      area.setAttribute("readonly", "");
      area.style.position = "fixed";
      area.style.left = "-9999px";
      document.body.appendChild(area);
      area.select();
      try {
        document.execCommand("copy");
      } catch (err) {
        /* ignore */
      }
      document.body.removeChild(area);
    }

    var figures = document.querySelectorAll("figure.detail");
    Array.prototype.forEach.call(figures, function (fig) {
      var cap = fig.querySelector("figcaption");
      var pre = fig.querySelector("pre");
      if (!cap || !pre || cap.querySelector(".copy-btn")) {
        return;
      }
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "copy-btn";
      btn.textContent = "COPY";
      btn.addEventListener("click", function () {
        copyText(pre.innerText.replace(/\n$/, ""), btn);
      });
      cap.appendChild(btn);
    });

    var copyRows = document.querySelectorAll("[data-copy]");
    Array.prototype.forEach.call(copyRows, function (btn) {
      btn.addEventListener("click", function () {
        var selector = btn.getAttribute("data-copy");
        var source = selector ? document.querySelector(selector) : null;
        if (source) {
          copyText(source.textContent, btn);
        }
      });
    });
  });

  window.moongltfTheme = {
    getMode: getMode,
    getZone: getZone,
    setMode: setMode,
    setZone: setZone,
    onChange: function (fn) {
      listeners.push(fn);
      fn(getMode(), getZone(), root.getAttribute("data-theme"));
    }
  };
})();
