;;; init-tabs.el --- A tab for each open file -*- lexical-binding: t; -*-

(defun my/tab-name (buffer &optional _buffers)
  "Return the name of BUFFER with space around it."
  (format " %s " (buffer-name buffer)))

(defun my/tab-format (tab tabs)
  "Format TAB, one of TABS, with a colored edge if it is the current one."
  (let ((current (eq tab (window-buffer))))
    (concat (propertize (if current "▎" " ")
                        'face (cond ((not current) 'tab-line-tab-inactive)
                                    ((mode-line-window-selected-p)
                                     '(font-lock-function-name-face tab-line-tab-current))
                                    (t '(shadow tab-line-tab))))
            (tab-line-tab-name-format-default tab tabs))))

(setopt tab-line-tab-name-function #'my/tab-name
        tab-line-tab-name-format-function #'my/tab-format
        tab-line-tabs-window-buffers-filter-function
        (lambda (buffers) (seq-filter #'buffer-file-name buffers))
        tab-line-close-tab-function 'kill-buffer
        tab-line-new-button-show nil)

;; Not the global mode, which also puts tabs on terminals, Magit and other buffers.
(add-hook 'find-file-hook #'tab-line-mode)
(add-hook 'after-set-visited-file-name-hook #'tab-line-mode)

;; Where there are no tabs, these keys go through all buffers of the window.
(with-eval-after-load 'tab-line
  (keymap-set tab-line-mode-map "C-x <left>" #'tab-line-switch-to-prev-tab)
  (keymap-set tab-line-mode-map "C-x <right>" #'tab-line-switch-to-next-tab))

;; A change of the major mode removes the tabs and the header line.
(put 'my/file-path 'permanent-local t)
(add-hook 'after-change-major-mode-hook
          (lambda ()
            (when my/file-path
              (tab-line-mode)
              (my/set-file-location))))

(provide 'init-tabs)
