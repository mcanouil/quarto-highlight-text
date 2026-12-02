# Highlight-text Extension For Quarto

`highlight-text` is a Quarto extension that colours text, backgrounds, and borders in a document, for HTML, LaTeX, Typst, Docx, PowerPoint, Reveal.js, and Beamer.

## Installation

```bash
quarto add mcanouil/quarto-highlight-text@3.1.0
```

This will install the extension under the `_extensions` subdirectory.

If you're using version control, you will want to check in this directory.

The extension requires Quarto 1.10.19 or later.

## Turning the extension off

Set `enabled: false` under `extensions.highlight-text` in the front matter of a page.
The filter then leaves that page untouched.

```yaml
extensions:
  highlight-text:
    enabled: false
```

## Documentation

The full documentation lives at <https://m.canouil.dev/quarto-highlight-text/>: every attribute and its aliases, the accepted colour values, brand colours, light and dark themes, per-format support, and the LaTeX line-wrapping notes.

[`example.qmd`](example.qmd) is a short, standalone starting point you can copy, rendered to every supported format and attached to each release.

## Licence

[MIT](https://github.com/mcanouil/quarto-highlight-text?tab=MIT-1-ov-file#readme).
