;;; init-search.el --- Minibuffer search and completion -*- lexical-binding: t; -*-

(savehist-mode)
;; Keep remote files without a check, which would load TRAMP at each start.
(setopt recentf-keep '("\\`/[^/]*:" recentf-keep-default-predicate))
(define-advice recentf-cleanup (:around (cleanup) without-tramp)
  (let ((file-name-handler-alist nil))
    (funcall cleanup)))
(recentf-mode)

(use-package vertico
  :custom (vertico-count 20)
  :init (vertico-mode)
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)
              ("<next>" . vertico-scroll-up)
              ("<prior>" . vertico-scroll-down)))

(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :init (marginalia-mode))

(defun my/search-project ()
  "Search the project with ripgrep, or with grep where ripgrep is missing."
  (interactive)
  (call-interactively (if (executable-find "rg" 'remote) #'consult-ripgrep #'consult-grep)))
(keymap-global-set "M-s r" #'my/search-project)

(use-package consult
  :custom
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
  :bind (("C-x b" . consult-buffer)
         ("M-y" . consult-yank-pop)
         ("M-m" . consult-imenu)
         ("M-s l" . consult-line)))

(use-package embark
  :bind (:map minibuffer-local-map
              ("C-c C-e" . embark-export)))

(use-package embark-consult :defer t)

(use-package corfu
  :custom
  (corfu-auto t)
  (tab-always-indent 'complete)
  ;; The default needs a dictionary file, which many machines lack.
  (text-mode-ispell-word-completion nil)
  :init (global-corfu-mode)
  :bind ("M-/" . completion-at-point))

(provide 'init-search)
