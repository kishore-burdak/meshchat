import markdown2
from weasyprint import HTML, CSS
import re

# Read the markdown file
with open('paper/meshchat_research_paper.md', 'r') as f:
    text = f.read()

# Convert Markdown to HTML with Table of Contents (toc) and math (if any)
html_content = markdown2.markdown(
    text, 
    extras=["tables", "fenced-code-blocks", "metadata", "header-ids", "toc"]
)

# Extract metadata (title, author, abstract, etc.)
metadata = html_content.metadata

title = metadata.get('title', 'Research Paper')
author = metadata.get('author', 'Author')
date = metadata.get('date', 'Date')
abstract = metadata.get('abstract', '')
toc_html = html_content.toc_html if hasattr(html_content, 'toc_html') else ''

# Create an HTML wrapper with advanced CSS for a professional two-column academic look
html_string = f"""
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>{title}</title>
    <style>
        @page {{
            size: A4;
            margin: 2cm;
            @bottom-center {{
                content: counter(page);
                font-family: "Times New Roman", Times, serif;
                font-size: 10pt;
            }}
        }}
        body {{
            font-family: "Times New Roman", Times, serif;
            font-size: 10pt;
            line-height: 1.4;
            color: #000;
            word-wrap: break-word;
            overflow-wrap: break-word;
            hyphens: auto;
        }}
        .header-container {{
            text-align: center;
            margin-bottom: 2em;
            column-span: all;
        }}
        h1.title {{
            font-family: Arial, Helvetica, sans-serif;
            font-size: 22pt;
            margin-bottom: 0.2em;
            font-weight: bold;
        }}
        .author {{
            font-size: 14pt;
            margin-bottom: 0.2em;
            font-style: italic;
        }}
        .date {{
            font-size: 12pt;
            margin-bottom: 1.5em;
        }}
        .abstract-container {{
            margin: 0 auto 2em auto;
            width: 85%;
            font-style: italic;
            font-size: 10pt;
            text-align: justify;
            border-top: 1px solid #000;
            border-bottom: 1px solid #000;
            padding: 1em 0;
            column-span: all;
        }}
        .abstract-container strong {{
            font-style: normal;
            font-family: Arial, Helvetica, sans-serif;
        }}
        .toc-container {{
            margin-bottom: 2em;
            background-color: #f9f9f9;
            padding: 1em;
            border: 1px solid #ddd;
            column-span: all;
            font-family: Arial, Helvetica, sans-serif;
        }}
        .toc-container h2 {{
            margin-top: 0;
            font-size: 14pt;
            text-align: center;
            border-bottom: 1px solid #ccc;
            padding-bottom: 0.5em;
        }}
        .toc-container ul {{
            list-style-type: none;
            padding-left: 1.5em;
        }}
        .toc-container li {{
            margin-bottom: 0.3em;
        }}
        .toc-container a {{
            text-decoration: none;
            color: #0056b3;
        }}
        .content-container {{
            column-count: 2;
            column-gap: 0.8cm;
            text-align: justify;
        }}
        h2, h3, h4 {{
            font-family: Arial, Helvetica, sans-serif;
            margin-top: 1.5em;
            margin-bottom: 0.5em;
            break-after: avoid;
        }}
        h2 {{ 
            font-size: 12pt; 
            text-transform: uppercase;
            border-bottom: 1px solid #eaeaea;
            padding-bottom: 2px;
        }}
        h3 {{ font-size: 11pt; font-style: italic; }}
        p {{
            margin-top: 0;
            margin-bottom: 1em;
            text-indent: 1em;
        }}
        p:first-of-type {{
            text-indent: 0;
        }}
        hr {{
            border: 0;
            border-top: 1px solid #ccc;
            margin: 2em 0;
            column-span: all;
        }}
        ol, ul {{
            margin-top: 0;
            margin-bottom: 1em;
            padding-left: 2em;
        }}
        table {{
            width: 100%;
            border-collapse: collapse;
            margin-bottom: 1em;
            table-layout: fixed;
            break-inside: avoid;
        }}
        th, td {{
            border: 1px solid #ccc;
            padding: 5px;
            font-size: 9pt;
            word-wrap: break-word;
            overflow-wrap: break-word;
        }}
        th {{ background-color: #f0f0f0; }}
        pre {{
            background-color: #f8f8f8;
            padding: 8px;
            font-size: 8.5pt;
            white-space: pre-wrap;
            word-wrap: break-word;
            overflow-wrap: break-word;
            break-inside: avoid;
            font-family: monospace;
            border: 1px solid #e0e0e0;
        }}
        code {{
            word-break: break-all;
            background-color: #f8f8f8;
            padding: 2px 4px;
            font-size: 9pt;
        }}
    </style>
</head>
<body>
    <div class="header-container">
        <h1 class="title">{title}</h1>
        <div class="author">{author}</div>
        <div class="date">{date}</div>
    </div>
"""

if abstract:
    html_string += f"""
    <div class="abstract-container">
        <strong>Abstract</strong> &mdash; {abstract}
    </div>
    """

if toc_html:
    html_string += f"""
    <div class="toc-container">
        <h2>Table of Contents</h2>
        {toc_html}
    </div>
    """

html_string += f"""
    <div class="content-container">
        {html_content}
    </div>
</body>
</html>
"""

# Generate PDF using WeasyPrint
HTML(string=html_string).write_pdf('paper/meshchat_research_paper.pdf')

print("PDF generated successfully: paper/meshchat_research_paper.pdf")
