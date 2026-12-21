"""يحمّل docs/parity-checklist.md ويطلّع منه HTML جاهز للطباعة، وبعدين PDF.

    python3 tool/parity_pdf.py

بيكتب /downloads/parity.html، ولو google-chrome موجود بيطلّع
/downloads/parity-review.pdf. الهدف: أي تعديل في الجدول يتطبّع بنفس الشكل
من غير ما حد يكتب HTML بإيده.
"""
import html
import pathlib
import re
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent.parent
MD = ROOT / 'docs' / 'parity-checklist.md'
OUT_HTML = pathlib.Path('/downloads/parity.html')
OUT_PDF = pathlib.Path('/downloads/parity-review.pdf')

CSS = """
@font-face { font-family: 'Tajawal'; src: url('file://%s'); }
@font-face { font-family: 'Tajawal'; font-weight: bold; src: url('file://%s'); }
body { font-family: 'Tajawal', sans-serif; direction: rtl; text-align: right; font-size: 11pt; color:#1f2937; margin: 18px 22px; }
h1 { font-size: 20pt; color:#0f766e; border-bottom: 2px solid #0f766e; padding-bottom:6px; }
h2 { font-size: 14pt; color:#0f766e; margin-top:18px; }
h3 { font-size: 12pt; color:#0f766e; }
table { border-collapse: collapse; width: 100%%; margin: 8px 0 14px; }
th { background:#e6f4f1; border:1px solid #cbd5d1; padding:4px 5px; font-size:9.5pt; }
td { border:1px solid #d7ded9; padding:4px 5px; font-size:9pt; vertical-align: top; }
tr { page-break-inside: avoid; }
code { background:#f3f4f6; padding:0 2px; border-radius:3px; font-size:8.5pt; direction:ltr; unicode-bidi:embed; }
blockquote { background:#fdf6ec; border-right:3px solid #d6a13a; padding:6px 10px; margin:8px 0; }
li { margin: 4px 0; }
.num { margin: 6px 0; }
.ok { color:#0f766e; font-weight:bold; }
.warn { color:#b45309; font-weight:bold; }
.bad { color:#b91c1c; font-weight:bold; }
.new { color:#1d4ed8; font-weight:bold; }
""" % (ROOT / 'assets/fonts/Tajawal-Regular.ttf', ROOT / 'assets/fonts/Tajawal-Bold.ttf')


def inline(text: str) -> str:
    """Bold, code and the four status marks, in that order."""
    text = html.escape(text)
    text = re.sub(r'\*\*(.+?)\*\*', r'<b>\1</b>', text)
    text = re.sub(r'`([^`]+)`', r'<code>\1</code>', text)
    for mark, cls, label in (('✅', 'ok', 'مطابق'), ('⚠️', 'warn', 'مختلف'),
                             ('❌', 'bad', 'ناقص'), ('🆕', 'new', 'جديد')):
        text = text.replace(mark, f'<span class="{cls}">{label}</span>')
    return text


def convert(md: str) -> str:
    out, lines, i = [], md.splitlines(), 0
    while i < len(lines):
        line = lines[i]
        if line.startswith('|'):
            rows = []
            while i < len(lines) and lines[i].startswith('|'):
                rows.append([c.strip() for c in lines[i].strip().strip('|').split('|')])
                i += 1
            body = [r for r in rows if not all(re.fullmatch(r':?-{2,}:?', c) for c in r)]
            out.append('<table>')
            out.append('<tr>' + ''.join(f'<th>{inline(c)}</th>' for c in body[0]) + '</tr>')
            for row in body[1:]:
                out.append('<tr>' + ''.join(f'<td>{inline(c)}</td>' for c in row) + '</tr>')
            out.append('</table>')
            continue
        if line.startswith('# '):
            out.append(f'<h1>{inline(line[2:])}</h1>')
        elif line.startswith('## '):
            out.append(f'<h2>{inline(line[3:])}</h2>')
        elif line.startswith('### '):
            out.append(f'<h3>{inline(line[4:])}</h3>')
        elif re.match(r'^\d+\.\s', line):
            out.append(f'<p class="num">{inline(line)}</p>')
        elif line.startswith('- '):
            out.append(f'<p class="num">• {inline(line[2:])}</p>')
        elif line.strip():
            out.append(f'<p>{inline(line)}</p>')
        i += 1
    return '\n'.join(out)


def main() -> None:
    md = MD.read_text(encoding='utf-8')
    page = ('<!doctype html><html dir="rtl" lang="ar"><head><meta charset="utf-8">'
            f'<style>{CSS}</style></head><body>{convert(md)}</body></html>')
    OUT_HTML.write_text(page, encoding='utf-8')
    print(f'html: {OUT_HTML}')
    subprocess.run([
        'google-chrome', '--headless', '--disable-gpu', '--no-pdf-header-footer',
        f'--print-to-pdf={OUT_PDF}', OUT_HTML.as_uri(),
    ], check=True, capture_output=True)
    print(f'pdf: {OUT_PDF}')


if __name__ == '__main__':
    main()
