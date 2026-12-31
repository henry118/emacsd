;;; init.el --- Henry's Emacs configuration -*- lexical-binding: t; -*-

(when (< emacs-major-version 31)
  (error "This configuration needs Emacs 31 or newer; this is %s" emacs-version))

(add-to-list 'load-path (locate-user-emacs-file "lisp"))

;; Before the packages, or Emacs saves the list of installed packages in this file.  Some of
;; local.el may need the packages, so ignore errors until it loads again below.
(setq custom-file (locate-user-emacs-file "local.el"))
(ignore-errors (load custom-file 'noerror 'nomessage))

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
(require 'init-test)
(require 'init-terminal)
(require 'init-ai)
(require 'init-remote)

;; Again, so machine-local settings win.  If this fails while `custom-file' is nil, Customize
;; does not write to the file; otherwise it would drop the settings that did not load.
(let ((file custom-file))
  (setq custom-file nil)
  (load file 'noerror 'nomessage)
  (setq custom-file file))
