;;; init-c.el --- C and C++ -*- lexical-binding: t; -*-

(use-package gtags-mode
  :demand t
  :bind (("C-c i" . gtags-mode-create)
         ("C-c u" . gtags-mode-update))
  :config (gtags-mode))

(defun my/c-setup ()
  "Use clangd, or gtags in a tree that has only a gtags database."
  (unless (and (locate-dominating-file default-directory "GTAGS")
               (not (locate-dominating-file default-directory "compile_commands.json"))
               ;; Clangd looks here too, and CMake writes it here.
               (not (locate-dominating-file default-directory "build/compile_commands.json")))
    (eglot-ensure)))

(use-package cc-mode
  :ensure nil
  :custom
  (c-basic-offset 4)
  (c-offsets-alist '((substatement-open . 0)
                     (case-label . +)
                     (innamespace . 4)
                     (arglist-intro . +)
                     (arglist-close . 0)))
  :hook ((c-mode c++-mode) . my/c-setup)
  :bind (:map c-mode-base-map
              ("M-o" . ff-find-other-file)))

;; Without a .clang-format file, keep the indentation above instead of LLVM style.
(with-eval-after-load 'eglot
  (add-to-list 'eglot-server-programs
               '((c-mode c++-mode) "clangd" "--fallback-style=none")))

(provide 'init-c)
