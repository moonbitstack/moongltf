import { drawWireframe } from "./blueprint.js";
import { builtin_catalog, load_builtin } from "../engine/moongltf.js";

(function () {
  "use strict";
  var tabs = document.getElementById("home-tabs");
  var canvas = document.getElementById("home-canvas");
  var readout = document.getElementById("home-readout");
  var msg = document.getElementById("home-msg");
  var dot = document.getElementById("home-dot");
  var source = document.getElementById("home-source");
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
  try {
    reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  } catch (err) {
    reduced = false;
  }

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
      if (msg) {
        msg.textContent = (data.source ? data.source.label : id) + " parsed by the MoonBit engine in " + elapsed.toFixed(1) + " ms";
      }
      if (source) {
        source.textContent = "moongltf → JS · " + (data.format || "");
      }
      azimuth = 34;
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

  function draw() {
    drawWireframe(canvas, geometry, { azimuth: azimuth });
  }

  function tick(now) {
    if (!running) {
      return;
    }
    if (!reduced && geometry.length) {
      if (lastTime) {
        var dt = Math.min(now - lastTime, 80);
        azimuth = (azimuth + dt * 0.008) % 360;
        draw();
      }
      lastTime = now;
    }
    window.requestAnimationFrame(tick);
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

  try {
    catalog = JSON.parse(builtin_catalog());
  } catch (err) {
    if (msg) {
      msg.textContent = "Could not load the compiled engine: " + (err && err.message ? err.message : String(err));
    }
    return;
  }

  buildTabs();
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
