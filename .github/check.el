;;; check.el --- Check that the configuration loads cleanly -*- lexical-binding: t; -*-

;; Run it after the configuration:
;; emacs --fg-daemon --init-directory=DIR -l DIR/.github/check.el

(let* ((files (directory-files (locate-user-emacs-file "lisp") t "\\.el\\'"))
       (missing (seq-remove (lambda (file) (featurep (intern (file-name-base file)))) files))
       (warnings (when (get-buffer "*Warnings*")
                   (with-current-buffer "*Warnings*" (buffer-string))))
       (byte-compile-error-on-warn t)
       (byte-compile-dest-file-function (lambda (_) (make-temp-file "check" nil ".elc")))
       broken)
  (message "Started in %s with %d packages" (emacs-init-time) (length package-alist))
  (when missing
    (message "Not loaded: %s" missing))
  (when warnings
    (message "Warnings:\n%s" warnings))

  ;; With all packages loaded, the compiler knows every function that the files may call.
  (dolist (feature (append package-activated-list
                           '(desktop diff-mode ediff eglot eww flymake go-ts-mode hideshow
                             project tab-line tramp-container)))
    (require feature nil 'noerror))
  (setq broken (seq-remove #'byte-compile-file files))
  (when broken
    (message "Does not compile: %s\n%s" broken
             (with-current-buffer "*Compile-Log*" (buffer-string))))

  (kill-emacs (if (or missing warnings broken) 1 0)))
