;;; perf.el --- Time common actions in a large project -*- lexical-binding: t; -*-

;; It types real keys in the Kubernetes repository, and measures how long Emacs ignores the
;; keyboard after each action.  It needs gopls and changes files, so use a copy:
;; PERF_PROJECT=COPY emacs -nw --init-directory=DIR -l DIR/.github/perf.el
;; The result is in perf.txt in DIR.  It takes about two minutes.

(require 'eglot)

(defvar perf-root (file-name-as-directory (expand-file-name (getenv "PERF_PROJECT"))))
(defvar perf-report (locate-user-emacs-file "perf.txt"))
(defvar perf-failed nil)
(defvar perf-worst 0 "Longest delay in this step, in seconds.")
(defvar perf-tick (float-time) "Time of the last tick.")
(defvar perf-sent nil "Time when the probe key was sent, or nil.")
(defvar perf-action nil "Function that the key <f11> calls.")

(defun perf-open (file)
  "Return a function that opens FILE of the project."
  (lambda () (find-file (concat perf-root file))))

(defun perf-goto (regexp)
  "Return a function that goes to the first group of REGEXP in kubelet.go."
  (lambda ()
    (find-file (concat perf-root "pkg/kubelet/kubelet.go"))
    (goto-char (point-min))
    (re-search-forward regexp)
    (goto-char (match-beginning 1))))

(defun perf-edit ()
  "Change and save the current file."
  (goto-char (point-min))
  (end-of-line)
  (insert " ")
  (save-buffer))

;; Name, keys or function, seconds to watch, and the longest delay allowed if not 1.
(defvar perf-steps
  `(("open a Go file" ,(perf-open "pkg/kubelet/kubelet.go") 3)
    ("open a second one while gopls loads" ,(perf-open "pkg/kubelet/server/server.go") 3)
    ("scroll while gopls loads" "<next> <next> <next>" 1)
    ("type while gopls loads" "C-e RET f m t . P r i" 3)
    ("save while gopls loads" ,#'perf-edit 2)
    ("M-m while gopls loads" "M-m" 2)
    ("quit M-m" "C-g" 1)
    ("open a 36000-line Go file" ,(perf-open "pkg/apis/core/validation/validation_test.go") 3)
    ("open a 4 MB JSON file" ,(perf-open "api/openapi-spec/swagger.json") 3)
    ("type in it" "a b c" 2)
    ("open a YAML file"
     ,(perf-open "cluster/addons/metrics-server/metrics-server-deployment.yaml")
     2)
    ("open a Markdown file" ,(perf-open "README.md") 2)
    ("C-x b" "C-x b" 1)
    ("preview buffers" "<down> <down> <next>" 2)
    ("quit C-x b" "C-g" 1)
    ("C-x p f" "C-x p f" 2)
    ("filter files" "k u b e l e t" 2)
    ("quit C-x p f" "C-g" 1)
    ("search the project" "M-s r K u b e l e t" 3)
    ("preview results" "<down> <next> <next>" 2)
    ("quit the search" "C-g" 1)
    ("Magit status" "C-'" 4 5)
    ("refresh Magit" "g" 2)
    ("open the terminal" "C-`" 2)
    ("close the terminal" "C-`" 1)
    ("wait for gopls" ignore 1)
    ("go to a function" ,(perf-goto "^func \\(NewMainKubelet\\)") 3)
    ;; The first search is slow in gopls itself.
    ("C-, the first time" "C-," 2 20)
    ("quit C-," "C-g" 1)
    ("C-, again" "C-," 2)
    ("quit C-, again" "C-g" 1)
    ("go to an interface" ,(perf-goto "^type \\(SyncHandler\\) interface") 2)
    ("C-. the first time" "C-." 2 20)
    ("go to a call" ,(perf-goto "= \\(newCrashLoopBackOff\\)(") 2)
    ("M-." "M-." 2)
    ("M-," "M-," 1)
    ("type with completion" "C-e RET k l . g e t P" 3)
    ("save" ,(lambda () (undo-only 20) (perf-edit)) 3)
    ("M-m" "M-m" 2)
    ("quit M-m again" "C-g" 1)
    ("close all Go files" ,(lambda ()
                             (dolist (buffer (match-buffers "\\.go\\'"))
                               (with-current-buffer buffer (set-buffer-modified-p nil))
                               (kill-buffer buffer)))
     3 3)))

