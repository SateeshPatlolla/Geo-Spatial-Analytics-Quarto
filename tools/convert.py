"""Turn the live deck's HTML into a draft Quarto document.

Usage: python3 -I convert.py live.html out.qmd chunks.json
Slides become markdown through pandoc; code cells become R chunks rebuilt from
their data-original.code attribute; hand-made SVG, canvas and script elements
are kept as raw HTML.
"""
import html, json, re, subprocess, sys
from html.parser import HTMLParser

VOID = {"area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta",
        "source", "track", "wbr"}


class Node:
    def __init__(self, tag, attrs, parent):
        self.tag, self.attrs, self.parent, self.children = tag, dict(attrs), parent, []

    def cls(self):
        return (self.attrs.get("class") or "").split()

    def find_all(self, pred):
        out = []
        for c in self.children:
            if isinstance(c, Node):
                if pred(c):
                    out.append(c)
                out.extend(c.find_all(pred))
        return out


class Builder(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=False)
        self.root = Node("root", {}, None)
        self.cur = self.root

    def handle_starttag(self, tag, attrs):
        n = Node(tag, attrs, self.cur)
        self.cur.children.append(n)
        if tag not in VOID:
            self.cur = n

    def handle_startendtag(self, tag, attrs):
        self.cur.children.append(Node(tag, attrs, self.cur))

    def handle_endtag(self, tag):
        n = self.cur
        while n is not self.root and n.tag != tag:
            n = n.parent
        if n is not self.root:
            self.cur = n.parent

    def handle_data(self, d):
        self.cur.children.append(d)

    def handle_entityref(self, name):
        self.cur.children.append(f"&{name};")

    def handle_charref(self, name):
        self.cur.children.append(f"&#{name};")

    def handle_comment(self, d):
        self.cur.children.append(f"<!--{d}-->")


def attr_str(attrs):
    parts = []
    for k, v in attrs.items():
        parts.append(k if v is None else f'{k}="{html.escape(html.unescape(v), quote=True)}"')
    return (" " + " ".join(parts)) if parts else ""


def ser(n):
    if isinstance(n, str):
        return n
    inner = "".join(ser(c) for c in n.children)
    if n.tag in VOID:
        return f"<{n.tag}{attr_str(n.attrs)}>"
    return f"<{n.tag}{attr_str(n.attrs)}>{inner}</{n.tag}>"


def text(n):
    return n if isinstance(n, str) else "".join(text(c) for c in n.children)


def svg_size(svg):
    w, h = svg.attrs.get("width", ""), svg.attrs.get("height", "")
    m1, m2 = re.match(r"([\d.]+)pt", w), re.match(r"([\d.]+)pt", h)
    if m1 and m2:
        return round(float(m1.group(1)) / 72, 2), round(float(m2.group(1)) / 72, 2)
    return None


def chunk_info(cell):
    raw = html.unescape(cell.attrs.get("data-original.code", ""))
    src = cell.find_all(lambda x: "cell-code" in x.cls())
    if src:
        code = html.unescape(text(src[0].find_all(lambda x: x.tag == "code")[0]))
    elif raw.startswith('["') and raw.endswith('"]'):
        # A list of lines, with the quotes inside them left unescaped. A "," is a
        # separator unless it reads as the R string "," (after "= ", "(" or ", ").
        inner, lines, start = raw[2:-2], [], 0
        cands = [m.start() for m in re.finditer(r'(?=",")', inner)]
        for p in cands:
            if p + 2 in cands or p < start:   # in ",","  the separator is the later one
                continue
            before, after = inner[p - 1:p], inner[p + 3:p + 4]
            if before in (" ", "(", "=") and after in (",", ")"):
                continue
            lines.append(inner[start:p])
            start = p + 3
        lines.append(inner[start:])
        code = "\n".join(lines)
    else:
        code = raw
    info = {"code": code, "classes": [c for c in cell.cls() if c != "cell"]}
    info["echo"] = bool(src)
    if src and src[0].attrs.get("data-code-line-numbers"):
        info["code_line_numbers"] = src[0].attrs["data-code-line-numbers"]
    outs = cell.find_all(lambda x: any(c.startswith("cell-output") for c in x.cls()))
    info["has_output"] = bool(outs)
    info["widget"] = bool(cell.find_all(lambda x: "html-widget" in x.cls() or "girafe" in x.attrs.get("class", "")))
    svgs = cell.find_all(lambda x: x.tag == "svg" and x.attrs.get("role") == "img")
    imgs = cell.find_all(lambda x: x.tag == "img")
    info["steps"] = [s.attrs.get("data-step") for s in cell.find_all(lambda x: "plot-step" in x.cls())]
    if svgs:
        info["size"] = svg_size(svgs[-1])
        info["alt"] = html.unescape(svgs[-1].attrs.get("aria-label", ""))
    elif imgs:
        info["alt"] = html.unescape(imgs[-1].attrs.get("alt", ""))
    info["n_plots"] = len(svgs) + len(imgs)
    return info


