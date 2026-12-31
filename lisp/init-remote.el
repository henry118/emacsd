;;; init-remote.el --- Work inside containers and on remote hosts -*- lexical-binding: t; -*-

(with-eval-after-load 'tramp
  ;; Find tools such as gopls through the PATH of the container or host itself.
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path)
  ;; An image sets PATH itself, and a login shell would reset it.
  (add-to-list 'tramp-connection-properties '("\\`/docker:" "remote-shell-login" ("")))
  ;; Private, so TRAMP need not ask before auto-saving files owned by root.
  (setopt tramp-auto-save-directory (locate-user-emacs-file "tramp-auto-save")))

;; Docker leaves programs running in a container when Emacs quits.  So tag all that TRAMP
;; starts there with an environment variable, and hang up everything with this tag.
(defvar my/container-tag
  (format "EMACS_SESSION=%d-%s" (emacs-pid) (format-time-string "%s" before-init-time)))

(with-eval-after-load 'tramp
  (require 'tramp-container)
  (let ((login-args (cadr (assq 'tramp-login-args (cdr (assoc "docker" tramp-methods))))))
    (push (list "-e" my/container-tag) (cdr login-args))))

;; TRAMP forgets a connection that was closed, but its programs may still run.
(defvar my/containers nil "Container and user of each connection in this session.")
(defun my/remember-container (_process vec)
  "Remember the container of the TRAMP connection VEC."
  (when (equal (tramp-file-name-method vec) "docker")
    (cl-pushnew (list (tramp-file-name-host vec) (tramp-file-name-user vec))
                my/containers :test #'equal)))
(advice-add 'tramp-open-connection-setup-interactive-shell :before #'my/remember-container)

(defun my/container-hang-up ()
  "Stop everything that this Emacs started in containers."
  ;; The current directory may no longer exist.
  (let ((default-directory "/"))
    (pcase-dolist (`(,container ,user) my/containers)
      ;; As the same user.  Even root may not read the environment of another user's programs.
      (apply #'call-process "docker" nil 0 nil
             `("exec" ,@(when user (list "-u" user)) ,container "sh" "-c"
               ,(format "for p in /proc/[0-9]*; do
                           grep -q %s $p/environ 2>/dev/null && kill -HUP ${p#/proc/}
                         done" my/container-tag))))))
(add-hook 'kill-emacs-hook #'my/container-hang-up)

;; Keep Docker's "What's next" advice out of build output.
(setenv "DOCKER_CLI_HINTS" "false")

(defun my/container-open (container)
  "Open a file or directory inside the running CONTAINER.
Language servers, builds and shells started from there run in the container."
  (interactive
   (list (completing-read "Container: "
                          (process-lines "docker" "ps" "--format" "{{.Names}}")
                          nil 'must-match)))
  (let* ((places "{{range .Mounts}}{{println .Destination}}{{end}}{{.Config.WorkingDir}}/")
         (dirs (mapcar (lambda (dir)
                         (format "/docker:%s:%s" container (file-name-as-directory dir)))
                       (process-lines "docker" "inspect" "--format" places container)))
         ;; A mount may also be a single file.
         (default-directory (seq-find #'file-directory-p dirs)))
    (call-interactively #'find-file)))
(keymap-global-set "C-c d" #'my/container-open)

(provide 'init-remote)
