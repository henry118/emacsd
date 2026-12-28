;;; init-git.el --- Git -*- lexical-binding: t; -*-

(use-package magit
  :bind ("C-'" . magit-status))

(use-package diff-hl
  :init
  (global-diff-hl-mode)
  ;; Mark changes while typing, not only after a save.
  (diff-hl-flydiff-mode)
  :hook (magit-post-refresh . diff-hl-magit-post-refresh))

(provide 'init-git)
