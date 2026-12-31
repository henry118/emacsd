;;; init-test.el --- Run the test at point -*- lexical-binding: t; -*-

(defun my/pytest-at-point ()
  "Run the Python test at point with pytest, from the root of the project."
  (let* ((names (save-excursion
                  ;; The syntax tree has no function at the start of an indented line.
                  (back-to-indentation)
                  (split-string (or (add-log-current-defun) "") "\\." t)))
         ;; Without the functions inside the test.
         (inner (seq-drop-while (lambda (name) (not (string-prefix-p "test" name))) names))
         (test (butlast names (1- (length inner))))
         (project (project-current))
         (default-directory (if project (project-root project) default-directory)))
    (unless (and inner buffer-file-name)
      (user-error "No test function found"))
    (compile (format "%s -m pytest %s"
                     (if (file-executable-p ".venv/bin/python") ".venv/bin/python" "python3")
                     (shell-quote-argument
                      (string-join (cons (file-relative-name buffer-file-name) test) "::"))))))

;; Without this, `let' below would not reach `compile' before compile.el has loaded.
(defvar compilation-directory)

(defun my/test-at-point ()
  "Run the Go or Python test at point, or the selected Go tests."
  (interactive)
  ;; `compile' sets the first two, which M-p uses to repeat the last build.
  (let ((compile-command nil)
        (compilation-directory nil)
        (compilation-buffer-name-function (lambda (_mode) "*test*")))
    (cond ((derived-mode-p 'go-ts-mode) (go-ts-mode-test-function-at-point))
          ((derived-mode-p 'python-base-mode) (my/pytest-at-point))
          (t (user-error "Only for Go and Python files")))))

(defun my/test-again ()
  "Run the last test again."
  (interactive)
  (with-current-buffer (or (get-buffer "*test*") (user-error "No test has run yet"))
    (recompile)))

(add-to-list 'display-buffer-alist
             '("\\`\\*test\\*\\'" (display-buffer-reuse-window display-buffer-at-bottom)
               (window-height . 0.3)))

(keymap-global-set "C-c t" #'my/test-at-point)
(keymap-global-set "C-c T" #'my/test-again)

(provide 'init-test)
