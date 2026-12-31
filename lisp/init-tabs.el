;;; init-tabs.el --- A tab for each open file -*- lexical-binding: t; -*-

(defun my/tab-name (buffer &optional _buffers)
  "Return the name of BUFFER with space around it."
  (format " %s " (buffer-name buffer)))

(defun my/tab-repo (buffer)
  "Return the repository of BUFFER, or its host if it is in none."
  (or (buffer-local-value 'my/file-root buffer)
      (buffer-local-value 'my/file-place buffer)
      ""))

;; With one tab for each file of each repository, the tabs would soon not fit.
;; The tabs of repositories ignore closing, or "Close other tabs" would kill the wrong buffers.
(defun my/tabs ()
  "Return the files of the current repository and a tab for each other one."
  (let* ((current (my/tab-repo (window-buffer)))
         (all (tab-line-tabs-fixed-window-buffers))
         (repos (seq-group-by #'my/tab-repo all)))
    (if (length< repos 2)
        (cdar repos)
      (mapcan
       (pcase-lambda (`(,repo . ,files))
         (let* ((place (buffer-local-value 'my/file-place (car files)))
                (name (string-trim-right (or place "") "[/: ]+")))
           (when (string-empty-p name)
             (setq name "other"))
           (if (equal repo current)
               (cons `(tab (name . ,name) (close . ignore)) files)
             `((tab (name . ,(format "%s %d" name (length files)))
                    (close . ignore)
                    ;; The file used last.
                    (buffer . ,(seq-find (lambda (buffer) (memq buffer files))
                                         (buffer-list))))))))
       ;; In the order of their first files, with files outside a repository last.
       (seq-sort-by (pcase-lambda (`(,repo ,file . ,_))
                      (if (equal repo "") most-positive-fixnum (seq-position all file)))
                    #'< repos)))))

;; Without the menu of a file tab, where "Close other tabs" would close the current files.
(defvar-keymap my/tab-repo-map
  "<tab-line> <down-mouse-1>" #'tab-line-select-tab)

;; The theme in init-ui.el sets the colors.
(defface my/tab-repo '((t :inherit tab-line-tab-current)) "Name of the current repository."
  :group 'tab-line)
(defface my/tab-open '((t :inherit tab-line-tab)) "Other files of the current repository."
  :group 'tab-line)
(defface my/tab-closed '((t :inherit tab-line-tab-inactive)) "Another repository."
  :group 'tab-line)

(defun my/tab-face (_tab tabs face _buffer-p selected-p)
  "Return the face of a file in TABS, which is FACE for the current one.
That is also so with one repository.  SELECTED-P is non-nil for the current one."
  (if (and (not selected-p) (consp (car tabs))) 'my/tab-open face))
(with-eval-after-load 'tab-line
  (add-hook 'tab-line-tab-face-functions #'my/tab-face))

;; `my/tab-format' adds the space between the tabs, to color it.
(setq tab-line-separator "")

(defun my/tab-format (tab tabs)
  "Format TAB, one of TABS: a file or a repository."
  (let ((name (string-replace "%" "%%" (or (alist-get 'name (cdr-safe tab)) ""))))
    (cond ((bufferp tab)
           (my/tab-format-file tab tabs))
          ((alist-get 'buffer (cdr tab))
           (concat " " (propertize (format " %s %s "
                                           ;; The triangle of Nerd Fonts.
                                           (if (char-displayable-p ?\xf0da) "\xf0da" "›")
                                           name)
                                   'tab tab 'face 'my/tab-closed
                                   'mouse-face 'tab-line-highlight 'keymap my/tab-repo-map
                                   'help-echo "Click to open this repository")))
          (t
           (concat " " (propertize (format " %s " name) 'tab tab
                                   'face (if (mode-line-window-selected-p)
                                             'my/tab-repo
                                           '(bold my/tab-open))))))))

(defun my/tab-format-file (tab tabs)
  "Format TAB, one of TABS, with a colored edge if it is the current one."
  (let ((current (eq tab (window-buffer)))
        (inactive (if (consp (car tabs)) 'my/tab-open 'tab-line-tab-inactive)))
    (concat (cond ((eq inactive 'my/tab-open) (propertize " " 'face inactive))
                  ((window-system) " ")
                  (t "|"))
            (propertize (if current "▎" " ")
                        'face (cond ((not current) inactive)
                                    ((mode-line-window-selected-p)
                                     '(font-lock-function-name-face tab-line-tab-current))
                                    (t '(shadow tab-line-tab))))
            (tab-line-tab-name-format-default tab tabs))))

(setopt tab-line-tabs-function #'my/tabs
        tab-line-tab-name-function #'my/tab-name
        tab-line-tab-name-format-function #'my/tab-format
        tab-line-tabs-window-buffers-filter-function
        (lambda (buffers) (seq-filter #'buffer-file-name buffers))
        tab-line-close-tab-function 'kill-buffer
        tab-line-new-button-show nil)

;; Emacs moves a tab with the mouse only if it knows the function that lists the tabs.
(defvar tab-line-tabs-function)
(define-advice tab-line-mouse-move-tab (:around (move event) in-groups)
  (let ((tab-line-tabs-function #'tab-line-tabs-fixed-window-buffers))
    (funcall move event)))

;; Not the global mode, which also puts tabs on terminals, Magit and other buffers.
(add-hook 'find-file-hook #'tab-line-mode)
(add-hook 'after-set-visited-file-name-hook #'tab-line-mode)

;; Where there are no tabs, these keys go through all buffers of the window.
(with-eval-after-load 'tab-line
  (keymap-set tab-line-mode-map "C-x <left>" #'tab-line-switch-to-prev-tab)
  (keymap-set tab-line-mode-map "C-x <right>" #'tab-line-switch-to-next-tab))

;; A change of the major mode removes the tabs and the header line.
(dolist (variable '(my/file-path my/file-place my/file-root))
  (put variable 'permanent-local t))
(add-hook 'after-change-major-mode-hook
          (lambda ()
            (when my/file-path
              (tab-line-mode)
              (my/set-file-location))))

(provide 'init-tabs)
