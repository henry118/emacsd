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

(provide 'init-tabs)
