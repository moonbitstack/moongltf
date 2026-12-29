"""Generate docs/api.html from the packages' interface files and `///` comments.

Also fills the measured `<span data-stat="...">` slots across the site so the
numbers shown on pages come from the module metadata and tests. Run from the
repository root:

    python3 scripts/gen_api.py
"""

import html
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "scripts" / "templates" / "api.html"
OUT = ROOT / "docs" / "api.html"
PACKAGES = [
    {
        "name": "moongltf",
        "folder": "src",
        "route": "moonbitstack/moongltf",
        "intro": "Parse glTF 2.0 JSON and GLB v2 containers into typed records, read typed accessors over their buffers, and encode a document back to GLB.",
    },
    {
        "name": "laws",
        "folder": "src/laws",
        "route": "moonbitstack/moongltf/laws",
        "intro": "Formal invariants for chunk alignment, total length, accessor spans and PBR clamping, checked by `moon prove`.",
    },
]
DECL_FN = re.compile(
    r"^pub(?:\((?:all|open)\))?\s+(?:fn|let)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)"
)
DECL_TYPE = re.compile(
    r"^pub(?:\((?:all|open)\))?\s+(?:struct|enum|suberror|trait|typealias|type)\s+([A-Za-z_]\w*)"
)
FENCE = re.compile(r"```[^\n`]*\n(.*?)```", re.S)
STAT = re.compile(r'(<span\b[^>]*data-stat="([a-z-]+)"[^>]*>)(.*?)(</span>)', re.S)


def prose(text):
    if not text:
        return ""
    out, pos = [], 0
    for m in FENCE.finditer(text):
        out.append(paragraph(text[pos : m.start()]))
        code = html.escape(m.group(1).strip("\n"), quote=False)
        out.append(f'<pre class="sig">{code}</pre>')
        pos = m.end()
    out.append(paragraph(text[pos:]))
    return "".join(part for part in out if part)


def paragraph(text):
    blocks = [b.strip() for b in re.split(r"\n\s*\n", text.strip()) if b.strip()]
    return "".join(f"<p>{inline(block)}</p>" for block in blocks)


def inline(text):
    escaped = html.escape(" ".join(line.strip() for line in text.splitlines()), quote=False)
    return re.sub(r"`([^`]+)`", r"<code>\1</code>", escaped)


def docs_of(folder):
    """Doc comments by declared name, including struct fields and error variants."""
    out = {}
    pending = []
    owner = None
    for path in sorted((ROOT / folder).rglob("*.mbt")):
        if path.name.endswith(("_test.mbt", "_wbtest.mbt")):
            continue
        for line in path.read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if stripped == "///|":
                pending = []
                owner = None
                continue
            if stripped.startswith("///"):
                pending.append(stripped[3:].strip())
                continue
            if stripped.startswith("#"):
                continue
            if owner:
                if line.startswith("}"):
                    owner = None
                    pending = []
                    continue
                field = re.match(r"^\s+([a-z_]\w*)\s*:", line)
                variant = re.match(r"^\s+([A-Z]\w*)\s*(?:\(|$)", line)
                if field and pending:
                    out[f"{owner}.{field.group(1)}"] = "\n".join(pending)
                    pending = []
                elif variant and pending:
                    out[f"{owner}.{variant.group(1)}"] = "\n".join(pending)
                    pending = []
                else:
                    pending = []
                continue
            m = DECL_TYPE.match(line)
            if m:
                name = m.group(1)
                if pending:
                    out[name] = "\n".join(pending)
                if line.rstrip().endswith("{"):
                    owner = name
                pending = []
                continue
            m = DECL_FN.match(line)
            if m:
                name = m.group(1)
                if pending:
                    out[name] = "\n".join(pending)
                pending = []
                continue
            if stripped:
                pending = []
    return out


