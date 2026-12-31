;;; early-init.el --- Runs before the first frame -*- lexical-binding: t; -*-

;; Collecting garbage took a quarter of the startup time.
(let ((threshold gc-cons-threshold))
  (setq gc-cons-threshold (* 256 1024 1024))
  (add-hook 'emacs-startup-hook (lambda () (setq gc-cons-threshold threshold)) 90))

(setq default-frame-alist '((tool-bar-lines . 0)
                            (vertical-scroll-bars . nil)
                            (ns-transparent-titlebar . t)))
(setq frame-title-format "%b")
