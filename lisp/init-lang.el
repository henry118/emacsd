;;; init-lang.el --- Settings shared by all languages -*- lexical-binding: t; -*-

(setopt treesit-auto-install-grammar 'always
        treesit-enabled-modes '(bash-ts-mode
                                dockerfile-ts-mode
                                go-mod-ts-mode
                                go-ts-mode
                                go-work-ts-mode
                                json-ts-mode
                                python-ts-mode
                                rust-ts-mode
                                tsx-ts-mode
                                typescript-ts-mode
                                yaml-ts-mode))

(use-package eglot
  :ensure nil
  :custom
  (eglot-autoshutdown t)
  ;; Tell the server to stop working on a request after C-g.
  (eglot-advertise-cancellation t)
  :hook (python-base-mode . eglot-ensure)
  :bind (:map eglot-mode-map
              ("C-." . eglot-find-implementation)
              ("C-c r" . eglot-rename)
              ("C-c a" . eglot-code-actions))
  :config
  ;; Python servers also watch the libraries, which the limit below does not count.
  (setq eglot-max-file-watches 1000)
  (setq-default eglot-workspace-configuration
                '(:basedpyright (:analysis (:typeCheckingMode "standard")))))

;; List symbols from the syntax tree; the server's list omits functions with local variables.
(add-hook 'python-base-mode-hook (lambda () (setq-local eglot-stay-out-of '(imenu))))

;; Eglot watches each directory of a project.  With thousands of them, Emacs freezes and runs
;; out of file descriptors.  Without watches, the server misses changes made outside Emacs.
;; For a file without a project, even the list of files is slow: it has the whole directory tree.
(with-eval-after-load 'eglot
  (cl-defmethod eglot-register-capability :around
    (server (_method (eql workspace/didChangeWatchedFiles)) _id &rest _)
    (let ((project (eglot--project server)))
      (if (or (eq (car-safe project) 'transient)
              (length> (delete-dups (mapcar #'file-name-directory (project-files project))) 500))
          (message "Run M-x eglot-reconnect after changing files of this project outside Emacs")
        (cl-call-next-method)))))

(defun my/eglot-loading-p (server)
  "Return non-nil while SERVER is gopls and loads the project.
This takes a minute for a large one, and gopls answers nothing meanwhile."
  (seq-some (pcase-lambda (`(,_ ,_ ,title ,_ ,percentage))
              (and (equal title "Setting up workspace")
                   (not (eql percentage 100))))
            (hash-table-values (eglot--progress-reporters server))))

(defun my/eglot-request (request server method &rest args)
  "Call REQUEST, but do not let a slow answer to METHOD block Emacs."
  (when (and (memq method '( :textDocument/codeAction :textDocument/declaration
                             :textDocument/definition :textDocument/implementation
                             :textDocument/prepareRename :textDocument/references
                             :textDocument/rename :textDocument/typeDefinition
                             :workspace/symbol))
             (my/eglot-loading-p server))
    (user-error "The language server is still loading this project; try again in a moment"))
  (let ((result (with-delayed-message (1 "Waiting for the language server; C-g stops it")
                  (apply request server method args))))
    ;; Eglot needs about two milliseconds for each reference.
    (if (and (eq method :textDocument/references)
             (length> result 1000)
             (y-or-n-p (format "%d references.  Show only the first 1000? " (length result))))
        (seq-take result 1000)
      result)))
(advice-add 'eglot--request :around #'my/eglot-request)

;; For each symbol, hint or problem, Eglot counts the lines from the top of the file.  That took
;; half a minute in very large files.  Count from the last position instead.
(defvar-local my/eglot-last-line nil "State of the text, number and start of the last line.")
(define-advice eglot--lsp-position-to-point (:override (position &optional marker) fast)
  "Return the point, or a MARKER, of the LSP POSITION."
  (save-excursion
    (without-restriction
      (pcase-let* ((line (max 0 (plist-get position :line)))
                   (tick (buffer-chars-modified-tick))
                   (`(,_ ,from ,start) (if (eql tick (car my/eglot-last-line))
                                           my/eglot-last-line
                                         (list tick 0 (point-min)))))
        (goto-char start)
        (forward-line (- line from))
        ;; After the last line, the number of this line is not known.
        (unless (eobp)
          (setq my/eglot-last-line (list tick line (point)))
          (funcall eglot-move-to-linepos-function
                   ;; Some servers send -1.
                   (if (wholenump (plist-get position :character))
                       (plist-get position :character)
                     0)))
        (if marker (point-marker) (point))))))

;; When the server is too busy to answer, Eglot signals an error and the file stays open.
(define-advice eglot--request (:around (request server method &rest args) shutdown)
  (if (eq method :shutdown)
      (ignore-errors (apply request server method args))
    (apply request server method args)))

(use-package flymake
  :ensure nil
  :bind (:map flymake-mode-map
              ("C-c e" . consult-flymake)))

;; With the fix for CVE-2026-96442 (in Emacs 31.2 and in some builds of 31.1), Flymake skips all
;; checks that are not marked as safe.  These run no code from the file or its project.
(dolist (check '(eglot-flymake-backend sh-shellcheck-flymake yaml-ts-mode-flymake))
  (function-put check 'flymake-always-safe t))

;; Show documentation in a floating window in the corner, not in the echo area.
(defun my/hint-position (width height)
  "Put a hint of WIDTH and HEIGHT in the corner, below the tabs and header."
  (cons (car (eldoc-box--default-upper-corner-position-function width height))
        (+ (window-tab-line-height) (window-header-line-height) (if (display-graphic-p) 8 1))))

(use-package eldoc-box
  :config
  (setq eldoc-box-position-function #'my/hint-position)
  :hook (eglot-managed-mode . eldoc-box-hover-mode))

(defun my/format-on-save (&optional fix)
  "Format this buffer with its language server before each save.
Call the function FIX before that.  A slow server must not stop the save."
  (add-hook 'before-save-hook
            (lambda ()
              (when (eglot-managed-p)
                (if (my/eglot-loading-p (eglot-current-server))
                    (message "Not formatted: the language server is still loading")
                  (with-timeout (3 (message "Not formatted: the language server is busy"))
                    (condition-case err
                        (progn
                          (when fix (funcall fix))
                          (eglot-format-buffer))
                      ;; C-g stops only the formatting, not the save.
                      ((error quit) (message "Not formatted: %S" err)))))))
            nil 'local))

(defun my/lint-shell ()
  "Check shell scripts with shellcheck, if it is installed."
  (when (executable-find "shellcheck")
    (flymake-mode)))
(add-hook 'sh-base-mode-hook #'my/lint-shell)

(defun my/lint-yaml ()
  "Check YAML with yamllint, if it is installed.
Use relaxed rules unless the project has its own."
  (when (executable-find "yamllint")
    (unless (locate-dominating-file
             default-directory
             (lambda (dir) (file-expand-wildcards (expand-file-name ".yamllint*" dir))))
      (setq-local yaml-ts-mode-yamllint-options
                  '("-d" "{extends: relaxed, rules: {line-length: disable}}")))
    (flymake-mode)))
(add-hook 'yaml-ts-mode-hook #'my/lint-yaml)

(use-package mermaid-mode :defer t)
(use-package protobuf-mode :defer t)

(provide 'init-lang)
