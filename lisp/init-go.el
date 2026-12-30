;;; init-go.el --- Go -*- lexical-binding: t; -*-

(add-to-list 'exec-path (expand-file-name "bin" (or (getenv "GOPATH") "~/go")))

(setopt go-ts-indent-offset 4)

(defun my/go-organize-imports ()
  "Add missing imports and remove unused ones."
  (when (eglot-managed-p)
    ;; Eglot signals an error when there is nothing to change.
    (ignore-errors
      (eglot-code-action-organize-imports (point-min) (point-max)))))

(defun my/go-lint ()
  "Run golangci-lint on the whole Go module."
  (interactive)
  (let ((default-directory (or (locate-dominating-file default-directory "go.mod")
                               default-directory))
        (linter (or (executable-find "golangci-lint" 'remote)
                    (user-error "golangci-lint is not installed"))))
    ;; Unlike `compile', this keeps the build command for M-p.
    (compilation-start (concat linter " run") nil (lambda (_mode) "*golangci-lint*"))))
(with-eval-after-load 'go-ts-mode
  (keymap-set go-ts-mode-map "C-c l" #'my/go-lint))

(defun my/go-setup ()
  (setq-local tab-width 4
              compile-command "go generate && go build -v && go test -v && go vet"
              ;; List symbols from the syntax tree; gopls answers only once the project is loaded.
              eglot-stay-out-of '(imenu))
  (eglot-ensure)
  (my/format-on-save)
  (add-hook 'before-save-hook #'my/go-organize-imports nil 'local))
(add-hook 'go-ts-mode-hook #'my/go-setup)

(provide 'init-go)
