# Parent site integration

Opportunity Equity Engine supports two publishing modes:

- **Standalone GitHub Pages:** Jekyll builds the normal site with this repository's own navigation, theme controls, and footer. The root `index*.md`, `_layouts/`, `_includes/`, and `assets/` remain the source of that experience.
- **Parent site:** the parent repository runs `scripts/Build-IntegratedContent.ps1`. It creates body-only HTML pages plus scoped CSS, JavaScript, and document images under `_integration/`. The parent supplies the shared site header, footer, theme control, and page shell.

## Build locally

Install Pandoc and PowerShell 7, then run:

```powershell
pwsh -NoProfile -File scripts/Build-IntegratedContent.ps1 -OutputDirectory _integration
```

The generated folder is a deployment artifact. Do not commit it. The parent build validates that each HTML page has one `data-integrated-content` root and `data-page-title`, contains no standalone page wrapper or child header/footer, and uses only supported static file types.

Markdown pages are exported to matching `.html` paths, and document assets retain their `docs/` paths so relative links and images continue to work. The integration build keeps the child page structure inside the content fragment: the home hero and localized library cards, and the document reader with its table of contents and library navigation. It omits the child site navigation, footer, and theme toggle so the parent shell remains the only site chrome. The stylesheet is scoped to the integrated content root; its palette follows the parent site's light and dark theme.

## Add a new parent integration

Add this repository to the parent's `integrated-sites.json` with a unique URL slug, GitHub repository, `refByEnvironment` branches, and a source directory under `integrated-content/`. The parent build then fetches the selected child branch, runs the build script above, and wraps the generated pages in the shared parent shell. Keep standalone GitHub Pages configured to build from `main` so this integration does not remove the repository's own site chrome.