def items_of(folder):
    lines = (ROOT / folder / "pkg.generated.mbti").read_text(encoding="utf-8").splitlines()
    items, block, derives = [], None, []
    for line in lines:
        stripped = line.strip()
        m = re.match(r"#derive\((.*)\)$", stripped)
        if m:
            derives = [part.strip().split(".")[-1] for part in m.group(1).split(",")]
            continue
        if block is not None:
            block["lines"].append(line.rstrip())
            block["sig"].append(line.rstrip())
            if stripped == "}":
                items.append(block)
                block = None
                derives = []
            continue
        m = re.match(
            r"^pub(?:\((?:all|open)\))?\s+(struct|enum|suberror|trait)\s+(\w+)(.*)$",
            stripped,
        )
        if m:
            item = {
                "kind": m.group(1),
                "name": m.group(2),
                "sig": [line.rstrip()],
                "lines": [line.rstrip()],
                "derives": derives,
                "members": [],
            }
            derives = []
            if stripped.endswith("{"):
                block = item
            else:
                items.append(item)
            continue
        m = re.match(r"^pub fn (\w+)::(\w+)(.*)$", stripped)
        if m:
            items.append(
                {
                    "kind": "method",
                    "name": f"{m.group(1)}::{m.group(2)}",
                    "owner": m.group(1),
                    "sig": [line.rstrip()],
                    "lines": [],
                    "derives": [],
                    "members": [],
                }
            )
            continue
        m = re.match(r"^pub (?:fn|let) (\w+)(.*)$", stripped)
        if m:
            items.append(
                {
                    "kind": "fn",
                    "name": m.group(1),
                    "sig": [line.rstrip()],
                    "lines": [],
                    "derives": [],
                    "members": [],
                }
            )
            continue
        m = re.match(r"^pub impl (\w+) for (\w+)", stripped)
        if m:
            items.append(
                {
                    "kind": "impl",
                    "name": f"{m.group(1)} for {m.group(2)}",
                    "owner": m.group(2),
                    "sig": [line.rstrip()],
                    "lines": [],
                    "derives": [],
                    "members": [],
                }
            )
    for item in items:
        if item["kind"] in ("struct", "enum", "suberror", "trait"):
            member_lines = []
            for raw in item["lines"][1:]:
                text = raw.strip()
                if text == "}":
                    break
                if text:
                    member_lines.append(text)
            item["members"] = member_lines
        item.pop("lines", None)
        if item["kind"] != "fn" and not item["sig"][0].endswith("{"):
            # Single-line type blocks are complete as written.
            pass
    return items


def anchor(pkg, name):
    return f"{pkg}-{name.replace('::', '-')}".lower()


def member_key(line):
    m = re.match(r"([a-z_]\w*)\s*:", line)
    if m:
        return m.group(1)
    m = re.match(r"([A-Z]\w*)\s*(?:\(|$)", line)
    if m:
        return m.group(1)
    return line.split()[0]


def declared_names(folder):
    names = set()
    text = (ROOT / folder / "pkg.generated.mbti").read_text(encoding="utf-8")
    for line in text.splitlines():
        m = re.match(
            r"^pub(?:\((?:all|open)\))?\s+(?:fn|let|struct|enum|suberror|trait|type|typealias)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)",
            line,
        )
        if m:
            names.add(m.group(1))
    return names


