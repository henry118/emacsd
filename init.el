;;; init.el --- Henry's Emacs configuration -*- lexical-binding: t; -*-

(when (< emacs-major-version 31)
  (error "This configuration needs Emacs 31 or newer; this is %s" emacs-version))

(add-to-list 'load-path (locate-user-emacs-file "lisp"))

(require 'init-packages)
(require 'init-env)
(require 'init-ui)
(require 'init-tabs)
(require 'init-edit)
(require 'init-search)
(require 'init-git)
(require 'init-lang)
(require 'init-markdown)
(require 'init-c)
(require 'init-go)
(require 'init-rust)
(require 'init-terminal)
(require 'init-ai)
(require 'init-remote)

;; Last, so machine-local settings win.  Customize also saves here.
(setq custom-file (locate-user-emacs-file "local.el"))
(load custom-file 'noerror 'nomessage)
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(package-vc-selected-packages
   '((claude-code-ide :url
                      "https://github.com/manzaltu/claude-code-ide.el"))))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )
