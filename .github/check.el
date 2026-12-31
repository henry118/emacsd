;;; check.el --- Check that the configuration loads cleanly -*- lexical-binding: t; -*-

;; Run it after the configuration:
;; emacs --fg-daemon --init-directory=DIR -l DIR/.github/check.el

(let* ((files (directory-files (locate-user-emacs-file "lisp") t "\\.el\\'"))
       (missing (seq-remove (lambda (file) (featurep (intern (file-name-base file)))) files))
       (warnings (when (get-buffer "*Warnings*")
                   (with-current-buffer "*Warnings*" (buffer-string))))
       (save-place-alist '(("/docker:container:/file" . 1)))
       (recentf-list '("/docker:container:/file"))
       ;; These make each start slower, also through the packages that they load.
       (early (progn
                (save-place--normalize-alist)
                (recentf-cleanup)
                (seq-filter #'featurep '(cc-mode embark ob-core package tramp))))
       ;; Set after TRAMP loads, they miss the containers of earlier sessions.
       (late (not (bound-and-true-p tramp-connection-properties)))
       (byte-compile-error-on-warn t)
       (compiled (make-temp-file "check" nil ".elc"))
       (byte-compile-dest-file-function (lambda (_) compiled))
       unknown broken)
  (message "Started in %s with %d packages" (emacs-init-time) (length package-alist))
  (when missing
    (message "Not loaded: %s" missing))
  (when early
    (message "Loaded too early: %s" early))
  (when late
    (message "TRAMP does not know its settings for Docker"))
  (when warnings
    (message "Warnings:\n%s" warnings))

  ;; With all packages loaded, the compiler knows every function that the files may call.
  (dolist (feature (append package-activated-list
                           '(cc-mode desktop diff-mode ediff eglot eww flymake go-ts-mode hideshow
                             package project python tab-line tramp-container tramp-sh)))
    (require feature nil 'noerror))
  (setq broken (seq-remove #'byte-compile-file
                           (append (mapcar #'locate-user-emacs-file '("early-init.el" "init.el"))
                                   files)))
  (delete-file compiled)
  (when broken
    (message "Does not compile: %s\n%s" broken
             (with-current-buffer "*Compile-Log*" (buffer-string))))

  ;; A key also makes an autoload for a command that does not exist, so load it.
  (setq unknown (seq-remove (lambda (command)
                              (ignore-errors
                                (autoload-do-load (symbol-function command) command)
                                (commandp command)))
                            (delq nil (mapcar #'cadr personal-keybindings))))
  (when unknown
    (message "Keys with an unknown command: %s" unknown))

  (kill-emacs (if (or missing early late warnings broken unknown) 1 0)))
