;;; init-env.el --- Environment from the login shell -*- lexical-binding: t; -*-

;; Emacs started from the Dock or as a daemon does not inherit the shell's PATH.
(use-package exec-path-from-shell
  :if (or (daemonp) (display-graphic-p))
  :config
  (exec-path-from-shell-initialize))

(provide 'init-env)
