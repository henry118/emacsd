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
  :hook (python-base-mode . eglot-ensure)
  :bind (:map eglot-mode-map
              ("C-." . eglot-find-implementation)
              ("C-c r" . eglot-rename)
              ("C-c a" . eglot-code-actions))
  :config
  (setq-default eglot-workspace-configuration
                '(:basedpyright (:analysis (:typeCheckingMode "standard")))))

(use-package flymake
  :ensure nil
  :bind (:map flymake-mode-map
              ("C-c e" . consult-flymake)))

;; Show documentation in a floating window in the corner, not in the echo area.
(use-package eldoc-box
  :hook (eglot-managed-mode . eldoc-box-hover-mode))

(defun my/format-on-save ()
  "Format this buffer with its language server before each save."
  (add-hook 'before-save-hook
            (lambda ()
              (when (eglot-managed-p)
                (eglot-format-buffer)))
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

(use-package markdown-mode
  :custom
  (markdown-fontify-code-blocks-natively t))

(use-package mermaid-mode)
(use-package protobuf-mode)

(provide 'init-lang)
