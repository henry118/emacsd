;;; init-go.el --- Go -*- lexical-binding: t; -*-

(add-to-list 'exec-path (expand-file-name "bin" (or (getenv "GOPATH") "~/go")))

(setopt go-ts-indent-offset 4)

(defun my/go-organize-imports ()
  "Add missing imports and remove unused ones."
  (when (eglot-managed-p)
    ;; Eglot signals an error when there is nothing to change.
    (ignore-errors
      (eglot-code-action-organize-imports (point-min) (point-max)))))

(defun my/go-setup ()
  (setq-local tab-width 4
              compile-command "go generate && go build -v && go test -v && go vet")
  (eglot-ensure)
  (my/format-on-save)
  (add-hook 'before-save-hook #'my/go-organize-imports nil 'local))
(add-hook 'go-ts-mode-hook #'my/go-setup)

(provide 'init-go)