def render():
    nav_parts, body_parts = [], []
    total_entries = 0
    for pkg in PACKAGES:
        name, folder = pkg["name"], pkg["folder"]
        docs, items = docs_of(folder), items_of(folder)
        fns = sorted([i for i in items if i["kind"] == "fn"], key=lambda i: i["name"].lower())
        types = sorted(
            [i for i in items if i["kind"] in ("struct", "enum", "suberror", "trait")],
            key=lambda i: i["name"].lower(),
        )
        other = [i for i in items if i["kind"] in ("method", "impl")]
        rendered = {i["name"] for i in fns} | {i["name"] for i in types}
        for item in other:
            rendered.add(item["name"])
        missing = sorted(declared_names(folder) - rendered)
        if missing:
            raise SystemExit(f"{folder}: the reference leaves out {', '.join(missing)}")

        nav = [f'<div class="api-group" data-pkg="{name}">']
        nav.append(f'<h2><span>{html.escape(name)}</span><small>{len(fns)} fn · {len(types)} ty</small></h2>')
        if fns:
            nav.append('<h3>Values</h3><ul class="api-list">')
            for item in fns:
                nav.append(
                    f'<li><a href="#{anchor(name, item["name"])}" data-name="{html.escape(item["name"])}"><span class="k">fn</span>{html.escape(item["name"])}</a></li>'
                )
            nav.append("</ul>")
        if types:
            nav.append('<h3>Types &amp; errors</h3><ul class="api-list">')
            for item in types:
                tag = "err" if item["kind"] == "suberror" else ("enum" if item["kind"] == "enum" else "ty")
                nav.append(
                    f'<li><a href="#{anchor(name, item["name"])}" data-name="{html.escape(item["name"])}"><span class="k">{tag}</span>{html.escape(item["name"])}</a></li>'
                )
            nav.append("</ul>")
        nav.append("</div>")
        nav_parts.append("\n".join(nav))

        body = [f'<section class="api-pkg" data-pkg="{name}" id="{anchor(name, "pkg")}">']
        body.append(
            f'<div class="pkg-head"><h2>{html.escape(name)}</h2><span class="pkg-route">module {pkg["route"]}</span></div>'
        )
        body.append(f'<p class="pkg-intro">{inline(pkg["intro"])}</p>')

        for item in fns:
            total_entries += 1
            doc = docs.get(item["name"], "")
            body.append(
                f'<article class="api-entry" id="{anchor(name, item["name"])}" data-name="{html.escape(item["name"])}">'
            )
            body.append(f'<h3><span class="kind">fn</span>{html.escape(item["name"])}</h3>')
            body.append(f'<pre class="sig">{html.escape(item["sig"][0], quote=False)}</pre>')
            if doc:
                body.append(f'<div class="api-doc">{prose(doc)}</div>')
            body.append("</article>")

        for item in types:
            total_entries += 1
            doc = docs.get(item["name"], "")
            tag = "error" if item["kind"] == "suberror" else item["kind"]
            body.append(
                f'<article class="api-entry" id="{anchor(name, item["name"])}" data-name="{html.escape(item["name"])}">'
            )
            body.append(
                f'<h3><span class="kind">{tag}</span>{html.escape(item["name"])}</h3>'
            )
            body.append(f'<pre class="sig">{html.escape(chr(10).join(item["sig"]), quote=False)}</pre>')
            if doc:
                body.append(f'<div class="api-doc">{prose(doc)}</div>')
            if item["members"]:
                body.append('<ul class="api-fields">')
                for member in item["members"]:
                    key = member_key(member)
                    member_doc = docs.get(f"{item['name']}.{key}", "")
                    body.append(
                        f"<li><b>{html.escape(member, quote=False)}</b><span>{inline(member_doc) if member_doc else ''}</span></li>"
                    )
                body.append("</ul>")
            if item["derives"]:
                body.append(
                    f'<div class="api-doc"><p>Derives <code>{html.escape(", ".join(item["derives"]))}</code>.</p></div>'
                )
            for member in other:
                if member.get("owner") == item["name"]:
                    total_entries += 1
                    body.append(
                        f'<div class="api-entry" id="{anchor(name, member["name"])}" data-name="{html.escape(member["name"])}">'
                        f'<h3><span class="kind">{member["kind"]}</span>{html.escape(member["name"])}</h3>'
                        f'<pre class="sig">{html.escape(member["sig"][0], quote=False)}</pre></div>'
                    )
            body.append("</article>")
        body.append("</section>")
        body_parts.append("\n".join(body))

    page = TEMPLATE.read_text(encoding="utf-8")
    page = page.replace("<!-- api:nav -->", "\n".join(nav_parts))
    page = page.replace("<!-- api:body -->", "\n".join(body_parts))
    return page, total_entries


def compute_stats():
    version = "0.0.0"
    moon_mod = (ROOT / "moon.mod").read_text(encoding="utf-8")
    m = re.search(r'^version\s*=\s*"([^"]+)"', moon_mod, re.M)
    if m:
        version = m.group(1)
    deps = len(re.findall(r'"[\w-]+/[\w-]+@[\d.]+"', moon_mod))
    functions = 0
    types = 0
    goals = 0
    for pkg in PACKAGES:
        mbti = (ROOT / pkg["folder"] / "pkg.generated.mbti").read_text(encoding="utf-8")
        functions += len(re.findall(r"^pub fn ", mbti, re.M))
        types += len(
            re.findall(r"^pub(?:\(all\)|\(open\))?\s+(?:struct|enum|suberror)\s+", mbti, re.M)
        )
    laws = (ROOT / "src" / "laws" / "pkg.generated.mbti").read_text(encoding="utf-8")
    goals = len(re.findall(r"^pub fn law_", laws, re.M))
    tests = 0
    for path in (ROOT / "src").rglob("*_test.mbt"):
        if "examples" in path.parts:
            continue
        tests += len(re.findall(r'^\s*test\s+"', path.read_text(encoding="utf-8"), re.M))
    return {
        "functions": str(functions),
        "types": str(types),
        "goals": str(goals),
        "packages": str(len(PACKAGES)),
        "tests": str(tests),
        "deps": str(deps),
        "version": version,
    }


def fill_stats(text, stats):
    def replace(match):
        key = match.group(2)
        if key not in stats:
            raise SystemExit(f"unknown data-stat key: {key}")
        return f"{match.group(1)}{stats[key]}{match.group(4)}"

    return STAT.sub(replace, text)


def main():
    api_html, entries = render()
    stats = compute_stats()
    api_html = fill_stats(api_html, stats)
    OUT.write_text(api_html, encoding="utf-8", newline="\n")
    for page in sorted((ROOT / "docs").glob("*.html")):
        if page == OUT:
            continue
        original = page.read_text(encoding="utf-8")
        updated = fill_stats(original, stats)
        if updated != original:
            page.write_text(updated, encoding="utf-8", newline="\n")
    print(f"gen_api.py: wrote {OUT.relative_to(ROOT).as_posix()} ({entries} entries); stats {stats}")


if __name__ == "__main__":
    main()