(defun perf-log (format &rest args)
  "Add a line made from FORMAT and ARGS to the report."
  (write-region (concat (apply #'format format args) "\n") nil perf-report t 'quiet))

(defun perf-keys (keys)
  "Queue KEYS, as if typed."
  (setq unread-command-events
        (append unread-command-events (listify-key-sequence (kbd keys)))))

(defun perf-probe ()
  "Record how long the probe key waited."
  (interactive)
  (when perf-sent
    (setq perf-worst (max perf-worst (- (float-time) perf-sent))
          perf-sent nil))
  (setq this-command last-command))

(defun perf-send-probe ()
  "Send the probe key, unless one is waiting."
  (unless perf-sent
    (setq perf-sent (float-time))
    (perf-keys "<f12>")))

(defun perf-loading-p ()
  "Return non-nil while gopls loads the project."
  (with-current-buffer (find-buffer-visiting (concat perf-root "pkg/kubelet/kubelet.go"))
    (my/eglot-loading-p (eglot-current-server))))

(defun perf-run (steps)
  "Do the first of STEPS, and the others after it."
  (pcase steps
    ('nil (perf-log "%s" (if perf-failed "FAILED" "PASSED"))
          (dolist (process (process-list))
            (set-process-query-on-exit-flag process nil))
          (setq kill-emacs-query-functions nil)
          (set-buffer-modified-p nil)
          (kill-emacs (if perf-failed 1 0)))
    (`((,_ ,action ,seconds . ,_) . ,_)
     (setq perf-worst 0
           perf-tick (float-time))
     (if (stringp action)
         (perf-keys action)
       (setq perf-action action)
       (perf-keys "<f11>"))
     (perf-send-probe)
     (run-with-timer seconds nil #'perf-finish steps (float-time)))))

(defun perf-finish (steps start)
  "Report the first of STEPS, which began at START, when Emacs is ready for it."
  (pcase-let ((`(,name ,_ ,_ ,limit) (car steps)))
    (if (and (< (- (float-time) start) 90)
             (or (and perf-sent (> (- (float-time) perf-sent) 0.3))
                 (and (equal name "wait for gopls") (perf-loading-p))))
        (run-with-timer 0.2 nil #'perf-finish steps start)
      (when perf-sent
        (setq perf-worst (max perf-worst (- (float-time) perf-sent))))
      (let ((slow (> perf-worst (or limit 1))))
        (setq perf-failed (or perf-failed slow))
        (perf-log "%-6s %5.2f s  %s" (if slow "SLOW" "ok") perf-worst name))
      (perf-run (cdr steps)))))

(keymap-global-set "<f11>" (lambda () (interactive) (funcall perf-action)))
(keymap-global-set "<f12>" #'perf-probe)
;; An error drops the keys that wait, and the probe with them.
(add-function :before command-error-function
              (lambda (data &rest _)
                (setq perf-sent nil)
                (unless (memq (car data) '(quit minibuffer-quit))
                  (setq perf-failed t)
                  (perf-log "ERROR  %s" (error-message-string data)))))
(advice-add 'y-or-n-p :override #'always)
(run-with-timer 1 1 #'perf-send-probe)
(run-with-timer 0.05 0.05 (lambda ()
                            (setq perf-worst (max perf-worst (- (float-time) perf-tick 0.05))
                                  perf-tick (float-time))))

(write-region "" nil perf-report nil 'quiet)
(run-with-timer 1 nil #'perf-run perf-steps)
