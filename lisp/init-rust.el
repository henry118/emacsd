;;; init-rust.el --- Rust -*- lexical-binding: t; -*-

(defun my/rust-setup ()
  (setq-local compile-command "cargo build")
  (eglot-ensure)
  (my/format-on-save))
(add-hook 'rust-ts-mode-hook #'my/rust-setup)

(provide 'init-rust)
