"""Builds docs/Final_Submission_Report.pdf from docs/Final_Submission_Report.md (reportlab only).

Handles the Markdown subset used in the report: headings, paragraphs, bullet/numbered lists,
pipe tables, images, and **bold** / *italic* / `code` inline markup.
Run:  python docs/build_final_pdf.py
"""
import os
import re
from xml.sax.saxutils import escape

from PIL import Image as PILImage
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (BaseDocTemplate, Frame, Image, KeepTogether, LongTable, PageTemplate,
                                Paragraph, Spacer, TableStyle)

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "Final_Submission_Report.md")
OUT = os.path.join(HERE, "Final_Submission_Report.pdf")
TITLE = "BazarBD Module 9 - Final Submission Report"

NAVY = colors.HexColor("#232F3E")
GREY = colors.HexColor("#F2F3F3")

ss = getSampleStyleSheet()
base = ParagraphStyle("base", parent=ss["Normal"], fontName="Helvetica", fontSize=9.5, leading=13.2, alignment=TA_LEFT)
H1 = ParagraphStyle("H1", parent=base, fontName="Helvetica-Bold", fontSize=20, leading=25, textColor=NAVY, spaceAfter=6)
H2 = ParagraphStyle("H2", parent=base, fontName="Helvetica-Bold", fontSize=14, leading=18, textColor=NAVY, spaceBefore=14, spaceAfter=5)
H3 = ParagraphStyle("H3", parent=base, fontName="Helvetica-Bold", fontSize=11, leading=14.5, textColor=NAVY, spaceBefore=9, spaceAfter=3)
BUL = ParagraphStyle("BUL", parent=base, leftIndent=14, bulletIndent=3, spaceAfter=2)
P = ParagraphStyle("P", parent=base, spaceAfter=5)
CELL = ParagraphStyle("CELL", parent=base, fontSize=8, leading=10)
CELL_S = ParagraphStyle("CELL_S", parent=base, fontSize=6.6, leading=8.2)
CELLH = ParagraphStyle("CELLH", parent=CELL, fontName="Helvetica-Bold", textColor=colors.white)
CELLH_S = ParagraphStyle("CELLH_S", parent=CELL_S, fontName="Helvetica-Bold", textColor=colors.white)

# Standard PDF fonts cover Latin-1 only; map anything else so no black boxes appear
SANITIZE = {"–": "-", "—": "-", "‘": "'", "’": "'", "“": '"', "”": '"', "→": "->", "…": "..."}


def clean(s):
    for k, v in SANITIZE.items():
        s = s.replace(k, v)
    return s.encode("latin-1", "replace").decode("latin-1")


def inline(text):
    """Markdown inline -> reportlab mini-HTML."""
    text = clean(text)
    parts = re.split(r"(`[^`]+`)", text)
    out = []
    for part in parts:
        if part.startswith("`") and part.endswith("`") and len(part) > 1:
            out.append('<font face="Courier" size="8.5" color="#8B0000">%s</font>' % escape(part[1:-1]))
        else:
            seg = escape(part)
            seg = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", seg)
            seg = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<i>\1</i>", seg)
            out.append(seg)
    return "".join(out)


def make_table(rows):
    ncol = len(rows[0])
    small = ncol >= 7
    cs, hs = (CELL_S, CELLH_S) if small else (CELL, CELLH)
    data = []
    for r, row in enumerate(rows):
        row = (row + [""] * ncol)[:ncol]
        data.append([Paragraph(inline(c.strip()), hs if r == 0 else cs) for c in row])
    avail = A4[0] - 4.0 * cm
    # width share ~ sqrt of the longest cell (bounded) so long text columns get room without starving others
    weights = []
    for c in range(ncol):
        longest = max(len(rows[r][c]) if c < len(rows[r]) else 0 for r in range(len(rows)))
        weights.append(min(max(longest, 6), 70) ** 0.6)
    tot = sum(weights)
    widths = [avail * w / tot for w in weights]
    t = LongTable(data, colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
        ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#B0B7BF")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, GREY]),
        ("LEFTPADDING", (0, 0), (-1, -1), 3), ("RIGHTPADDING", (0, 0), (-1, -1), 3),
        ("TOPPADDING", (0, 0), (-1, -1), 2), ("BOTTOMPADDING", (0, 0), (-1, -1), 2),
    ]))
    return t


