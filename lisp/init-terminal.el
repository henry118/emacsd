;;; init-terminal.el --- Terminal at the bottom of the frame -*- lexical-binding: t; -*-

;; Eat loads on first use, after `my/terminal' has bound these.
(defvar eat-buffer-name)
(defvar eat-term-name)

(defun my/terminal ()
  "Show or hide the terminal of the current project.
It runs where the project is: here, in a container or on a remote host."
  (interactive)
  (let* ((project (project-current))
         (default-directory (if project (project-root project) default-directory))
         (name (format "*terminal %s*" (abbreviate-file-name default-directory)))
         (window (if (string-prefix-p "*terminal " (buffer-name))
                     (selected-window)
                   (get-buffer-window name))))
    (if window
        (quit-window nil window)
      (let ((eat-buffer-name name)
            ;; Containers and hosts do not know Eat's own terminal type.
            (eat-term-name "xterm-256color")
            (switch-to-buffer-obey-display-actions t)
            (display-buffer-overriding-action
             '(display-buffer-at-bottom (window-height . 0.3))))
        (eat (when (file-remote-p default-directory)
               (or (executable-find "bash" 'remote) "sh")))))))
(keymap-global-set "C-`" #'my/terminal)

(use-package eat
  :custom
  ;; Quit Emacs without asking about open terminals.
  (eat-query-before-killing-running-terminal nil)
  :hook (eat-mode . (lambda () (display-line-numbers-mode -1)))
  :bind (:map eat-semi-char-mode-map
              ("C-`" . my/terminal)))

(provide 'init-terminal)
