/* moongltf — canvas drafting renderer and JSON highlighter shared by the pages. */
export function formatJson(value) {
  return highlight(value, 0);
}

function escapeHtml(text) {
  return String(text)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function highlight(value, depth) {
  var pad = "  ".repeat(depth);
  var inner = "  ".repeat(depth + 1);
  if (value === null || value === undefined) {
    return '<span class="j-null">null</span>';
  }
  var type = typeof value;
  if (type === "string") {
    return '<span class="j-str">"' + escapeHtml(JSON.stringify(value).slice(1, -1)) + '"</span>';
  }
  if (type === "number") {
    return '<span class="j-num">' + (Number.isFinite(value) ? String(value) : "null") + "</span>";
  }
  if (type === "boolean") {
    return '<span class="j-bool">' + String(value) + "</span>";
  }
  if (Array.isArray(value)) {
    if (!value.length) {
      return "[]";
    }
    var items = value.map(function (item) {
      return inner + highlight(item, depth + 1);
    });
    return "[\n" + items.join(",\n") + "\n" + pad + "]";
  }
  if (type === "object") {
    var keys = Object.keys(value);
    if (!keys.length) {
      return "{}";
    }
    var rows = keys.map(function (key) {
      return (
        inner +
        '<span class="j-key">"' +
        escapeHtml(key) +
        '"</span>: ' +
        highlight(value[key], depth + 1)
      );
    });
    return "{\n" + rows.join(",\n") + "\n" + pad + "}";
  }
  return escapeHtml(String(value));
}

function readPalette(canvas) {
  var styles = getComputedStyle(canvas);
  var pick = function (name, fallback) {
    var value = styles.getPropertyValue(name);
    return value && value.trim() ? value.trim() : fallback;
  };
  return {
    ink: pick("--ink", "#14395f"),
    soft: pick("--ink-soft", "#445f7c"),
    faint: pick("--ink-faint", "rgba(20,57,95,0.58)"),
    line: pick("--line", "rgba(20,57,95,0.24)"),
    strong: pick("--line-strong", "rgba(20,57,95,0.58)"),
    minor: pick("--grid-minor", "rgba(20,57,95,0.06)"),
    major: pick("--grid-major", "rgba(20,57,95,0.12)"),
    accent: pick("--accent", "#c4432a"),
    accent2: pick("--accent-2", "#0d7a86"),
    paper: pick("--paper", "#f2ead7")
  };
}

function collectPoints(geometry) {
  var points = [];
  if (!Array.isArray(geometry)) {
    return points;
  }
  geometry.forEach(function (mesh) {
    if (!mesh || !Array.isArray(mesh.primitives)) {
      return;
    }
    mesh.primitives.forEach(function (prim) {
      var positions = prim && prim.positions ? prim.positions : [];
      for (var i = 0; i + 2 < positions.length; i += 3) {
        points.push([positions[i], positions[i + 1], positions[i + 2], mesh.mesh]);
      }
    });
  });
  return points;
}

function projectPoint(p, cosA, sinA, cosP, sinP) {
  var x1 = p[0] * cosA - p[2] * sinA;
  var z1 = p[0] * sinA + p[2] * cosA;
  var y1 = p[1] * cosP - z1 * sinP;
  var depth = p[1] * sinP + z1 * cosP;
  return [x1, -y1, depth];
}

function edgeList(prim) {
  var indices = Array.isArray(prim.indices) ? prim.indices.slice() : [];
  var vertexCount = Math.floor((prim.positions ? prim.positions.length : 0) / 3);
  if (!indices.length) {
    for (var i = 0; i < vertexCount; i++) {
      indices.push(i);
    }
  }
  var edges = [];
  var triangles = [];
  for (var t = 0; t + 2 < indices.length; t += 3) {
    var a = indices[t];
    var b = indices[t + 1];
    var c = indices[t + 2];
    if (a < vertexCount && b < vertexCount && c < vertexCount) {
      triangles.push([a, b, c]);
      edges.push([a, b], [b, c], [c, a]);
    }
  }
  if (!triangles.length && indices.length >= 2) {
    for (var e = 0; e + 1 < indices.length; e += 2) {
      edges.push([indices[e], indices[e + 1]]);
    }
  }
  return { edges: edges, triangles: triangles, indices: indices };
}

export function drawWireframe(canvas, geometry, options) {
  if (!canvas) {
    return;
  }
  var opts = options || {};
  var palette = readPalette(canvas);
  var cssWidth = canvas.clientWidth || 640;
  var cssHeight = canvas.clientHeight || Math.round(cssWidth * 0.625);
  var dpr = Math.min(window.devicePixelRatio || 1, 2);
  var width = Math.max(1, Math.round(cssWidth * dpr));
  var height = Math.max(1, Math.round(cssHeight * dpr));
  if (canvas.width !== width || canvas.height !== height) {
    canvas.width = width;
    canvas.height = height;
  }
  var ctx = canvas.getContext("2d");
  if (!ctx) {
    return;
  }
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  ctx.clearRect(0, 0, cssWidth, cssHeight);

  /* Drafting grid */
  ctx.lineWidth = 1;
  for (var gx = 0.5; gx < cssWidth; gx += 20) {
    ctx.strokeStyle = Math.round(gx) % 100 === 0 || Math.round(gx) % 100 === 1 ? palette.major : palette.minor;
    ctx.beginPath();
    ctx.moveTo(Math.round(gx) + 0.5, 0);
    ctx.lineTo(Math.round(gx) + 0.5, cssHeight);
    ctx.stroke();
  }
  for (var gy = 0.5; gy < cssHeight; gy += 20) {
    ctx.strokeStyle = Math.round(gy) % 100 === 0 || Math.round(gy) % 100 === 1 ? palette.major : palette.minor;
    ctx.beginPath();
    ctx.moveTo(0, Math.round(gy) + 0.5);
    ctx.lineTo(cssWidth, Math.round(gy) + 0.5);
    ctx.stroke();
  }

  /* Corner registration marks */
  ctx.strokeStyle = palette.strong;
  ctx.lineWidth = 1;
  var m = 10;
  var len = 14;
  [[m, m, 1, 1], [cssWidth - m, m, -1, 1], [m, cssHeight - m, 1, -1], [cssWidth - m, cssHeight - m, -1, -1]].forEach(function (c) {
    ctx.beginPath();
    ctx.moveTo(c[0] + c[2] * len, c[1]);
    ctx.lineTo(c[0], c[1]);
    ctx.lineTo(c[0], c[1] + c[3] * len);
    ctx.stroke();
  });

  var points = collectPoints(geometry);
  if (!points.length) {
    ctx.fillStyle = palette.faint;
    ctx.font = '11px "IBM Plex Mono", monospace';
    ctx.textAlign = "center";
    ctx.fillText("NO GEOMETRY IN THIS ASSET", cssWidth / 2, cssHeight / 2);
    return;
  }

  var azimuth = ((opts.azimuth === undefined ? 34 : opts.azimuth) * Math.PI) / 180;
  var pitch = ((opts.pitch === undefined ? 28 : opts.pitch) * Math.PI) / 180;
  var cosA = Math.cos(azimuth);
  var sinA = Math.sin(azimuth);
  var cosP = Math.cos(pitch);
  var sinP = Math.sin(pitch);

  var projected = points.map(function (p) {
    return projectPoint(p, cosA, sinA, cosP, sinP);
  });
  var minX = Infinity;
  var maxX = -Infinity;
  var minY = Infinity;
  var maxY = -Infinity;
  projected.forEach(function (p) {
    if (p[0] < minX) minX = p[0];
    if (p[0] > maxX) maxX = p[0];
    if (p[1] < minY) minY = p[1];
    if (p[1] > maxY) maxY = p[1];
  });
  var spanX = Math.max(maxX - minX, 1e-4);
  var spanY = Math.max(maxY - minY, 1e-4);
  var padX = Math.max(54, cssWidth * 0.12);
  var padY = Math.max(48, cssHeight * 0.15);
  var scale = Math.min((cssWidth - padX * 2) / spanX, (cssHeight - padY * 2) / spanY);
  if (!Number.isFinite(scale) || scale <= 0) {
    scale = 1;
  }
  var offsetX = cssWidth / 2 - ((minX + maxX) / 2) * scale;
  var offsetY = cssHeight / 2 - ((minY + maxY) / 2) * scale;

  var project = function (p) {
    var q = projectPoint(p, cosA, sinA, cosP, sinP);
    return [q[0] * scale + offsetX, q[1] * scale + offsetY, q[2]];
  };

  var boundsMin = [Infinity, Infinity, Infinity];
  var boundsMax = [-Infinity, -Infinity, -Infinity];
  points.forEach(function (p) {
    for (var i = 0; i < 3; i++) {
      if (p[i] < boundsMin[i]) boundsMin[i] = p[i];
      if (p[i] > boundsMax[i]) boundsMax[i] = p[i];
    }
  });

  function drawWire(offset, style) {
    var dx = offset ? offset[0] : 0;
    var dy = offset ? offset[1] : 0;
    var dz = offset ? offset[2] : 0;
    ctx.save();
    ctx.lineJoin = "round";
    ctx.lineCap = "round";
    geometry.forEach(function (mesh) {
      if (!mesh || !Array.isArray(mesh.primitives)) {
        return;
      }
      var isHot = opts.highlightMesh !== undefined && opts.highlightMesh !== null && mesh.mesh === opts.highlightMesh;
      mesh.primitives.forEach(function (prim) {
        var positions = prim && prim.positions ? prim.positions : [];
        var vcount = Math.floor(positions.length / 3);
        if (!vcount) {
          return;
        }
        var world = [];
        for (var i = 0; i < vcount; i++) {
          world.push([
            positions[i * 3] + dx,
            positions[i * 3 + 1] + dy,
            positions[i * 3 + 2] + dz
          ]);
        }
        var projectedV = world.map(project);
        var eg = edgeList(prim);
        if (style === "ghost") {
          ctx.strokeStyle = palette.accent;
          ctx.lineWidth = 1;
          ctx.setLineDash([4, 4]);
          ctx.globalAlpha = 0.8;
          eg.edges.forEach(function (e) {
            var a = projectedV[e[0]];
            var b = projectedV[e[1]];
            if (!a || !b) return;
            ctx.beginPath();
            ctx.moveTo(a[0], a[1]);
            ctx.lineTo(b[0], b[1]);
            ctx.stroke();
          });
          ctx.setLineDash([]);
          ctx.globalAlpha = 1;
          return;
        }
        /* Translucent facet fill so overlapping faces read with depth. */
        var tris = eg.triangles.map(function (tri, index) {
          var a = projectedV[tri[0]];
          var b = projectedV[tri[1]];
          var c = projectedV[tri[2]];
          return { a: a, b: b, c: c, depth: (a[2] + b[2] + c[2]) / 3, index: index };
        });
        tris.sort(function (p, q) {
          return p.depth - q.depth;
        });
        tris.forEach(function (tri, idx) {
          var ex = tri.b[0] - tri.a[0];
          var ey = tri.b[1] - tri.a[1];
          var fx = tri.c[0] - tri.a[0];
          var fy = tri.c[1] - tri.a[1];
          var facing = ex * fy - ey * fx;
          ctx.beginPath();
          ctx.moveTo(tri.a[0], tri.a[1]);
          ctx.lineTo(tri.b[0], tri.b[1]);
          ctx.lineTo(tri.c[0], tri.c[1]);
          ctx.closePath();
          ctx.fillStyle = facing >= 0 ? palette.accent2 : palette.accent;
          var shade = (idx % 3 === 0 ? 0.14 : idx % 3 === 1 ? 0.085 : 0.055);
          ctx.globalAlpha = isHot ? shade + 0.1 : shade + (facing >= 0 ? 0.04 : 0.0);
          ctx.fill();
          ctx.globalAlpha = 1;
        });
        ctx.strokeStyle = isHot ? palette.accent2 : palette.ink;
        ctx.globalAlpha = opts.highlightMesh === undefined || opts.highlightMesh === null || isHot ? 0.9 : 0.38;
        ctx.lineWidth = isHot ? 1.6 : 1.1;
        eg.edges.forEach(function (e) {
          var a = projectedV[e[0]];
          var b = projectedV[e[1]];
          if (!a || !b) return;
          ctx.beginPath();
          ctx.moveTo(a[0], a[1]);
          ctx.lineTo(b[0], b[1]);
          ctx.stroke();
        });
        ctx.globalAlpha = 1;
        /* Vertex pips */
        if (vcount <= 240) {
          ctx.fillStyle = isHot ? palette.accent : palette.accent2;
          projectedV.forEach(function (v, idx) {
            if (idx % Math.max(1, Math.round(vcount / 120)) !== 0) return;
            ctx.fillRect(Math.round(v[0]) - 1.5, Math.round(v[1]) - 1.5, 3, 3);
          });
        }
      });
    });
    ctx.restore();
  }

  if (opts.ghostOffset) {
    drawWire(opts.ghostOffset, "ghost");
  }
  drawWire(null, "solid");

  /* Bounding box ticks along the projected extents */
  ctx.strokeStyle = palette.line;
  ctx.lineWidth = 1;
  ctx.setLineDash([2, 4]);
  var corners = [
    [boundsMin[0], boundsMin[1], boundsMin[2]],
    [boundsMax[0], boundsMax[1], boundsMax[2]]
  ];
  var pa = project(corners[0]);
  var pb = project(corners[1]);
  ctx.strokeRect(Math.min(pa[0], pb[0]), Math.min(pa[1], pb[1]), Math.abs(pb[0] - pa[0]), Math.abs(pb[1] - pa[1]));
  ctx.setLineDash([]);

  /* Axis triad in the lower-left corner */
  var ox = 38;
  var oy = cssHeight - 34;
  var axisLen = 24;
  var axes = [
    { v: [1, 0, 0], label: "X", color: palette.accent },
    { v: [0, 1, 0], label: "Y", color: palette.accent2 },
    { v: [0, 0, 1], label: "Z", color: palette.ink }
  ];
  ctx.font = '10px "IBM Plex Mono", monospace';
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  axes.forEach(function (axis) {
    var q = projectPoint(axis.v, cosA, sinA, cosP, sinP);
    var ex = ox + q[0] * axisLen;
    var ey = oy + q[1] * axisLen;
    ctx.strokeStyle = axis.color;
    ctx.lineWidth = 1.2;
    ctx.beginPath();
    ctx.moveTo(ox, oy);
    ctx.lineTo(ex, ey);
    ctx.stroke();
    ctx.fillStyle = axis.color;
    ctx.fillText(axis.label, ex + q[0] * 8, ey + q[1] * 8);
  });
  ctx.fillStyle = palette.strong;
  ctx.fillRect(ox - 2, oy - 2, 4, 4);
}
