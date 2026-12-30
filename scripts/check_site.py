"""Static checks for the moongltf documentation site.

Verifies the five-piece structure, English-only markup, shared navigation,
custom scrollbars, selection guards, generated API freshness and measured
statistics. Run from the repository root after building the browser engine:

    python3 scripts/check_site.py
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"
PAGES = ["index.html", "guide.html", "api.html", "inspector.html"]
REQUIRED = [
    "docs/index.html",
    "docs/guide.html",
    "docs/api.html",
    "docs/inspector.html",
    "docs/assets/site.css",
    "docs/assets/home.css",
    "docs/assets/guide.css",
    "docs/assets/api.css",
    "docs/assets/inspector.css",
    "docs/assets/footer.css",
    "docs/assets/responsive.css",
    "docs/assets/site.js",
    "docs/assets/blueprint.js",
    "docs/assets/home.js",
    "docs/assets/inspector.js",
    "docs/assets/api.js",
    "docs/assets/logo.svg",
    "docs/assets/logo-a2.svg",
    "docs/assets/logo-c0.svg",
    "docs/assets/logo-dark.svg",
    "docs/assets/logo-a2-dark.svg",
    "docs/assets/logo-c0-dark.svg",
    "docs/engine/moongltf.js",
    "docs/skills/moongltf/SKILL.md",
    "README.md",
    "scripts/gen_api.py",
    "scripts/check_snippets.py",
    "scripts/check_site.py",
    "scripts/templates/api.html",
    ".github/workflows/docs.yml",
    ".github/workflows/ci.yml",
]
ALLOWED_EXTERNAL = (
    "https://github.com/moonbitstack/moongltf",
    "https://fonts.googleapis.com",
    "https://fonts.gstatic.com",
)
CJK = re.compile(r"[\u3000-\u303f\u3400-\u4dbf\u4e00-\u9fff\uf900-\ufaff\uff00-\uffef]")

errors = []
checks = 0


def fail(message):
    errors.append(message)


def ok(condition, message):
    global checks
    checks += 1
    if not condition:
        fail(message)
    return condition


def read(rel):
    return (ROOT / rel).read_text(encoding="utf-8")


def strip_css_comments(text):
    return re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.S)


def block_ranges(text, header_predicate):
    """Line ranges covered by top-level blocks whose prelude satisfies the predicate."""
    ranges = []
    i, n = 0, len(text)
    while i < n:
        if text[i] == "{":
            depth = 1
            j = i + 1
            while j < n and depth:
                if text[j] == "{":
                    depth += 1
                elif text[j] == "}":
                    depth -= 1
                j += 1
            start = text.rfind("}", 0, i) + 1
            prelude = text[start:i].strip()
            if header_predicate(prelude):
                ranges.append((i, j, text.count("\n", 0, i) + 1, text.count("\n", 0, j) + 1))
            i = j
        else:
            i += 1
    return ranges


def check_required_files():
    for rel in REQUIRED:
        path = ROOT / rel
        ok(path.is_file() and path.stat().st_size > 0, f"missing required file: {rel}")
    engine = ROOT / "docs/engine/moongltf.js"
    if engine.is_file():
        text = engine.read_text(encoding="utf-8", errors="replace")
        for name in ("load_builtin", "builtin_catalog", "inspect_input", "preview_texture"):
            ok(name in text, f"docs/engine/moongltf.js does not expose {name}")
    ok("docs/engine/" in read(".gitignore"), ".gitignore does not ignore docs/engine/")
    ok("src/examples/" in read(".moonignore"), ".moonignore does not ignore src/examples/")
    ok("supported_targets" not in read("moon.mod"), "moon.mod must not declare supported_targets")


def check_workflows():
    docs_yml = read(".github/workflows/docs.yml")
    ci_yml = read(".github/workflows/ci.yml")
    for needle in [
        "name: Docs",
        "ubuntu-26.04",
        "actions/configure-pages@v6",
        "enablement: true",
        "actions/upload-pages-artifact@v5",
        "actions/deploy-pages@v5",
        "src/examples/browser",
        "docs/engine/moongltf.js",
        "scripts/gen_api.py",
        "scripts/check_snippets.py",
        "scripts/check_site.py",
        "git diff --exit-code",
    ]:
        ok(needle in docs_yml, f"docs.yml is missing: {needle}")
    for needle in [
        "name: Check and Test",
        "ubuntu-26.04",
        "macos-26",
        "windows-2025",
        "moon check --target all --deny-warn",
        "moon build --target all",
        "moon test --target all",
        "scripts/check_snippets.py",
        "agentskills validate",
    ]:
        ok(needle in ci_yml, f"ci.yml is missing: {needle}")
    ok("gh-pages" not in docs_yml, "docs.yml must deploy through Pages actions, not gh-pages")


def check_html_pages():
    for page in PAGES:
        rel = f"docs/{page}"
        text = read(rel)
        for needle in [
            "<!DOCTYPE html>",
            '<html lang="en"',
            'meta charset="utf-8"',
            'name="viewport"',
            'id="light-toggle"',
            'id="light-panel"',
            'data-theme-choice="system"',
            'data-theme-choice="light"',
            'data-theme-choice="dark"',
            'data-theme-choice="scheduled"',
            'id="tz-button"',
            'id="tz-menu"',
            'data-stat="version"',
        ]:
            ok(needle in text, f"{rel}: missing {needle}")
        favicon = re.search(r'<link rel="icon" href="([^"]+)"', text)
        if ok(favicon is not None, f"{rel}: favicon link missing"):
            href = favicon.group(1)
            ok(href.startswith("data:image/svg+xml,"), f"{rel}: favicon must be an SVG data URI")
            ok("xmlns='http://www.w3.org/2000/svg'" in href, f"{rel}: favicon data URI lacks single-quoted xmlns")
            ok('"' not in href, f"{rel}: favicon data URI must use single quotes inside")
        for target in ["index.html", "guide.html", "api.html", "inspector.html", "https://github.com/moonbitstack/moongltf"]:
            occurrences = text.count(f'href="{target}"')
            ok(occurrences >= 2, f"{rel}: {target} should be linked in header and footer")
        ok(CJK.search(text) is None, f"{rel}: contains CJK characters; the site is English-only")
        ok("hreflang" not in text, f"{rel}: language switcher is not part of this batch")
        for m in re.finditer(r'(?:href|src)="([^"]+)"', text):
            url = m.group(1)
            if url.startswith(("data:", "#", "mailto:")):
                continue
            if url.startswith("http"):
                ok(url.startswith(ALLOWED_EXTERNAL), f"{rel}: external URL not allowlisted: {url}")
                continue
            path_part = url.split("#", 1)[0].split("?", 1)[0]
            if path_part:
                target = (DOCS / path_part).resolve()
                ok(target.exists(), f"{rel}: broken local reference {url}")
            if url.startswith("#"):
                anchor = url[1:]
                ok(f'id="{anchor}"' in text, f"{rel}: missing anchor target {url}")
        # Anchor fragments on same-page links
        for m in re.finditer(r'href="#([^"]+)"', text):
            ok(f'id="{m.group(1)}"' in text or m.start() < 0, f"{rel}: missing anchor #{m.group(1)}")
        # No placeholder leftovers.
        ok("<!-- api:" not in text and "{{" not in text and "CHANGE-ME" not in text, f"{rel}: template leftover found")
        # No side border combined with rounded corners inline.
        for m in re.finditer(r'style="([^"]*)"', text):
            style = m.group(1)
            if re.search(r"border-(left|top)", style) and re.search(r"border-radius", style):
                fail(f"{rel}: inline side border combined with border-radius")
        # duplicate ids
        ids = re.findall(r'\bid="([^"]+)"', text)
        duplicates = sorted({x for x in ids if ids.count(x) > 1})
        ok(not duplicates, f"{rel}: duplicate ids {duplicates}")

    index = read("docs/index.html")
    ok('<script type="module" src="assets/home.js"></script>' in index, "index.html: missing home module")
    ok('id="home-canvas"' in index, "index.html: missing live specimen canvas")
    inspector = read("docs/inspector.html")
    ok('<script type="module" src="assets/inspector.js"></script>' in inspector, "inspector.html: missing inspector module")
    for elem in ["preview", "node-tree", "materials", "primitives", "timeline", "raw-json", "paste-form"]:
        ok(f'id="{elem}"' in inspector, f"inspector.html: missing #{elem}")
    api = read("docs/api.html")
    ok('<script type="module" src="assets/api.js"></script>' in api, "api.html: missing filter module")
    guide = read("docs/guide.html")
    ok(guide.count("<pre class=\"output\">") >= 7, "guide.html: expected measured output panels")
    ok(guide.count('data-lang="mbt"') >= 9, "guide.html: expected compiled MoonBit details")


def check_css():
    files = sorted((DOCS / "assets").glob("*.css"))
    combined = "\n".join(strip_css_comments(f.read_text(encoding="utf-8")) for f in files)
    ok("::-webkit-scrollbar" in combined, "site.css: no custom scrollbar rules")
    ok("::-webkit-scrollbar-thumb" in combined, "site.css: no custom scrollbar thumb")
    ok("user-select: none" in combined, "site.css: missing user-select none")
    ok("user-select: text" in combined, "site.css: missing user-select text override")
    ok("font-variant-ligatures: no-contextual" in combined, "site.css: missing ligature suppression")
    ok("prefers-reduced-motion: reduce" in combined, "site.css: missing reduced motion query")
    ok("minmax(0, 1fr)" in combined or "minmax(0,1fr)" in combined, "site.css: grid columns must use minmax(0, 1fr)")
    ok("overflow-wrap: anywhere" in combined, "site.css: missing overflow-wrap: anywhere")
    ok("scrollbar-gutter" not in combined, "site.css: unexpected scrollbar-gutter")
    for path in files:
        label = path.relative_to(ROOT).as_posix()
        css = strip_css_comments(path.read_text(encoding="utf-8"))
        ok(CJK.search(css) is None, f"{label}: contains CJK characters")
        standard = block_ranges(css, lambda p: p.startswith("@supports not selector(::-webkit-scrollbar)"))
        for m in re.finditer(r"(scrollbar-width|scrollbar-color)\s*:", css):
            pos = m.start()
            line = css.count("\n", 0, pos) + 1
            ok(
                any(a <= pos < b for a, b, _, _ in standard),
                f"{label}:{line}: {m.group(1)} must stay inside @supports not selector(::-webkit-scrollbar)",
            )
        # No side border plus rounded corner in the same rule.
        for m in re.finditer(r"([^{}]+)\{([^{}]*)\}", css):
            selector, body = m.group(1).strip(), m.group(2)
            if re.search(r"border-(left|top)\s*(?:-width)?\s*:", body) and re.search(
                r"border-radius\s*:\s*(?!0(?:[;\s}]|$))", body
            ):
                line = css.count("\n", 0, m.start()) + 1
                fail(f"{label}:{line}: side border combined with border-radius in {selector[:60]!r}")
        # Every radius declaration must be a full circle, zero or a scrollbar pill.
        for m in re.finditer(r"border-radius\s*:\s*([^;]+);", css):
            value = m.group(1).strip()
            if "99px" in value:
                ok("::-webkit-scrollbar" in css[max(0, m.start() - 160) : m.start()], f"{label}: 99px radius outside scrollbar")
            else:
                ok(value in ("0", "50%") or "var(" in value, f"{label}: unexpected border-radius {value}")


def check_js():
    for rel in ["docs/assets/site.js", "docs/assets/blueprint.js", "docs/assets/home.js", "docs/assets/inspector.js", "docs/assets/api.js"]:
        ok(CJK.search(read(rel)) is None, f"{rel}: contains CJK characters")
    site = read("docs/assets/site.js")
    for needle in [
        "sessionStorage",
        'getEntriesByType("navigation")',
        "reload",
        "scheduled",
        "hour >= 7 && hour < 19",
        "supportedValuesOf",
        "at-top",
        "dragstart",
        "ctrlKey",
        "metaKey",
        'closest("pre")',
        "clipboard",
        "moongltf-mark",
        "logo-a2.svg",
        "logo-c0.svg",
        "logo-dark.svg",
        "logo-a2-dark.svg",
        "logo-c0-dark.svg",
        "pickBrandMark",
        "applyBrandMark",
    ]:
        ok(needle in site, f"site.js: missing {needle}")
    home = read("docs/assets/home.js")
    inspector = read("docs/assets/inspector.js")
    for name, text in [("home.js", home), ("inspector.js", inspector)]:
        ok('../engine/moongltf.js' in text, f"{name}: does not import the compiled engine")
    for needle in ["builtin_catalog", "load_builtin", "drawWireframe"]:
        ok(needle in home, f"home.js: missing {needle}")
    for needle in ["inspect_input", "load_builtin", "builtin_catalog", "preview_texture", "formatJson", "drawWireframe"]:
        ok(needle in inspector, f"inspector.js: missing {needle}")
    ok("innerHTML" in inspector and "formatJson" in inspector, "inspector.js: raw JSON should use the highlighter")
    ok(not re.search(r"innerHTML\s*=\s*data\.", inspector), "inspector.js: raw asset data must not be injected as HTML")


def check_logo_and_readme():
    logo = read("docs/assets/logo.svg")
    ok(logo.lstrip().startswith("<svg"), "logo.svg: must be an SVG document")
    ok("xmlns=" in logo and "viewBox=" in logo, "logo.svg: missing namespace or viewBox")
    ok("<image" not in logo and "<text" not in logo, "logo.svg: must be a pure vector mark without raster or text")
    ok(logo.count("<polygon") == 5, "logo.svg: expected five flat crystal facets")
    ok("fill-opacity" not in logo, "logo.svg: the main mark stays opaque flat colour")
    alt = read("docs/assets/logo-a2.svg")
    ok(alt.lstrip().startswith("<svg") and "viewBox=" in alt, "logo-a2.svg: must be an SVG mark")
    ok(alt.count("<polygon") == 5 and 'fill-opacity=".25"' in alt, "logo-a2.svg: expected the 25% wash crystal")
    ok("stroke-dasharray" in alt, "logo-a2.svg: expected the dashed hidden edges")
    cube = read("docs/assets/logo-c0.svg")
    ok(cube.lstrip().startswith("<svg") and "viewBox=" in cube, "logo-c0.svg: must be an SVG mark")
    ok(cube.count("<polygon") == 3, "logo-c0.svg: expected the clean three-face cube")
    ok("<image" not in cube and "<text" not in cube, "logo-c0.svg: must be a pure vector mark")
    for night, polys in [
        ("docs/assets/logo-dark.svg", 5),
        ("docs/assets/logo-a2-dark.svg", 5),
        ("docs/assets/logo-c0-dark.svg", 3),
    ]:
        mark = read(night)
        ok(mark.lstrip().startswith("<svg") and "viewBox=" in mark, f"{night.split('/')[-1]}: must be an SVG mark")
        ok(mark.count("<polygon") == polys, f"{night.split('/')[-1]}: expected {polys} facets")
        ok("<image" not in mark and "<text" not in mark, f"{night.split('/')[-1]}: must be a pure vector mark")
        ok('rx="23"' not in mark, f"{night.split('/')[-1]}: night mark must sit transparent without the paper plate")
        ok(mark.count("mask") >= 2, f"{night.split('/')[-1]}: expected a transparent gap mask")
    cube_night = read("docs/assets/logo-c0-dark.svg")
    ok("M60 18.43L60 59.57" not in cube_night, "logo-c0-dark.svg: the top face must stay one solid diamond")
    readme = read("README.md")
    ok("docs/assets/logo.svg" in readme, "README.md: missing logo reference")
    for target in [
        "https://moonbitstack.github.io/moongltf/",
        "https://moonbitstack.github.io/moongltf/guide.html",
        "https://moonbitstack.github.io/moongltf/api.html",
        "https://mooncakes.io/docs/moonbitstack/moongltf",
    ]:
        ok(target in readme, f"README.md: missing entry link {target}")
    ok(CJK.search(readme) is None, "README.md: contains CJK characters")
    skill = read("docs/skills/moongltf/SKILL.md")
    ok(skill.startswith("---\nname: moongltf\n"), "SKILL.md: frontmatter must start with name: moongltf")
    ok("description:" in skill, "SKILL.md: missing description")


def check_api_and_stats():
    sys.path.insert(0, str(ROOT / "scripts"))
    import gen_api

    stats = gen_api.compute_stats()
    expected_api, _ = gen_api.render()
    expected_api = gen_api.fill_stats(expected_api, stats)
    actual_api = read("docs/api.html")
    ok(actual_api == expected_api, "docs/api.html is stale; run python3 scripts/gen_api.py")
    # Every public name in every mbti has an anchor in api.html.
    for pkg in gen_api.PACKAGES:
        folder = ROOT / pkg["folder"]
        mbti = (folder / "pkg.generated.mbti").read_text(encoding="utf-8")
        for name in re.findall(
            r"^pub(?:\((?:all|open)\))?\s+(?:fn|let|struct|enum|suberror|trait|type|typealias)\s+([A-Za-z_]\w*(?:::[A-Za-z_]\w*)?)",
            mbti,
            re.M,
        ):
            anchor = gen_api.anchor(pkg["name"], name)
            ok(f'id="{anchor}"' in actual_api, f"api.html: missing entry for {pkg['name']}.{name}")
    # Stats on pages must match computed values.
    stat_re = re.compile(r'<span\b[^>]*data-stat="([a-z-]+)"[^>]*>(.*?)</span>', re.S)
    for page in sorted(DOCS.glob("*.html")):
        text = page.read_text(encoding="utf-8")
        for key, value in stat_re.findall(text):
            if key not in stats:
                fail(f"{page.relative_to(ROOT).as_posix()}: unknown data-stat key {key}")
            else:
                ok(
                    value == stats[key],
                    f"{page.relative_to(ROOT).as_posix()}: data-stat {key} is {value!r}, expected {stats[key]!r}",
                )
    keys_used = set()
    for page in sorted(DOCS.glob("*.html")):
        keys_used.update(k for k, _ in stat_re.findall(page.read_text(encoding="utf-8")))
    ok({"functions", "types", "goals", "packages", "version"} <= keys_used, "site: measured statistic slots are incomplete")


def main():
    check_required_files()
    check_workflows()
    check_html_pages()
    check_css()
    check_js()
    check_logo_and_readme()
    check_api_and_stats()
    if errors:
        print(f"check_site.py: {len(errors)} problem(s) across {checks} checks:")
        for item in errors:
            print(" - " + item)
        return 1
    print(f"check_site.py: {checks} checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
