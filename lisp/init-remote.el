;;; init-remote.el --- Work inside containers and on remote hosts -*- lexical-binding: t; -*-

(with-eval-after-load 'tramp
  ;; Find tools such as gopls through the PATH of the container or host itself.
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path)
  ;; An image sets PATH itself, and a login shell would reset it.
  (add-to-list 'tramp-connection-properties '("\\`/docker:" "remote-shell-login" ("")))
  ;; Private, so TRAMP need not ask before auto-saving files owned by root.
  (setopt tramp-auto-save-directory (locate-user-emacs-file "tramp-auto-save")))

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