def make_image(alt, rel):
    path = os.path.normpath(os.path.join(HERE, rel))
    if not os.path.exists(path):
        return Paragraph("[missing image: %s]" % escape(rel), P)
    w, h = PILImage.open(path).size
    maxw, maxh = A4[0] - 4.0 * cm, 12.5 * cm
    scale = min(maxw / w, maxh / h, 1.0 if w < maxw else maxw / w)
    img = Image(path, width=w * scale, height=h * scale)
    cap = Paragraph("<i>%s</i>" % inline(alt), ParagraphStyle("cap", parent=base, fontSize=8, textColor=colors.HexColor("#555555")))
    return KeepTogether([img, cap, Spacer(1, 6)])


def parse(md):
    flow = []
    lines = md.splitlines()
    i = 0
    para = []

    def flush():
        nonlocal para
        if para:
            flow.append(Paragraph(inline(" ".join(s.strip() for s in para)), P))
            para = []

    while i < len(lines):
        ln = lines[i]
        s = ln.strip()
        if not s:
            flush(); i += 1; continue
        m = re.match(r"^(#{1,3})\s+(.*)$", s)
        if m:
            flush()
            lvl, txt = len(m.group(1)), m.group(2)
            flow.append(Paragraph(inline(txt), {1: H1, 2: H2, 3: H3}[lvl]))
            i += 1; continue
        m = re.match(r"^!\[(.*?)\]\((.*?)\)$", s)
        if m:
            flush(); flow.append(make_image(m.group(1), m.group(2))); i += 1; continue
        if s.startswith("|"):
            flush()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                cells = [c for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r"\s*:?-{2,}:?\s*", c) for c in cells):
                    rows.append(cells)
                i += 1
            flow.append(make_table(rows)); flow.append(Spacer(1, 7)); continue
        m = re.match(r"^(\d+)\.\s+(.*)$", s)
        if m:
            flush(); flow.append(Paragraph(inline(m.group(2)), BUL, bulletText=m.group(1) + ".")); i += 1; continue
        m = re.match(r"^[-*]\s+(.*)$", s)
        if m:
            flush(); flow.append(Paragraph(inline(m.group(1)), BUL, bulletText="•")); i += 1; continue
        para.append(s); i += 1
    flush()
    return flow


def footer(canvas, doc):
    canvas.saveState()
    canvas.setFont("Helvetica", 8)
    canvas.setFillColor(colors.HexColor("#555555"))
    canvas.drawString(2 * cm, 1.2 * cm, TITLE)
    canvas.drawRightString(A4[0] - 2 * cm, 1.2 * cm, "Page %d" % doc.page)
    canvas.setStrokeColor(colors.HexColor("#B0B7BF"))
    canvas.line(2 * cm, 1.6 * cm, A4[0] - 2 * cm, 1.6 * cm)
    canvas.restoreState()


def main():
    md = open(SRC, encoding="utf-8").read()
    doc = BaseDocTemplate(OUT, pagesize=A4, leftMargin=2 * cm, rightMargin=2 * cm, topMargin=1.8 * cm,
                          bottomMargin=2.1 * cm, title=TITLE, author="Bhabotos", subject="AWS Module 9")
    frame = Frame(doc.leftMargin, doc.bottomMargin, doc.width, doc.height, id="f")
    doc.addPageTemplates([PageTemplate(id="p", frames=[frame], onPage=footer)])
    doc.build(parse(md))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
