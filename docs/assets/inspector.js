import { drawWireframe, formatJson } from "./blueprint.js";
import { builtin_catalog, inspect_input, load_builtin, preview_texture } from "../engine/moongltf.js";

(function () {
  "use strict";

  var tabsEl = document.getElementById("asset-tabs");
  var statusEl = document.getElementById("insp-status");
  var statusText = document.getElementById("status-text");
  var treeEl = document.getElementById("node-tree");
  var detailEl = document.getElementById("node-detail");
  var detailTag = document.getElementById("detail-tag");
  var materialsEl = document.getElementById("materials");
  var primitivesEl = document.getElementById("primitives");
  var rigEl = document.getElementById("rig");
  var timelineEl = document.getElementById("timeline");
  var rawEl = document.getElementById("raw-json");
  var canvas = document.getElementById("preview");
  var orbit = document.getElementById("orbit");
  var orbitValue = document.getElementById("orbit-value");
  var vpOrbit = document.getElementById("vp-orbit");
  var vpBounds = document.getElementById("vp-bounds");
  var vpCounts = document.getElementById("vp-counts");
  var pasteForm = document.getElementById("paste-form");
  var pasteInput = document.getElementById("paste-input");
  var pasteClear = document.getElementById("paste-clear");

  if (!tabsEl || !canvas) {
    return;
  }

  var state = {
    data: null,
    geometry: [],
    previews: {},
    selectedNode: 0,
    activeClip: 0,
    activeKey: 0,
    azimuth: 34,
    auto: true,
    dragging: false,
    lastTime: 0
  };
  var reduced = false;
  try {
    reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  } catch (err) {
    reduced = false;
  }
  state.auto = !reduced;

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) {
      node.className = className;
    }
    if (text !== undefined && text !== null) {
      node.textContent = text;
    }
    return node;
  }

  function fmt(value, digits) {
    if (typeof value !== "number" || !Number.isFinite(value)) {
      return "—";
    }
    var d = digits === undefined ? 4 : digits;
    var rounded = Number(value.toFixed(d));
    var text = String(rounded);
    return text === "-0" ? "0" : text;
  }

  function fmtVec(arr, digits) {
    if (!Array.isArray(arr)) {
      return "—";
    }
    return "[" + arr.map(function (v) { return fmt(v, digits); }).join(", ") + "]";
  }

  function setStatus(ok, text) {
    statusEl.classList.toggle("is-error", !ok);
    statusEl.setAttribute("role", "status");
    statusText.textContent = text;
  }

  function emptyNote(container, text) {
    container.textContent = "";
    container.appendChild(el("p", "empty-note", text));
  }

  function srgb(value) {
    var v = Math.min(1, Math.max(0, Number(value) || 0));
    var c = v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
    return Math.round(255 * c);
  }

  function boxShadowStyle(pbr) {
    var factor = Array.isArray(pbr.base_color_factor) ? pbr.base_color_factor : [1, 1, 1, 1];
    var r = srgb(factor[0]);
    var g = srgb(factor[1]);
    var b = srgb(factor[2]);
    var metallic = typeof pbr.metallic_factor === "number" ? pbr.metallic_factor : 1;
    var roughness = typeof pbr.roughness_factor === "number" ? pbr.roughness_factor : 1;
    var base = "rgb(" + r + "," + g + "," + b + ")";
    var sheen = Math.max(0.08, 0.6 - roughness * 0.32);
    var highlight = metallic > 0.5
      ? "rgba(255,255,255," + sheen.toFixed(2) + ")"
      : "rgba(255,255,255," + (sheen * 0.8).toFixed(2) + ")";
    var edge = "rgb(" + Math.round(r * 0.28) + "," + Math.round(g * 0.28) + "," + Math.round(b * 0.28) + ")";
    return "radial-gradient(circle at 32% 27%, " + highlight + " 0%, " + base + " 46%, " + edge + " 100%)";
  }

  function rootsOf(data) {
    var roots = [];
    var nodes = data.nodes || [];
    var isChild = {};
    nodes.forEach(function (n) {
      (n.children || []).forEach(function (c) {
        isChild[c] = true;
      });
    });
    var sceneIndex = data.scene === null || data.scene === undefined ? 0 : data.scene;
    var scene = (data.scenes || [])[sceneIndex] || (data.scenes || [])[0];
    if (scene && Array.isArray(scene.nodes)) {
      scene.nodes.forEach(function (idx) {
        if (idx >= 0 && idx < nodes.length && roots.indexOf(idx) === -1) {
          roots.push(idx);
        }
      });
    }
    if (!roots.length) {
      nodes.forEach(function (n) {
        if (!isChild[n.index]) {
          roots.push(n.index);
        }
      });
    }
    if (!roots.length && nodes.length) {
      roots.push(0);
    }
    return roots;
  }

  function renderTree(data) {
    treeEl.textContent = "";
    var nodes = data.nodes || [];
    if (!nodes.length) {
      treeEl.appendChild(el("p", "empty-note", "This asset defines no nodes."));
      return;
    }
    var visited = {};
    var list = el("ul");
    function walk(index, parent) {
      var node = nodes[index];
      if (!node || visited[index]) {
        return;
      }
      visited[index] = true;
      var li = el("li");
      var btn = el("button", "tree-btn");
      btn.type = "button";
      btn.setAttribute("data-node", String(index));
      btn.setAttribute("aria-selected", index === state.selectedNode ? "true" : "false");
      btn.appendChild(el("span", "t-idx", "#" + index));
      btn.appendChild(el("span", "t-name", node.name || "unnamed node"));
      if (node.mesh !== null && node.mesh !== undefined) {
        btn.appendChild(el("span", "t-tag", "mesh " + node.mesh));
      }
      if (node.skin !== null && node.skin !== undefined) {
        btn.appendChild(el("span", "t-tag", "skin " + node.skin));
      }
      btn.addEventListener("click", function () {
        selectNode(index);
      });
      li.appendChild(btn);
      if (Array.isArray(node.children) && node.children.length) {
        var childUl = el("ul");
        node.children.forEach(function (child) {
          walk(child, childUl);
        });
        li.appendChild(childUl);
      }
      parent.appendChild(li);
    }
    rootsOf(data).forEach(function (root) {
      walk(root, list);
    });
    nodes.forEach(function (node) {
      if (!visited[node.index]) {
        walk(node.index, list);
      }
    });
    treeEl.appendChild(list);
  }

  function renderNodeDetail(data) {
    detailEl.textContent = "";
    var node = (data.nodes || [])[state.selectedNode];
    if (!node) {
      detailTag.textContent = "—";
      detailEl.appendChild(el("p", "empty-note", "Select a node in the tree."));
      return;
    }
    detailTag.textContent = "Node #" + node.index;
    var dl = el("dl", "kv");
    function row(key, value) {
      dl.appendChild(el("dt", null, key));
      dl.appendChild(el("dd", null, value));
    }
    row("Name", node.name || "—");
    row("Mesh", node.mesh === null || node.mesh === undefined ? "—" : "#" + node.mesh);
    row("Skin", node.skin === null || node.skin === undefined ? "—" : "#" + node.skin);
    row("Children", node.children && node.children.length ? node.children.map(function (c) { return "#" + c; }).join(", ") : "—");
    row("Translation", fmtVec(node.translation));
    row("Rotation", fmtVec(node.rotation));
    row("Scale", fmtVec(node.scale));
    detailEl.appendChild(dl);
  }

  function selectNode(index) {
    state.selectedNode = index;
    if (state.data) {
      var buttons = treeEl.querySelectorAll(".tree-btn");
      for (var i = 0; i < buttons.length; i++) {
        buttons[i].setAttribute("aria-selected", buttons[i].getAttribute("data-node") === String(index) ? "true" : "false");
      }
      renderNodeDetail(state.data);
      updateViewportLabels();
      draw();
    }
  }

  function paintRgbaThumb(thumbCanvas, b64, tw, th) {
    var w = Math.max(1, Number(tw) || 1);
    var h = Math.max(1, Number(th) || 1);
    thumbCanvas.width = w;
    thumbCanvas.height = h;
    thumbCanvas.draggable = false;
    var ctx = thumbCanvas.getContext("2d");
    if (!ctx) {
      return;
    }
    var bin = window.atob(b64 || "");
    var expected = w * h * 4;
    var buf = new Uint8ClampedArray(expected);
    var limit = Math.min(bin.length, expected);
    for (var i = 0; i < limit; i++) {
      buf[i] = bin.charCodeAt(i);
    }
    var imgData = ctx.createImageData(w, h);
    imgData.data.set(buf);
    ctx.putImageData(imgData, 0, 0);
  }

  function fetchTexturePreview(texIdx) {
    var key = String(texIdx);
    if (Object.prototype.hasOwnProperty.call(state.previews, key)) {
      return state.previews[key];
    }
    var parsed;
    try {
      parsed = JSON.parse(preview_texture(texIdx));
    } catch (err) {
      parsed = {
        ok: false,
        supported: false,
        texture_index: texIdx,
        image_index: null,
        via_basisu: false,
        format_label: "error",
        width: 0,
        height: 0,
        mip_count: 0,
        note: err && err.message ? err.message : String(err)
      };
    }
    state.previews[key] = parsed;
    return parsed;
  }

  function renderTexturePreviewDrawer(drawer, texIdx, texEntry) {
    drawer.textContent = "";
    var res = fetchTexturePreview(texIdx);
    var imgText = res.image_index === null || res.image_index === undefined
      ? "unresolved image"
      : "image #" + res.image_index;
    var headLine = "Texture #" + texIdx + " → " + imgText;
    if (res.via_basisu) {
      headLine += " · KHR_texture_basisu";
    }
    if (res.ok && res.supported && res.rgba_base64) {
      var fig = el("div", "tex-figure");
      var frame = el("div", "tex-frame");
      var thumb = el("canvas", "tex-canvas");
      thumb.draggable = false;
      thumb.setAttribute(
        "aria-label",
        "Decoded mip preview for texture #" + texIdx + " (" + imgText + ")"
      );
      paintRgbaThumb(thumb, res.rgba_base64, res.thumb_width, res.thumb_height);
      frame.appendChild(thumb);

      var meta = el("div", "tex-meta");
      meta.appendChild(el("div", "tex-meta-head", headLine));
      meta.appendChild(el("div", null, res.format_label || "RGBA8"));
      var mipLine =
        "mip " +
        (res.mip_level || 0) +
        " of " +
        (res.mip_count || 1) +
        " · " +
        res.thumb_width +
        "×" +
        res.thumb_height +
        " (" +
        res.width +
        "×" +
        res.height +
        " base)";
      meta.appendChild(el("div", "tex-meta-sub", mipLine));
      if (
        res.via_basisu &&
        texEntry &&
        texEntry.source !== null &&
        texEntry.source !== undefined &&
        texEntry.source !== res.image_index
      ) {
        meta.appendChild(
          el("div", "tex-meta-sub", "fallback source: image #" + texEntry.source)
        );
      }
      fig.appendChild(frame);
      fig.appendChild(meta);
      drawer.appendChild(fig);
    } else {
      var fb = el("div", "tex-meta");
      fb.appendChild(el("div", "tex-meta-head", headLine));
      if (res.format_label && res.format_label !== "none") {
        var spec = res.format_label;
        if (res.width > 0 && res.height > 0) {
          spec += " · " + res.width + "×" + res.height;
        }
        if (res.mip_count > 0) {
          spec += " · " + res.mip_count + (res.mip_count === 1 ? " mip" : " mips");
        }
        fb.appendChild(el("div", null, spec));
      }
      fb.appendChild(
        el(
          "div",
          "tex-meta-sub",
          res.note || "Inline preview is unavailable for this texture format."
        )
      );
      drawer.appendChild(fb);
    }
  }

  function renderMaterials(data) {
    materialsEl.textContent = "";
    var materials = data.materials || [];
    var textures = data.textures || [];
    if (!materials.length) {
      materialsEl.appendChild(el("p", "empty-note", "This asset defines no materials."));
      return;
    }
    materials.forEach(function (mat) {
      var pbr = mat.pbr || {};
      var hasTex = pbr.base_color_texture !== null && pbr.base_color_texture !== undefined;
      var texIdx = hasTex ? pbr.base_color_texture : null;
      var texEntry = hasTex && texIdx >= 0 && texIdx < textures.length ? textures[texIdx] : null;
      var viaBasisu = Boolean(
        texEntry && texEntry.basisu_source !== null && texEntry.basisu_source !== undefined
      );
      var resolvedImg = texEntry ? texEntry.resolved_image : null;

      var card = el("article", "mat-card");
      var head = el("div", "mat-head");
      var ball = el("div", "mat-ball");
      ball.style.background = boxShadowStyle(pbr);
      ball.setAttribute("aria-hidden", "true");
      var info = el("div", "mat-info");
      info.appendChild(el("div", "mat-name", mat.name || "Material #" + mat.index));
      info.appendChild(el("div", "mat-sub", "Material #" + mat.index + " · " + (mat.doublesided ? "Double-sided" : "Single-sided")));

      var flags = el("div", "mat-flags");
      var metallic = typeof pbr.metallic_factor === "number" ? pbr.metallic_factor : 1;
      var roughness = typeof pbr.roughness_factor === "number" ? pbr.roughness_factor : 1;
      flags.appendChild(el("span", "flag" + (metallic >= 0.5 ? " is-hot" : ""), metallic >= 0.5 ? "Metallic" : "Dielectric"));
      flags.appendChild(el("span", "flag", roughness >= 0.5 ? "Rough" : "Smooth"));
      if (hasTex) {
        flags.appendChild(el("span", "flag is-hot", "Texture #" + texIdx));
        if (viaBasisu) {
          flags.appendChild(el("span", "flag", "KHR_texture_basisu"));
        }
      }
      if (mat.doublesided) {
        flags.appendChild(el("span", "flag is-hot", "Double-sided"));
      }
      info.appendChild(flags);
      head.appendChild(ball);
      head.appendChild(info);

      var table = el("dl", "mat-kv");
      function kv(key, valueNode) {
        table.appendChild(el("dt", null, key));
        var dd = el("dd");
        if (typeof valueNode === "string") {
          dd.textContent = valueNode;
        } else {
          dd.appendChild(valueNode);
        }
        table.appendChild(dd);
      }
      var factor = Array.isArray(pbr.base_color_factor) ? pbr.base_color_factor : [1, 1, 1, 1];
      var baseSwatch = el("span", "swatch");
      baseSwatch.style.background = "rgb(" + srgb(factor[0]) + "," + srgb(factor[1]) + "," + srgb(factor[2]) + ")";
      var colorValue = el("span");
      colorValue.appendChild(baseSwatch);
      colorValue.appendChild(document.createTextNode(" " + fmtVec(factor)));

      var drawer = null;
      kv("Base color", colorValue);
      kv("Metallic", fmt(metallic));
      kv("Roughness", fmt(roughness));
      if (!hasTex) {
        kv("Base texture", "none");
      } else {
        drawer = el("div", "tex-drawer");
        drawer.hidden = true;
        var slot = el("span", "tex-slot");
        slot.appendChild(el("span", null, "#" + texIdx));
        if (resolvedImg !== null && resolvedImg !== undefined) {
          slot.appendChild(el("span", "tex-arrow", "→ image #" + resolvedImg));
        } else {
          slot.appendChild(el("span", "tex-arrow", "→ unmapped"));
        }
        if (viaBasisu) {
          slot.appendChild(el("span", "tex-tag", "KHR_texture_basisu"));
        }
        var previewBtn = el("button", "tex-preview-btn", "Preview");
        previewBtn.type = "button";
        previewBtn.setAttribute("aria-expanded", "false");
        previewBtn.setAttribute(
          "aria-label",
          "Preview base texture #" + texIdx + " for " + (mat.name || "material #" + mat.index)
        );
        var loadedOnce = false;
        previewBtn.addEventListener("click", function () {
          var open = drawer.hidden;
          if (open && !loadedOnce) {
            renderTexturePreviewDrawer(drawer, texIdx, texEntry);
            loadedOnce = true;
          }
          drawer.hidden = !open;
          previewBtn.setAttribute("aria-expanded", open ? "true" : "false");
          previewBtn.textContent = open ? "Hide" : "Preview";
        });
        slot.appendChild(previewBtn);
        kv("Base texture", slot);
      }
      kv("Double-sided", mat.doublesided ? "true" : "false");
      card.appendChild(head);
      card.appendChild(table);
      if (drawer) {
        card.appendChild(drawer);
      }
      materialsEl.appendChild(card);
    });
  }

  function renderPrimitives(data) {
    primitivesEl.textContent = "";
    var meshes = data.meshes || [];
    if (!meshes.length) {
      primitivesEl.appendChild(el("p", "empty-note", "This asset defines no meshes."));
      return;
    }
    meshes.forEach(function (mesh) {
      var block = el("div", "prim-mesh");
      block.appendChild(el("div", "prim-name", "#" + mesh.index + " · " + (mesh.name || "unnamed mesh")));
      var table = el("table", "prim-table");
      var thead = el("thead");
      var headRow = el("tr");
      ["Prim", "Mode", "V", "Idx", "Mat"].forEach(function (label) {
        headRow.appendChild(el("th", null, label));
      });
      thead.appendChild(headRow);
      table.appendChild(thead);
      var tbody = el("tbody");
      (mesh.primitives || []).forEach(function (prim, index) {
        var tr = el("tr");
        tr.appendChild(el("td", null, "#" + index));
        tr.appendChild(el("td", null, (prim.mode_name || "?").replace("TRIANGLE_", "TRI_")));
        tr.appendChild(el("td", null, prim.vertex_count === null || prim.vertex_count === undefined ? "—" : String(prim.vertex_count)));
        tr.appendChild(el("td", null, prim.index_count === null || prim.index_count === undefined ? "none" : String(prim.index_count)));
        tr.appendChild(el("td", null, prim.material === null || prim.material === undefined ? "—" : "#" + prim.material));
        tbody.appendChild(tr);
        var attrs = prim.attributes || {};
        var keys = Object.keys(attrs).sort();
        if (keys.length) {
          var row = el("tr");
          var cell = el("td");
          cell.colSpan = 5;
          var ul = el("ul", "attr-list");
          keys.forEach(function (key) {
            var li = el("li");
            li.appendChild(el("span", "attr-key", key));
            li.appendChild(el("b", null, "accessor #" + attrs[key]));
            ul.appendChild(li);
          });
          cell.appendChild(ul);
          row.appendChild(cell);
          tbody.appendChild(row);
        }
      });
      table.appendChild(tbody);
      block.appendChild(table);
      primitivesEl.appendChild(block);
    });
  }

  function renderRig(data) {
    rigEl.textContent = "";
    var any = false;
    var skins = data.skins || [];
    skins.forEach(function (skin) {
      any = true;
      var block = el("div", "rig-block");
      block.appendChild(el("div", "rig-title", "Skin #" + skin.index + " · " + (skin.name || "unnamed") + " · " + skin.joints.length + " joints"));
      var chips = el("div", "chip-row");
      skin.joints.forEach(function (joint, i) {
        var label = "#" + joint + (skin.joint_names && skin.joint_names[i] ? " " + skin.joint_names[i] : "");
        chips.appendChild(el("span", "chip", label));
      });
      block.appendChild(chips);
      var line = el("p", "rig-line");
      line.style.margin = "8px 0 0";
      line.appendChild(document.createTextNode("Inverse bind matrices: "));
      line.appendChild(el("b", null, skin.inverse_bind_matrices === null || skin.inverse_bind_matrices === undefined ? "none" : "accessor #" + skin.inverse_bind_matrices));
      block.appendChild(line);
      rigEl.appendChild(block);
    });
    var images = data.images || [];
    images.forEach(function (img) {
      any = true;
      var block = el("div", "rig-block");
      block.appendChild(el("div", "rig-title", "Image #" + img.index + " · " + (img.name || "unnamed")));
      var line = el("p", "rig-line");
      line.style.margin = "0";
      line.appendChild(document.createTextNode("MIME "));
      line.appendChild(el("b", null, img.mime_type || "unknown"));
      line.appendChild(document.createTextNode(" · source "));
      line.appendChild(el("b", null, img.uri_kind || "unknown"));
      if (img.buffer_view !== null && img.buffer_view !== undefined) {
        line.appendChild(document.createTextNode(" · bufferView #"));
        line.appendChild(el("b", null, String(img.buffer_view)));
      }
      block.appendChild(line);
      rigEl.appendChild(block);
    });
    if (!any) {
      rigEl.appendChild(el("p", "empty-note", "No skins or images in this asset."));
    }
  }

  function activeClipOf(data) {
    var clips = data.animations || [];
    if (!clips.length) {
      return null;
    }
    var idx = state.activeClip;
    if (idx < 0 || idx >= clips.length) {
      idx = 0;
    }
    return { clip: clips[idx], index: idx };
  }

  function primarySampler(clip) {
    var samplers = clip.samplers || [];
    for (var i = 0; i < samplers.length; i++) {
      if (Array.isArray(samplers[i].times) && samplers[i].times.length) {
        return { sampler: samplers[i], index: i };
      }
    }
    return null;
  }

  function channelForSampler(clip, samplerIndex) {
    var channels = clip.channels || [];
    var fallback = null;
    for (var i = 0; i < channels.length; i++) {
      if (channels[i].sampler === samplerIndex) {
        if (!fallback) {
          fallback = channels[i];
        }
        if (channels[i].path === "translation") {
          return channels[i];
        }
      }
    }
    return fallback || channels[0] || null;
  }

  function componentCount(path) {
    if (path === "rotation") {
      return 4;
    }
    if (path === "translation" || path === "scale") {
      return 3;
    }
    return 0;
  }

  function keyframeValues(sampler, keyIndex, path) {
    var values = Array.isArray(sampler.values) ? sampler.values : [];
    var comps = componentCount(path);
    if (!comps || !values.length) {
      return values;
    }
    var start = keyIndex * comps;
    if (start + comps > values.length) {
      return [];
    }
    return values.slice(start, start + comps);
  }

  function renderTimeline(data) {
    timelineEl.textContent = "";
    var clips = data.animations || [];
    if (!clips.length) {
      timelineEl.appendChild(el("p", "empty-note", "This asset defines no animation clips."));
      return;
    }
    clips.forEach(function (clip, clipIndex) {
      var block = el("div", "anim-block");
      var nameRow = el("div", "anim-name");
      nameRow.appendChild(el("span", null, clip.name || "Clip #" + clip.index));
      nameRow.appendChild(el("small", null, (clip.channels || []).length + " channels · " + (clip.samplers || []).length + " samplers"));
      block.appendChild(nameRow);

      var primary = primarySampler(clip);
      if (primary) {
        var times = primary.sampler.times;
        var maxTime = 0;
        times.forEach(function (t) {
          if (t > maxTime) {
            maxTime = t;
          }
        });
        var ruler = el("div", "kf-ruler");
        ruler.setAttribute("role", "group");
        ruler.setAttribute("aria-label", "Keyframes for " + (clip.name || "clip " + clip.index));
        times.forEach(function (t, keyIndex) {
          var pos = maxTime > 0 ? (t / maxTime) * 100 : (times.length > 1 ? (keyIndex / (times.length - 1)) * 100 : 50);
          var marker = el("button", "kf-marker");
          marker.type = "button";
          marker.style.left = Math.max(0, Math.min(100, pos)) + "%";
          marker.setAttribute("aria-pressed", clipIndex === state.activeClip && keyIndex === state.activeKey ? "true" : "false");
          marker.setAttribute("aria-label", "Keyframe " + keyIndex + " at " + t.toFixed(3) + " seconds");
          marker.title = "t = " + t.toFixed(3) + " s";
          marker.addEventListener("click", function () {
            state.activeClip = clipIndex;
            state.activeKey = keyIndex;
            renderTimeline(state.data);
            updateViewportLabels();
            draw();
          });
          ruler.appendChild(marker);
        });
        block.appendChild(ruler);
        var axis = el("div", "kf-axis");
        axis.appendChild(el("span", null, "0.000 s"));
        axis.appendChild(el("span", null, times.length + " keys"));
        axis.appendChild(el("span", null, maxTime.toFixed(3) + " s"));
        block.appendChild(axis);

        var readout = el("div", "kf-readout");
        if (clipIndex === state.activeClip) {
          var keyIndex = Math.min(Math.max(state.activeKey, 0), times.length - 1);
          var channel = channelForSampler(clip, primary.index);
          var path = channel ? channel.path : "values";
          var nodeLabel = channel && channel.node !== null && channel.node !== undefined ? "node #" + channel.node : "no node target";
          var values = keyframeValues(primary.sampler, keyIndex, path);
          readout.appendChild(el("b", null, "Key " + keyIndex + " · t = " + times[keyIndex].toFixed(3) + " s"));
          readout.appendChild(document.createTextNode(" · " + path + " " + fmtVec(values, 4) + " · " + nodeLabel + " · " + primary.sampler.interpolation));
          if ((primary.sampler.interpolation || "") === "CUBICSPLINE") {
            readout.appendChild(document.createTextNode(" · cubic tangent layout"));
          }
        } else {
          readout.textContent = "Select a keyframe marker on this clip to read its values.";
        }
        block.appendChild(readout);
      } else {
        var note = el("p", "empty-note");
        note.textContent = "No scalar keyframe time track in this clip.";
        var firstSampler = (clip.samplers || [])[0];
        if (firstSampler && Array.isArray(firstSampler.values) && firstSampler.values.length) {
          note.textContent += " Sampler #0 values: " + fmtVec(firstSampler.values, 4) + ".";
        }
        block.appendChild(note);
      }

      var details = el("ul", "channel-list");
      (clip.channels || []).forEach(function (channel, chIndex) {
        var li = el("li");
        li.appendChild(el("b", null, "CH " + chIndex));
        var nodeText = channel.node === null || channel.node === undefined ? "no node" : "node #" + channel.node;
        var sampler = (clip.samplers || [])[channel.sampler];
        var interp = sampler ? sampler.interpolation : "?";
        li.appendChild(document.createTextNode("sampler #" + channel.sampler + " → " + nodeText + " · " + channel.path + " · " + interp));
        details.appendChild(li);
      });
      (clip.samplers || []).forEach(function (sampler, samplerIndex) {
        var li = el("li");
        li.appendChild(el("b", null, "SM " + samplerIndex));
        var tracks = Array.isArray(sampler.times) ? sampler.times.length : 0;
        li.appendChild(document.createTextNode("input accessor #" + sampler.input + " → output accessor #" + sampler.output + " · " + sampler.interpolation + " · " + (tracks ? tracks + " keyframes" : "non-scalar input")));
        details.appendChild(li);
      });
      block.appendChild(details);
      timelineEl.appendChild(block);
    });
  }

  function ghostOffset() {
    if (!state.data || !state.data.ok) {
      return null;
    }
    var info = activeClipOf(state.data);
    if (!info) {
      return null;
    }
    var clip = info.clip;
    var samplers = clip.samplers || [];
    var channels = clip.channels || [];
    for (var i = 0; i < channels.length; i++) {
      var ch = channels[i];
      if (ch.path !== "translation") {
        continue;
      }
      var sampler = samplers[ch.sampler];
      if (!sampler || sampler.interpolation === "CUBICSPLINE") {
        continue;
      }
      if (!Array.isArray(sampler.times) || state.activeKey >= sampler.times.length) {
        continue;
      }
      var values = sampler.values || [];
      var start = state.activeKey * 3;
      if (start + 3 <= values.length) {
        return [values[start], values[start + 1], values[start + 2]];
      }
    }
    return null;
  }

  function updateViewportLabels() {
    var data = state.data;
    var deg = Math.round(state.azimuth) % 360;
    if (orbitValue) {
      orbitValue.textContent = deg + "°";
    }
    if (vpOrbit) {
      vpOrbit.textContent = "ORBIT " + deg + "°";
    }
    if (orbit) {
      orbit.value = String(deg);
    }
    var geometry = (data && data.geometry) || [];
    var min = [Infinity, Infinity, Infinity];
    var max = [-Infinity, -Infinity, -Infinity];
    var verts = 0;
    var tris = 0;
    geometry.forEach(function (mesh) {
      if (mesh.bounds) {
        for (var i = 0; i < 3; i++) {
          if (mesh.bounds.min[i] < min[i]) min[i] = mesh.bounds.min[i];
          if (mesh.bounds.max[i] > max[i]) max[i] = mesh.bounds.max[i];
        }
      }
      (mesh.primitives || []).forEach(function (prim) {
        var v = Math.floor((prim.positions ? prim.positions.length : 0) / 3);
        verts += v;
        var idx = prim.indices ? prim.indices.length : 0;
        tris += Math.floor((idx >= 3 ? idx : v) / 3);
      });
    });
    if (vpBounds) {
      if (isFinite(min[0]) && isFinite(max[0])) {
        vpBounds.textContent = "BOUNDS " + min.map(function (v) { return fmt(v, 2); }).join("/") + " → " + max.map(function (v) { return fmt(v, 2); }).join("/");
      } else {
        vpBounds.textContent = "BOUNDS —";
      }
    }
    if (vpCounts) {
      vpCounts.textContent = verts + " V · " + tris + " T";
    }
  }

  function draw() {
    var data = state.data;
    var highlight = null;
    if (data && data.nodes && data.nodes[state.selectedNode]) {
      var meshIndex = data.nodes[state.selectedNode].mesh;
      if (meshIndex !== null && meshIndex !== undefined) {
        highlight = meshIndex;
      }
    }
    drawWireframe(canvas, state.geometry, {
      azimuth: state.azimuth,
      highlightMesh: highlight,
      ghostOffset: ghostOffset()
    });
  }

  function renderAll(data) {
    renderTree(data);
    renderNodeDetail(data);
    renderMaterials(data);
    renderPrimitives(data);
    renderRig(data);
    renderTimeline(data);
    if (rawEl) {
      rawEl.innerHTML = formatJson(data);
    }
    updateViewportLabels();
    draw();
  }

  function applyResult(data, elapsed, label, keepAzimuth) {
    state.data = data;
    state.previews = {};
    state.activeClip = 0;
    state.activeKey = 0;
    if (data.ok) {
      state.geometry = data.geometry || [];
      var roots = rootsOf(data);
      state.selectedNode = roots.length ? roots[0] : 0;
      if (!keepAzimuth) {
        state.azimuth = 34;
      }
      state.auto = !reduced;
      renderAll(data);
      setStatus(true, "PARSED · " + data.format + " · " + data.source.bytes + " B · " + label + " · " + elapsed.toFixed(1) + " ms · " + data.source.label);
    } else {
      state.geometry = [];
      var err = data.error || { kind: "Error", message: "unknown failure" };
      renderTree({ nodes: [] });
      renderNodeDetail({ nodes: [] });
      renderMaterials({ materials: [] });
      renderPrimitives({ meshes: [] });
      renderRig({ skins: [], images: [] });
      renderTimeline({ animations: [] });
      if (rawEl) {
        rawEl.innerHTML = formatJson(data);
      }
      vpBounds.textContent = "BOUNDS —";
      vpCounts.textContent = "0 V · 0 T";
      draw();
      setStatus(false, "PARSE ERROR · " + err.kind + " · " + err.message);
    }
  }

  function markBuiltinTab(id) {
    var buttons = tabsEl.querySelectorAll(".asset-tab");
    for (var i = 0; i < buttons.length; i++) {
      buttons[i].setAttribute("aria-selected", buttons[i].getAttribute("data-id") === id ? "true" : "false");
    }
  }

  function runBuiltin(id) {
    markBuiltinTab(id);
    setStatus(true, "PARSING · built-in specimen " + id + " …");
    window.requestAnimationFrame(function () {
      var started = performance.now();
      try {
        var text = load_builtin(id);
        var data = JSON.parse(text);
        var elapsed = performance.now() - started;
        applyResult(data, elapsed, "built-in", false);
      } catch (err) {
        setStatus(false, "ENGINE ERROR · " + (err && err.message ? err.message : String(err)));
      }
    });
  }

  function cleanPasted(raw) {
    var value = raw.trim();
    if (!value) {
      return "";
    }
    if (value.charAt(0) === "{") {
      return value;
    }
    if (value.indexOf("data:") === 0) {
      var comma = value.indexOf(",");
      if (comma >= 0) {
        value = value.slice(comma + 1);
      }
    }
    return value.replace(/\s+/g, "");
  }

  function buildTabs() {
    tabsEl.textContent = "";
    var catalog = [];
    try {
      catalog = JSON.parse(builtin_catalog());
    } catch (err) {
      setStatus(false, "Could not load the engine: " + (err && err.message ? err.message : String(err)));
      return catalog;
    }
    catalog.forEach(function (item) {
      var btn = el("button", "asset-tab");
      btn.type = "button";
      btn.setAttribute("role", "tab");
      btn.setAttribute("data-id", item.id);
      btn.setAttribute("aria-selected", "false");
      btn.title = item.note;
      btn.appendChild(el("span", "t-id", item.label));
      btn.appendChild(el("span", "t-meta", item.format + " · " + item.bytes + " B"));
      btn.addEventListener("click", function () {
        runBuiltin(item.id);
      });
      tabsEl.appendChild(btn);
    });
    return catalog;
  }

  /* Auto orbit */
  function tick(now) {
    if (state.auto && !state.dragging && state.data && state.data.ok && state.geometry.length) {
      if (state.lastTime) {
        var dt = Math.min(now - state.lastTime, 80);
        state.azimuth = (state.azimuth + dt * 0.007) % 360;
        updateViewportLabels();
        draw();
      }
      state.lastTime = now;
    } else {
      state.lastTime = now;
    }
    window.requestAnimationFrame(tick);
  }

  if (orbit) {
    orbit.addEventListener("input", function () {
      state.auto = false;
      state.azimuth = Number(orbit.value) || 0;
      updateViewportLabels();
      draw();
    });
  }

  var drag = null;
  canvas.addEventListener("pointerdown", function (ev) {
    state.auto = false;
    state.dragging = true;
    drag = { x: ev.clientX, start: state.azimuth };
    if (canvas.setPointerCapture) {
      try {
        canvas.setPointerCapture(ev.pointerId);
      } catch (err) {
        /* ignore */
      }
    }
  });
  canvas.addEventListener("pointermove", function (ev) {
    if (!state.dragging || !drag) {
      return;
    }
    var delta = ev.clientX - drag.x;
    state.azimuth = ((drag.start + delta * 0.55) % 360 + 360) % 360;
    updateViewportLabels();
    draw();
  });
  function endDrag() {
    state.dragging = false;
    drag = null;
  }
  canvas.addEventListener("pointerup", endDrag);
  canvas.addEventListener("pointercancel", endDrag);
  canvas.addEventListener("pointerleave", function () {
    if (drag) {
      endDrag();
    }
  });

  if (pasteForm) {
    pasteForm.addEventListener("submit", function (ev) {
      ev.preventDefault();
      var cleaned = cleanPasted(pasteInput ? pasteInput.value : "");
      if (!cleaned) {
        setStatus(false, "PARSE ERROR · Empty input · paste a base64 GLB or glTF JSON document");
        return;
      }
      markBuiltinTab(null);
      setStatus(true, "PARSING · pasted input …");
      var started = performance.now();
      try {
        var text = inspect_input(cleaned);
        var data = JSON.parse(text);
        var elapsed = performance.now() - started;
        applyResult(data, elapsed, "pasted", false);
      } catch (err) {
        setStatus(false, "ENGINE ERROR · " + (err && err.message ? err.message : String(err)));
      }
    });
  }

  if (pasteClear && pasteInput) {
    pasteClear.addEventListener("click", function () {
      pasteInput.value = "";
      pasteInput.focus();
    });
  }

  window.addEventListener("resize", function () {
    draw();
  });

  if (window.moongltfTheme && typeof window.moongltfTheme.onChange === "function") {
    window.moongltfTheme.onChange(function () {
      draw();
    });
  }

  try {
    var motion = window.matchMedia("(prefers-reduced-motion: reduce)");
    var onMotion = function () {
      reduced = motion.matches;
      state.auto = !reduced;
    };
    if (motion.addEventListener) {
      motion.addEventListener("change", onMotion);
    }
  } catch (err) {
    /* ignore */
  }

  var catalog = buildTabs();
  if (catalog.length) {
    var startId = "lantern";
    if (!catalog.some(function (item) { return item.id === startId; })) {
      startId = catalog[0].id;
    }
    runBuiltin(startId);
  } else {
    setStatus(false, "ENGINE ERROR · no built-in specimens were reported");
  }
  window.requestAnimationFrame(tick);
})();
