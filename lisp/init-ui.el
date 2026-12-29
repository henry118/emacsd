;;; init-ui.el --- Theme and display -*- lexical-binding: t; -*-

(defun my/dark-p ()
  "Return non-nil if the desktop or terminal background is dark."
  (if (eq (framep (selected-frame)) 'ns)
      (equal (process-lines-ignore-status
              "defaults" "read" "-g" "AppleInterfaceStyle")
             '("Dark"))
    (eq (terminal-parameter nil 'background-mode) 'dark)))

(defun my/sync-theme ()
  "Load the Modus theme that matches the system."
  (let ((theme (if (my/dark-p) 'modus-vivendi 'modus-operandi)))
    (unless (custom-theme-enabled-p theme)
      (mapc #'disable-theme custom-enabled-themes)
      (load-theme theme 'no-confirm))))

;; Ghostty and others support these, but Emacs only detects them in xterm itself.
(setopt xterm-extra-capabilities '(reportBackground setSelection))

(my/sync-theme)
(add-hook 'tty-setup-hook #'my/sync-theme)
;; This Emacs build has no event for a macOS appearance change, so check on focus.
(when (eq system-type 'darwin)
  (add-function :after after-focus-change-function
                (lambda ()
                  (when (and (display-graphic-p) (frame-focus-state))
                    (my/sync-theme)))))

;; The same font, size and line height as in my Ghostty configuration.
(when (and (display-graphic-p)
           (find-font (font-spec :family "DroidSansM Nerd Font Mono")))
  (set-face-attribute 'default nil :family "DroidSansM Nerd Font Mono" :height 140)
  (setq-default line-spacing 0.1))

(xterm-mouse-mode)

(setopt display-time-day-and-date t)
(display-time-mode)
(global-display-line-numbers-mode)
(which-function-mode)

(provide 'init-ui)
