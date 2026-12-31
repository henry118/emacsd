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

(defun my/markdown-live-preview-quit ()
  "Stop the live preview shown in this buffer."
  (interactive)
  (with-current-buffer markdown-live-preview-source-buffer
    (markdown-live-preview-mode -1)))

(defun my/markdown-live-preview-window (file)
  "Show FILE in EWW, in a window that closes together with the preview."
  (let ((buffer (markdown-live-preview-window-eww file)))
    (with-current-buffer buffer
      (use-local-map (define-keymap :parent eww-mode-map
                       "q" #'my/markdown-live-preview-quit))
      (add-hook 'kill-buffer-hook
                (lambda ()
                  (when-let* ((window (get-buffer-window buffer))
                              ((window-deletable-p window)))
                    (delete-window window)))
                nil 'local))
    buffer))

(defun my/markdown-live-preview-select ()
  "Move to the live preview when it opens."
  (when markdown-live-preview-mode
    (select-window (get-buffer-window markdown-live-preview-buffer))))

(use-package markdown-mode
  :hook (markdown-live-preview-mode . my/markdown-live-preview-select)
  :custom
  (markdown-fontify-code-blocks-natively t)
  (markdown-command '("comrak" "--gfm" "--syntax-highlighting" "none"))
  (markdown-xhtml-header-content my/markdown-page-header)
  (markdown-split-window-direction 'right)
  (markdown-live-preview-window-function #'my/markdown-live-preview-window)
  :config
  (advice-add 'markdown-live-preview-get-filename :override #'my/markdown-live-preview-file)
  ;; A preview is a temporary file in another directory, where relative links find nothing.  An
  ;; exported page must keep them.
  (define-advice markdown-preview (:around (preview &rest args) mark)
    (let ((markdown-live-preview-currently-exporting t))
      (apply preview args)))
  (define-advice markdown-standalone (:filter-return (page) absolute-links)
    (when (and markdown-live-preview-currently-exporting
               (not (file-remote-p default-directory)))
      (let ((dir (url-hexify-string (expand-file-name default-directory)
                                    url-path-allowed-chars)))
        (with-current-buffer page
          (save-excursion
            (goto-char (point-min))
            (while (re-search-forward "\\(?:src\\|href\\)=\"\\([^\"#][^\"]*\\)\"" nil t)
              (let ((link (match-string 1)))
                (unless (string-match-p "\\`\\(?:[[:alpha:]][[:alnum:]+.-]*:\\|//\\)" link)
                  (replace-match (concat "file://" (expand-file-name link dir)) t t nil 1))))))))
    page)
  ;; For a modified buffer, it replaces the whole file with the visible part.
  (define-advice markdown-export (:around (export &rest args) keep-source)
    (let ((modified (buffer-modified-p)))
      (restore-buffer-modified-p nil)
      (unwind-protect
          (save-restriction
            (widen)
            (apply export args))
        (restore-buffer-modified-p modified)))))

(provide 'init-markdown)
