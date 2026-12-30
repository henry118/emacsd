;;; init-markdown.el --- Markdown editing and preview -*- lexical-binding: t; -*-

(defconst my/markdown-page-header "
<style>
  :root { color-scheme: light dark; }
  body { max-width: 50em; margin: 2em auto; padding: 0 1em; line-height: 1.5;
         font-family: system-ui, sans-serif; }
  pre { background: #8882; padding: 1em; overflow: auto; }
  table { border-collapse: collapse; }
  th, td { border: 1px solid #8888; padding: .3em .8em; }
  img { max-width: 100%; }
</style>
<script>
  addEventListener('DOMContentLoaded', () => {
    if (!document.querySelector('pre[lang=mermaid]')) return;
    const script = document.createElement('script');
    script.src = 'https://cdn.jsdelivr.net/npm/mermaid@13.0.0/dist/mermaid.min.js';
    script.integrity =
      'sha384-TxQHtmX41zT7+Usuq2Lc2q3Scx8O5jnvSSzQp9Gc4i6ikEsihcZ8gi3eLehP3b5F';
    script.crossOrigin = 'anonymous';
    script.onload = () => {
      const dark = matchMedia('(prefers-color-scheme: dark)').matches;
      mermaid.initialize({ startOnLoad: false, theme: dark ? 'dark' : 'default' });
      mermaid.run({ querySelector: 'pre[lang=mermaid] code' });
    };
    document.head.append(script);
  });
</script>
"
  "Style for the browser preview, and the Mermaid script for pages with diagrams.")

(defun my/markdown-live-preview-file ()
  "Return a temporary file for the live preview of this buffer.
For README.md, the default would overwrite and later delete README.html."
  (expand-file-name (concat (md5 (or buffer-file-name (buffer-name))) ".html")
                    temporary-file-directory))

(use-package markdown-mode
  :custom
  (markdown-fontify-code-blocks-natively t)
  (markdown-command '("comrak" "--gfm" "--syntax-highlighting" "none"))
  (markdown-xhtml-header-content my/markdown-page-header)
  (markdown-split-window-direction 'right)
  :config
  (advice-add 'markdown-live-preview-get-filename :override #'my/markdown-live-preview-file))

(provide 'init-markdown)
