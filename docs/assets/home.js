import { drawWireframe } from "./blueprint.js";
import { builtin_catalog, load_builtin } from "../engine/moongltf.js";

(function () {
  "use strict";
  var tabs = document.getElementById("home-tabs");
  var canvas = document.getElementById("home-canvas");
  var viewEl = document.getElementById("home-view");
  var readout = document.getElementById("home-readout");
  var msg = document.getElementById("home-msg");
  var noteEl = document.getElementById("home-note");
  var dot = document.getElementById("home-dot");
  var source = document.getElementById("home-source");
  var orbitEl = document.getElementById("home-orbit");
  if (!tabs || !canvas || !readout) {
    return;
  }

  var catalog = [];
  var active = "lantern";
  var geometry = [];
  var azimuth = 34;
  var lastTime = 0;
  var running = false;
  var reduced = false;
  var autoRotate = true;
  var dragging = false;
  var drag = null;
  var lastDeg = -1;
  try {
    reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  } catch (err) {
    reduced = false;
  }
  autoRotate = !reduced;

  function row(key, value) {
    var cell = document.createElement("div");
    var k = document.createElement("span");
    k.className = "k";
    k.textContent = key;
    var v = document.createElement("span");
    v.className = "v";
    v.textContent = value;
    cell.appendChild(k);
    cell.appendChild(v);
    return cell;
  }

  function paint(data) {
    readout.textContent = "";
    var counts = data.counts || {};
    var frames = 0;
    (data.animations || []).forEach(function (clip) {
      (clip.samplers || []).forEach(function (sampler) {
        frames = Math.max(frames, (sampler.times || []).length);
      });
    });
    readout.appendChild(row("Format", data.format || "—"));
    readout.appendChild(row("Bytes", (data.source ? data.source.bytes : 0) + " B"));
    readout.appendChild(row("Nodes", String(counts.nodes || 0)));
    readout.appendChild(row("Meshes", String(counts.meshes || 0) + " / " + String(counts.primitives || 0) + " prim"));
    readout.appendChild(row("Materials", String(counts.materials || 0)));
    readout.appendChild(row("Skins", String(counts.skins || 0)));
    readout.appendChild(row("Clips", String(counts.animations || 0)));
    readout.appendChild(row("Keyframes", String(frames)));
  }

  function updateOrbit() {
    var deg = Math.round(((azimuth % 360) + 360) % 360);
    if (orbitEl && deg !== lastDeg) {
      orbitEl.textContent = "ORBIT " + deg + "°";
      lastDeg = deg;
    }
  }

  function draw() {
    drawWireframe(canvas, geometry, { azimuth: azimuth });
    updateOrbit();
  }

  function choose(id) {
    active = id;
    var buttons = tabs.querySelectorAll("button");
    for (var i = 0; i < buttons.length; i++) {
      buttons[i].setAttribute("aria-pressed", buttons[i].getAttribute("data-id") === id ? "true" : "false");
    }
    if (dot) {
      dot.classList.add("is-busy");
    }
    var started = performance.now();
    try {
      var text = load_builtin(id);
      var data = JSON.parse(text);
      var elapsed = performance.now() - started;
      if (dot) {
        dot.classList.remove("is-busy");
      }
      if (!data.ok) {
        geometry = [];
        readout.textContent = "";
        if (msg) {
          msg.textContent = (data.error && data.error.kind ? data.error.kind + ": " : "") + (data.error ? data.error.message : "parse failed");
        }
        drawWireframe(canvas, geometry, { azimuth: azimuth });
        return;
      }
      geometry = data.geometry || [];
      paint(data);
      var item = catalog.filter(function (entry) { return entry.id === id; })[0];
      if (noteEl) {
        noteEl.textContent = item && item.note ? item.note : data.format + " specimen parsed by the compiled engine.";
      }
      if (msg) {
        msg.textContent = (data.source ? data.source.label : id) + " parsed by the MoonBit engine in " + elapsed.toFixed(1) + " ms";
      }
      if (source) {
        source.textContent = "moongltf → JS · " + (data.format || "");
      }
      azimuth = 34;
      autoRotate = !reduced;
      lastDeg = -1;
      draw();
    } catch (err) {
      if (dot) {
        dot.classList.remove("is-busy");
      }
      geometry = [];
      readout.textContent = "";
      if (msg) {
        msg.textContent = "Engine error: " + (err && err.message ? err.message : String(err));
      }
    }
  }

  function tick(now) {
    if (!running) {
      return;
    }
    if (!reduced && autoRotate && !dragging && geometry.length) {
      if (lastTime) {
        var dt = Math.min(now - lastTime, 80);
        azimuth = (azimuth + dt * 0.008) % 360;
        draw();
      }
      lastTime = now;
    } else {
      lastTime = now;
    }
    window.requestAnimationFrame(tick);
  }

  function bindDrag() {
    if (!viewEl) {
      return;
    }
    viewEl.addEventListener("pointerdown", function (ev) {
      dragging = true;
      autoRotate = false;
      drag = { x: ev.clientX, start: azimuth };
      if (viewEl.setPointerCapture) {
        try {
          viewEl.setPointerCapture(ev.pointerId);
        } catch (err) {
          /* ignore */
        }
      }
    });
    viewEl.addEventListener("pointermove", function (ev) {
      if (!dragging || !drag) {
        return;
      }
      var delta = ev.clientX - drag.x;
      azimuth = ((drag.start + delta * 0.55) % 360 + 360) % 360;
      draw();
    });
    function endDrag() {
      dragging = false;
      drag = null;
    }
    viewEl.addEventListener("pointerup", endDrag);
    viewEl.addEventListener("pointercancel", endDrag);
    viewEl.addEventListener("pointerleave", function () {
      if (drag) {
        endDrag();
      }
    });
  }

  function buildTabs() {
    catalog.forEach(function (item) {
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "spec-tab";
      btn.setAttribute("data-id", item.id);
      btn.setAttribute("aria-pressed", item.id === active ? "true" : "false");
      btn.textContent = item.label;
      btn.title = item.note + " (" + item.bytes + " bytes)";
      btn.addEventListener("click", function () {
        choose(item.id);
      });
      tabs.appendChild(btn);
    });
  }

  /* Six-cut plate ledger: hover or focus a row to trace that cut on the plate. */
  function initCuts() {
    var layout = document.getElementById("cut-layout");
    var ledger = document.getElementById("cut-ledger");
    var readoutEl = document.getElementById("cut-readout");
    var statusEl = document.getElementById("cut-status");
    if (!layout || !ledger) {
      return;
    }
    var rows = Array.prototype.slice.call(ledger.querySelectorAll(".cut-row"));
    var order = rows.map(function (row) { return row.getAttribute("data-cut"); });
    var index = Math.max(0, order.indexOf(layout.getAttribute("data-active-cut") || "d"));
    var stopped = false;
    var visible = true;
    var timer = null;

    function setCut(code) {
      var row = rows.filter(function (item) { return item.getAttribute("data-cut") === code; })[0];
      if (!row) {
        return;
      }
      var pos = order.indexOf(code);
      if (pos >= 0) {
        index = pos;
      }
      layout.setAttribute("data-active-cut", code);
      rows.forEach(function (item) {
        item.setAttribute("aria-pressed", item === row ? "true" : "false");
      });
      var label = row.getAttribute("data-label") || code.toUpperCase();
      if (readoutEl) {
        readoutEl.textContent = "CUT " + code.toUpperCase() + " · " + label;
      }
      if (statusEl) {
        statusEl.textContent = "Cut " + code.toUpperCase() + " selected: " + label + ".";
      }
    }

    function stopAuto() {
      stopped = true;
      if (timer) {
        window.clearInterval(timer);
        timer = null;
      }
    }

    rows.forEach(function (row) {
      var code = row.getAttribute("data-cut");
      row.addEventListener("pointermove", function (ev) {
        if (ev.pointerType === "touch") {
          return;
        }
        stopAuto();
        setCut(code);
      });
      row.addEventListener("focus", function () {
        stopAuto();
        setCut(code);
      });
      row.addEventListener("click", function () {
        stopAuto();
        setCut(code);
      });
    });

    setCut(layout.getAttribute("data-active-cut") || "d");
    if (reduced) {
      return;
    }
    var section = layout.closest ? layout.closest(".home-section") : layout.parentElement;
    if ("IntersectionObserver" in window && section) {
      try {
        var obs = new IntersectionObserver(function (entries) {
          entries.forEach(function (entry) {
            visible = entry.isIntersecting;
            if (visible && !stopped && !timer) {
              timer = window.setInterval(function () {
                if (visible && !document.hidden && !stopped) {
                  index = (index + 1) % order.length;
                  setCut(order[index]);
                }
              }, 4200);
            } else if (!visible && timer) {
              window.clearInterval(timer);
              timer = null;
            }
          });
        }, { threshold: 0.2 });
        obs.observe(section);
      } catch (err) {
        /* auto cycle is optional */
      }
    }
  }

  try {
    catalog = JSON.parse(builtin_catalog());
  } catch (err) {
    if (msg) {
      msg.textContent = "Could not load the compiled engine: " + (err && err.message ? err.message : String(err));
    }
    initCuts();
    return;
  }

  buildTabs();
  bindDrag();
  initCuts();
  if (catalog.length && !catalog.some(function (item) { return item.id === active; })) {
    active = catalog[0].id;
  }
  choose(active);
  running = true;
  if (!reduced) {
    window.requestAnimationFrame(tick);
  }
  window.addEventListener("resize", function () {
    draw();
  });
  if (window.moongltfTheme) {
    window.moongltfTheme.onChange(function () {
      draw();
    });
  } else {
    window.addEventListener("load", draw);
  }
})();