def main(src, out, chunks_out):
    b = Builder()
    b.feed(open(src, encoding="utf-8").read())
    slides = b.root.find_all(lambda x: "slides" in x.cls() and x.tag == "div")[0]
    sections = [c for c in slides.children if isinstance(c, Node) and c.tag == "section"]
    chunks, raws = [], []

    def replace(n):
        for i, c in enumerate(n.children):
            if not isinstance(c, Node):
                continue
            if c.tag == "img" and "data-src" in c.attrs:   # a markdown image in the source
                c.attrs["src"] = c.attrs.pop("data-src")
            elif c.tag == "img":                            # raw HTML in the source
                raws.append(ser(c))
                n.children[i] = Node("div", {"class": "RAWPH", "id": f"raw{len(raws) - 1}"}, n)
                continue
            if c.tag == "div" and "cell" in c.cls():
                chunks.append(chunk_info(c))
                n.children[i] = Node("div", {"class": "CHUNKPH", "id": f"chunk{len(chunks) - 1}"}, n)
            elif c.tag in ("svg", "canvas", "script", "iframe") or \
                    (c.tag == "div" and "plot-stack" in c.cls()):
                raws.append(ser(c))
                n.children[i] = Node("div", {"class": "RAWPH", "id": f"raw{len(raws) - 1}"}, n)
            else:
                replace(c)

    md_parts = []
    for sec in sections:
        if sec.attrs.get("id") == "title-slide":
            continue
        h2 = next(c for c in sec.children if isinstance(c, Node) and c.tag == "h2")
        sec.children.remove(h2)
        replace(sec)
        attrs = [f"#{sec.attrs['id']}"]
        attrs += ["." + c for c in sec.cls() if c not in ("slide", "level2")]
        attrs += [f'{k}="{v}"' for k, v in sec.attrs.items() if k.startswith("data-")]
        body = "".join(ser(c) for c in sec.children)
        title = "".join(ser(c) for c in h2.children)
        md_parts.append(("<h2>" + title + "</h2>", "{" + " ".join(attrs) + "}", body))

    sep = "\n<p>SLIDEBREAK</p>\n"
    doc = sep.join(f"{t}\n{b}" for t, a, b in md_parts)
    md = subprocess.run(
        ["quarto", "pandoc", "-f", "html+raw_html", "-t",
         "markdown-smart-simple_tables-multiline_tables-grid_tables+pipe_tables-raw_attribute",
         "--wrap=none"],
        input=doc, capture_output=True, text=True, check=True).stdout
    pieces = md.split("SLIDEBREAK")
    out_parts = []
    for (t, a, b), piece in zip(md_parts, pieces):
        piece = piece.strip("\n")
        piece = re.sub(r"^## (.*)$", lambda m: f"## {m.group(1)} {a}", piece, count=1, flags=re.M)
        out_parts.append(piece)
    text_md = "\n\n".join(out_parts)

    def chunk_md(i):
        c = chunks[i]
        opts = [f"#| chunk-id: {i}"]
        return "```{r}\n" + "\n".join(opts) + "\n" + c["code"] + "\n```"

    text_md = re.sub(r"::: \{#chunk(\d+) \.CHUNKPH\}\s*:::", lambda m: chunk_md(int(m.group(1))), text_md)
    text_md = re.sub(r"<div class=\"CHUNKPH\" id=\"chunk(\d+)\"></div>", lambda m: chunk_md(int(m.group(1))), text_md)
    text_md = re.sub(r"::: \{#raw(\d+) \.RAWPH\}\s*:::",
                     lambda m: "```{=html}\n" + raws[int(m.group(1))] + "\n```", text_md)
    text_md = re.sub(r"<div class=\"RAWPH\" id=\"raw(\d+)\"></div>",
                     lambda m: raws[int(m.group(1))], text_md)
    open(out, "w").write(text_md + "\n")
    json.dump(chunks, open(chunks_out, "w"), indent=1)
    print(len(sections), "sections", len(chunks), "chunks", len(raws), "raw blocks")


main(*sys.argv[1:])
