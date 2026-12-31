;;; init-ai.el --- Claude Code, quick ask and rewrite -*- lexical-binding: t; -*-

;; Show files that Claude changes on disk.
(global-auto-revert-mode)

(setopt ediff-window-setup-function #'ediff-setup-windows-plain)

(keymap-global-unset "M-i")

;; Not on ELPA or MELPA.  Read the changes before moving :rev forward.  Where the package is
;; already installed, delete it first, or the new :rev has no effect.
;; Unlike for other packages, a failed download is an error, which would stop the startup.
(with-demoted-errors "Claude sessions do not work: %S"
  (use-package claude-code-ide
    :vc (:url "https://github.com/manzaltu/claude-code-ide.el"
         :rev "3e742ae7da47ef61091cc45d0f9e11172c376431")
    :custom
    (claude-code-ide-terminal-backend 'eat)
    (claude-code-ide-show-backend-recommendation nil)
    ;; Do not let Claude run Lisp in this Emacs, or use extra Emacs tools without asking.
    (claude-code-ide-enable-execute-code nil)
    (claude-code-ide-mcp-allowed-tools nil)
    ;; Ask before each edit, even if Claude Code itself defaults to auto mode.
    (claude-code-ide-cli-extra-flags "--permission-mode manual")
    :bind (("M-i i" . claude-code-ide-menu)
           ("M-i m" . claude-code-ide-insert-at-mentioned))))

(defun my/claude-run (system input callback)
  "Send INPUT to the claude CLI with the SYSTEM prompt.
Call CALLBACK with the answer.  Claude gets no tools, so it sees only INPUT."
  (let* ((default-directory temporary-file-directory)
         (errors (generate-new-buffer " *claude errors*"))
         (process
          (make-process
           :name "claude"
           :buffer (generate-new-buffer " *claude output*")
           :stderr errors
           :connection-type 'pipe
           :command (list "claude" "-p" "--tools" "" "--restricted" "--strict-mcp-config"
                          "--no-session-persistence" "--system-prompt" system)
           :sentinel
           (lambda (process _event)
             (unless (process-live-p process)
               (let ((output (with-current-buffer (process-buffer process) (buffer-string)))
                     (error-text (with-current-buffer errors (buffer-string))))
                 (kill-buffer (process-buffer process))
                 (kill-buffer errors)
                 (if (zerop (process-exit-status process))
                     (funcall callback output)
                   (message "Claude failed: %s%s" output error-text))))))))
    ;; This pipe can close after claude itself, and must not ask about that.
    (set-process-query-on-exit-flag (get-buffer-process errors) nil)
    ;; If claude already stopped, the sentinel reports why.
    (ignore-errors
      (process-send-string process input)
      (process-send-eof process))
    (message "Asking Claude...")))

(defun my/claude-ask (question &optional code)
  "Ask Claude QUESTION, about the selected CODE if there is any."
  (interactive
   (list (read-string "Ask Claude: ")
         (when (use-region-p)
           (buffer-substring-no-properties (region-beginning) (region-end)))))
  (my/claude-run
   "Answer briefly, in Markdown."
   (concat question (when code (format "\n\n<code mode=\"%s\">\n%s\n</code>" major-mode code)))
   (lambda (answer)
     (with-current-buffer (get-buffer-create "*Claude answer*")
       (erase-buffer)
       (insert "# " question "\n\n" answer)
       (markdown-mode)
       (goto-char (point-min))
       (display-buffer (current-buffer))))))

(defun my/claude-rewrite (instruction beg end)
  "Ask Claude to rewrite the lines from BEG to END as INSTRUCTION says.
Show the result as a patch.  Nothing changes until you apply it."
  (interactive "sRewrite the selection to: \nr")
  (unless buffer-file-name
    (user-error "This buffer has no file"))
  (let* ((buffer (current-buffer))
         (beg (copy-marker (save-excursion (goto-char beg) (pos-bol)) t))
         (end (save-excursion
                (goto-char end)
                (unless (and (bolp) (> end beg))
                  (goto-char (pos-eol)))
                ;; Text added to the last line changes it, but a new line after it does not.
                (copy-marker (point) (not (bolp)))))
         (code (buffer-substring-no-properties beg end)))
    (my/claude-run
     "Rewrite the code as instructed. Reply with only the new code, keeping its indentation. \
No code fences and no comments about the change."
     (format "%s\n\n<code mode=\"%s\">\n%s\n</code>" instruction major-mode code)
     (lambda (answer)
       (if (not (and (buffer-live-p buffer)
                     (with-current-buffer buffer
                       (save-restriction
                         (widen)
                         (equal code (buffer-substring-no-properties beg end))))))
           (message "Claude's rewrite is not shown, because the lines have changed")
         ;; The patch needs the line numbers of now, or it could change a copy of these lines.
         (with-current-buffer buffer
           (save-restriction
             (widen)
             (let ((before (buffer-substring-no-properties (point-min) beg))
                   (after (buffer-substring-no-properties end (point-max))))
               (my/show-patch buffer-file-name
                              (concat before code after)
                              (concat before
                                      (string-trim-right (string-trim-left answer "\n+"))
                                      (when (string-suffix-p "\n" code) "\n")
                                      after))))))))))

(defun my/show-patch (file old new)
  "Show a patch that changes FILE from OLD to NEW."
  (let ((old-file (make-temp-file "old" nil nil old))
        (new-file (make-temp-file "new" nil nil new)))
    (with-current-buffer (get-buffer-create "*Claude rewrite*")
      (setq default-directory temporary-file-directory)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (call-process "diff" nil t nil "-u" "--label" file "--label" file old-file new-file))
      (delete-file old-file)
      (delete-file new-file)
      (diff-mode)
      (goto-char (point-min))
      (if (eobp)
          (message "Claude changed nothing")
        (pop-to-buffer (current-buffer))
        (message "Apply one change with C-c C-a, or all with C-c RET a")))))

(keymap-global-set "M-i a" #'my/claude-ask)
(keymap-global-set "M-i r" #'my/claude-rewrite)

(provide 'init-ai)
