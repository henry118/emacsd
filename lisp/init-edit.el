;;; init-edit.el --- Editing habits and shared keys -*- lexical-binding: t; -*-

(set-language-environment "UTF-8")
(setopt indent-tabs-mode nil
        make-backup-files nil)

(cua-mode)
(global-superword-mode)
(which-key-mode)
(electric-pair-mode)
(save-place-mode)
(winner-mode)

;; Reopen the last session's files in the GUI.  A terminal Emacs is mostly for quick edits.
(when (display-graphic-p)
  (setopt desktop-save t
          desktop-load-locked-desktop 'check-pid
          ;; A second Emacs neither loads nor saves the session.
          desktop-not-loaded-hook '(desktop-save-mode-off))
  (desktop-save-mode))

(defun my/trim-whitespace ()
  "Delete trailing whitespace, except in Markdown, where it is a line break."
  (unless (derived-mode-p 'markdown-mode)
    (delete-trailing-whitespace)))
(add-hook 'before-save-hook #'my/trim-whitespace)

(add-hook 'prog-mode-hook #'hs-minor-mode)
(keymap-set prog-mode-map "C-<tab>" #'hs-toggle-hiding)

;; On macOS these move to the ends of the buffer by default.
(keymap-global-set "<home>" #'move-beginning-of-line)
(keymap-global-set "<end>" #'move-end-of-line)
(keymap-global-set "M-p" #'recompile)
(keymap-global-set "M-P" #'compile)
(keymap-global-set "C-," #'xref-find-references)

(use-package iedit
  :bind ("C-;" . iedit-mode))

(use-package switch-window
  :bind ("C-x o" . switch-window))

(use-package vundo
  :bind ("C-x u" . vundo))

;; Lets terminals such as Ghostty and iTerm send keys like C-, and C-;.
(use-package kkp
  :hook (tty-setup . global-kkp-mode))

(provide 'init-edit)
