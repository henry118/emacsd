;;; init-search.el --- Minibuffer search and completion -*- lexical-binding: t; -*-

(savehist-mode)
(recentf-mode)

(use-package vertico
  :init (vertico-mode)
  :bind (:map vertico-map
              ("RET" . vertico-directory-enter)
              ("DEL" . vertico-directory-delete-char)))

(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :init (marginalia-mode))

(use-package consult
  :custom
  (xref-show-xrefs-function #'consult-xref)
  (xref-show-definitions-function #'consult-xref)
  :bind (("C-x b" . consult-buffer)
         ("M-y" . consult-yank-pop)
         ("M-m" . consult-imenu)
         ("M-s l" . consult-line)
         ("M-s r" . consult-ripgrep)))

(use-package embark
  :bind (:map minibuffer-local-map
              ("C-c C-e" . embark-export)))

(use-package embark-consult)

(use-package corfu
  :custom
  (corfu-auto t)
  (tab-always-indent 'complete)
  ;; The default needs a dictionary file, which many machines lack.
  (text-mode-ispell-word-completion nil)
  :init (global-corfu-mode)
  :bind ("M-/" . completion-at-point))

(provide 'init-search)
