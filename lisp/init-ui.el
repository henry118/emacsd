;;; init-ui.el --- Theme and display -*- lexical-binding: t; -*-

(defun my/dark-p ()
  "Return non-nil if the desktop or terminal background is dark."
  (if (eq (framep (selected-frame)) 'ns)
      ;; The current directory may no longer exist.
      (let ((default-directory "/"))
        (equal (process-lines-ignore-status
                "defaults" "read" "-g" "AppleInterfaceStyle")
               '("Dark")))
    (eq (terminal-parameter nil 'background-mode) 'dark)))

(defun my/sync-theme ()
  "Load the Catppuccin flavor that matches the system."
  (let ((flavor (if (my/dark-p) 'mocha 'latte)))
    (unless (and (custom-theme-enabled-p 'catppuccin)
                 (eq catppuccin-flavor flavor))
      (setq catppuccin-flavor flavor)
      ;; On macOS, the title bar follows this.
      (modify-all-frames-parameters `((ns-appearance . ,(if (eq flavor 'mocha) 'dark 'light))))
      (load-theme 'catppuccin 'no-confirm)
      ;; The theme's own colors make the selected line and the current tab hard to see.
      ;; The boxes around the header line and the mode line are gaps next to the text.
      (custom-theme-set-faces
       'catppuccin
       `(header-line ((t ( :background ,(catppuccin-color 'mantle)
                           :box (:line-width (1 . 6) :color ,(catppuccin-color 'base))))))
       `(mode-line ((t ( :background ,(catppuccin-color 'mantle)
                         :foreground ,(catppuccin-color 'text)
                         :box (:line-width (1 . 4) :color ,(catppuccin-color 'base))))))
       `(mode-line-inactive ((t ( :inherit mode-line
                                  :background ,(catppuccin-color 'crust)
                                  :foreground ,(catppuccin-color 'overlay0)))))
       `(header-line-inactive ((t ( :inherit header-line
                                    :foreground ,(catppuccin-color 'overlay0)))))
       `(vertical-border ((t (:foreground ,(catppuccin-color 'surface1)))))
       ;; A box in the color of the tab makes it taller.
       `(tab-line ((t (:background ,(catppuccin-color 'mantle)))))
       `(tab-line-tab-current ((t ( :background ,(catppuccin-color 'surface1)
                                    :foreground ,(catppuccin-color 'text) :weight bold
                                    :box (:line-width (1 . 6)
                                          :color ,(catppuccin-color 'surface1))))))
       `(tab-line-tab ((t (:inherit tab-line-tab-current :weight normal))))
       `(tab-line-tab-inactive ((t ( :background ,(catppuccin-color 'mantle)
                                     :foreground ,(catppuccin-color 'subtext0)
                                     :box (:line-width (1 . 6)
                                           :color ,(catppuccin-color 'mantle))))))
       `(tab-line-highlight ((t ( :background ,(catppuccin-color 'surface1)
                                  :box (:line-width (1 . 6)
                                        :color ,(catppuccin-color 'surface1))))))
       `(my/tab-repo ((t ( :background ,(catppuccin-color 'blue)
                           :foreground ,(catppuccin-color 'base) :weight bold
                           :box (:line-width (1 . 6) :color ,(catppuccin-color 'blue))))))
       `(my/tab-open ((t ( :background ,(catppuccin-color 'surface0)
                           :foreground ,(catppuccin-color 'subtext1)
                           :box (:line-width (1 . 6) :color ,(catppuccin-color 'surface0))))))
       `(my/tab-closed ((t ( :inherit tab-line-tab-inactive
                             ;; The dimmer color is hard to read in the light theme.
                             :foreground ,(catppuccin-color
                                           (if (eq flavor 'mocha) 'overlay1 'subtext0))))))
       `(vertico-current ((t (:background ,(catppuccin-color 'surface1) :extend t))))
       `(marginalia-documentation ((t (:foreground ,(catppuccin-color 'subtext0)))))))))

;; Ghostty and others support these, but Emacs only detects them in xterm itself.
(setopt xterm-extra-capabilities '(reportBackground setSelection))

(use-package catppuccin-theme
  :defer t
  :init
  (my/sync-theme)
  (add-hook 'tty-setup-hook #'my/sync-theme)
  ;; This Emacs build has no event for a macOS appearance change, so check on focus.
  (when (eq system-type 'darwin)
    (add-function :after after-focus-change-function
                  (lambda ()
                    (when (and (display-graphic-p) (frame-focus-state))
                      (my/sync-theme))))))

;; The same font, size and line height as in my Ghostty configuration.
(when (and (display-graphic-p)
           (find-font (font-spec :family "DroidSansM Nerd Font Mono")))
  (set-face-attribute 'default nil :family "DroidSansM Nerd Font Mono" :height 140)
  (setq-default line-spacing 0.1))

(xterm-mouse-mode)

(setopt display-time-format "%a %d %b  %H:%M"
        display-time-default-load-average nil)
(display-time-mode)

(defun my/buffer-state ()
  "Return a sign for unsaved changes, a read-only buffer and DOS line ends."
  (concat (cond (buffer-read-only (propertize " read-only" 'face 'shadow))
                ((and buffer-file-name (buffer-modified-p)) (propertize " ●" 'face 'error))
                (t "  "))
          (when (eql (coding-system-eol-type buffer-file-coding-system) 1)
            (propertize " CRLF" 'face 'warning))))

(defun my/git-branch ()
  "Return the Git branch with an icon, in a color for the state of this file."
  (if (string-match "\\` Git\\([-:@!?]\\)" vc-mode)
      (let ((unchanged (equal (match-string 1 vc-mode) "-"))
            (branch (string-replace "%" "%%" (substring vc-mode (match-end 0)))))
        (concat " " (propertize (concat (when (char-displayable-p ?\xe0a0) "\xe0a0 ")
                                        branch
                                        (unless unchanged " ●"))
                                'face (if unchanged 'success 'warning))))
    vc-mode))

;; Show the time on the right of the mode line instead of among the other information.
(setq global-mode-string (delq 'display-time-string global-mode-string))
(setq-default mode-line-format
              (append (mapcar (lambda (part)
                                (pcase part
                                  ;; The space around a name that may be missing.
                                  ("   " '(mode-line-position "   "))
                                  ('(vc-mode vc-mode) '(vc-mode (:eval (my/git-branch))))
                                  ('mode-line-modified '(:eval (my/buffer-state)))
                                  ((or 'mode-line-mule-info 'mode-line-client
                                       'mode-line-remote 'mode-line-end-spaces)
                                   "")
                                  (_ part)))
                              (default-value 'mode-line-format))
                      '(mode-line-format-right-align display-time-string " ")))
;; Of the minor modes, show only Flymake, which counts the problems.
(setopt mode-line-collapse-minor-modes '(not flymake-mode)
        mode-line-collapse-minor-modes-to ""
        mode-line-modes-delimiters nil
        flymake-suppress-zero-counters t
        flymake-mode-line-format '(" " flymake-mode-line-exception flymake-mode-line-counters)
        flymake-mode-line-counter-format '("" flymake-mode-line-error-counter
                                           flymake-mode-line-warning-counter
                                           flymake-mode-line-note-counter))

;; The header line already shows the project.
(setopt eglot-mode-line-format
        '(eglot-mode-line-menu eglot-mode-line-error eglot-mode-line-progress))

(global-display-line-numbers-mode)
(dolist (hook '(prog-mode-hook text-mode-hook conf-mode-hook))
  (add-hook hook #'hl-line-mode))
(defvar-local my/file-place nil "Container or host of this file, and its project.")
(defvar-local my/file-path nil "Path of this file in its project.")
(defvar-local my/file-root nil "Directory of this file's project.")

;; Do this once for each file.  The header line is redrawn often, and a container is slow.
(defun my/set-file-location ()
  "Set the place and the path that the header line shows."
  (when buffer-file-name
    (let* ((project (project-current))
           (root (when project (project-root project)))
           (host (file-remote-p default-directory 'host)))
      (setq my/file-root root
            my/file-place (concat (when host (concat host ": "))
                                  ;; The repository icon of Nerd Fonts.
                                  (when (and root (char-displayable-p ?\xf401))
                                    (propertize "\xf401 " 'face 'font-lock-function-name-face))
                                  (when root
                                    (propertize (file-name-nondirectory (directory-file-name root))
                                                'face 'bold))
                                  (when root "/"))
            my/file-path (if root
                             (file-relative-name buffer-file-name root)
                           (abbreviate-file-name (file-local-name buffer-file-name)))))
    ;; Buffers without a file keep the name and the position in the mode line.
    (setq-local header-line-format '(:eval (my/header-line))
                mode-line-frame-identification nil
                mode-line-buffer-identification nil
                mode-line-position nil)))
(add-hook 'find-file-hook #'my/set-file-location)
(add-hook 'after-set-visited-file-name-hook #'my/set-file-location)

;; The table has the function for each window, but the window may show another file now.
(add-hook 'window-buffer-change-functions
          (lambda (frame)
            (dolist (window (window-list frame 'no-minibuffer))
              (unless (eq (window-old-buffer window) (window-buffer window))
                (remhash window which-func-table)))))

(defun my/header-line ()
  "Return the place, path and function, and the position on the right.
Cut a long path on the left."
  (let* ((name (gethash (selected-window) which-func-table))
         (function (when name (concat " › " (propertize name 'face 'which-func))))
         (position (format-mode-line "%p  L%l "))
         (room (max 12 (- (window-width) (length my/file-place) (length function)
                          (length position) 3)))
         (path (or my/file-path (buffer-name))))
    (when (length> path room)
      (setq path (concat "…" (substring path (- 1 room)))))
    (string-replace "%" "%%"
                    (concat " " my/file-place path function
                            (propertize " " 'display
                                        `(space :align-to (- right ,(length position))))
                            position))))

;; The header line shows the function, so the mode line need not.
;; Without the second option, opening a file waits for the language server.
(setopt which-func-format nil
        which-func-non-auto-modes '(prog-mode text-mode conf-mode))
(which-function-mode)

(provide 'init-ui)
