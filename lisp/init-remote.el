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

(defun my/container-hang-up ()
  "Stop everything that this Emacs started in containers."
  (when (featurep 'tramp)
    (dolist (container (seq-uniq (mapcar #'tramp-file-name-host
                                         (seq-filter (lambda (connection)
                                                       (equal (tramp-file-name-method connection)
                                                              "docker"))
                                                     (tramp-list-connections)))))
      (call-process "docker" nil 0 nil "exec" container "sh" "-c"
                    (format "for p in /proc/[0-9]*; do
                               grep -q %s $p/environ 2>/dev/null && kill -HUP ${p#/proc/}
                             done" my/container-tag)))))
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
  (let* ((start "{{if .Mounts}}{{(index .Mounts 0).Destination}}\
{{else}}{{.Config.WorkingDir}}{{end}}")
         (dir (car (process-lines "docker" "inspect" "--format" start container)))
         (default-directory (format "/docker:%s:%s" container (file-name-as-directory dir))))
    (call-interactively #'find-file)))
(keymap-global-set "C-c d" #'my/container-open)

(provide 'init-remote)
