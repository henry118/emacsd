;;; perf.el --- Time common actions in a large project -*- lexical-binding: t; -*-

;; It types real keys in the Kubernetes repository, and measures how long Emacs ignores the
;; keyboard after each action.  It needs gopls and changes files, so use a copy:
;; PERF_PROJECT=COPY emacs -nw --init-directory=DIR -l DIR/.github/perf.el
;; COPY can also be in a container with gopls, such as /docker:NAME:/kubernetes.
;; The result is in perf.txt in DIR.  It takes about two minutes.  The first run in a new DIR may
;; be slow in some steps, because Emacs downloads grammars.

(require 'eglot)
(require 'corfu)
(require 'vertico)

(defvar perf-root (file-name-as-directory (expand-file-name (getenv "PERF_PROJECT"))))
(defvar perf-report (locate-user-emacs-file "perf.txt"))
(defvar perf-failed nil)
(defvar perf-worst 0 "Longest delay in this step, in seconds.")
(defvar perf-tick (float-time) "Time of the last tick.")
(defvar perf-sent nil "Time when the probe key was sent, or nil.")
(defvar perf-action nil "Function that the key <f11> calls.")
(defvar perf-place nil "Buffer and position of the window when this step began.")

(defun perf-open (file)
  "Return a function that opens FILE of the project."
  (lambda ()
    ;; Otherwise Magit asks to save it.
    (set-buffer-modified-p nil)
    (find-file (concat perf-root file))))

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

(defun perf-in (mode)
  "Return a function that checks for MODE in the selected window."
  (lambda () (with-current-buffer (window-buffer) (derived-mode-p mode))))

(defun perf-list-p ()
  "Return non-nil if the minibuffer shows a list with entries."
  (when-let* ((window (active-minibuffer-window)))
    (with-current-buffer (window-buffer window)
      (> vertico--total 0))))

(defun perf-moved-p ()
  "Return non-nil if the window shows another place than before this step."
  (not (equal perf-place (cons (window-buffer) (window-point)))))

(defun perf-saved-p ()
  "Return non-nil if the file in the selected window is saved."
  (not (buffer-modified-p (window-buffer))))

(defun perf-completing-p ()
  "Return non-nil if the completion popup has entries."
  (with-current-buffer (window-buffer)
    (> corfu--total 0)))

;; Name, keys or function, and seconds to watch.  Then the longest delay allowed, if not 2,
;; and a function that returns nil if the action did not work.
(defvar perf-steps
  `(("open a Go file" ,(perf-open "pkg/kubelet/kubelet.go") 3)
    ("open a second one while gopls loads" ,(perf-open "pkg/kubelet/server/server.go") 3)
    ("scroll while gopls loads" "<next> <next> <next>" 1 nil perf-moved-p)
    ("type while gopls loads" "C-e RET f m t . P r i" 3)
    ("save while gopls loads" ,#'perf-edit 2 nil perf-saved-p)
    ("M-m while gopls loads" "M-m" 2 nil perf-list-p)
    ("quit M-m" "C-g" 1)
    ("open a 36000-line Go file" ,(perf-open "pkg/apis/core/validation/validation_test.go") 3)
    ("open a 4 MB JSON file" ,(perf-open "api/openapi-spec/swagger.json") 3)
    ("type in it" "a b c" 2)
    ("open a YAML file"
     ,(perf-open "cluster/addons/metrics-server/metrics-server-deployment.yaml")
     2)
    ("open a Markdown file" ,(perf-open "README.md") 2)
    ("C-x b" "C-x b" 1 nil perf-list-p)
    ("preview buffers" "<down> <down> <next>" 2 nil perf-list-p)
    ("quit C-x b" "C-g" 1)
    ("C-x p f" "C-x p f" 2 nil perf-list-p)
    ("filter files" "k u b e l e t" 2 nil perf-list-p)
    ("quit C-x p f" "C-g" 1)
    ("search the project" "M-s r K u b e l e t" 3 nil perf-list-p)
    ("preview results" "<down> <next> <next>" 2 nil perf-list-p)
    ("quit the search" "C-g" 1)
    ("Magit status" "C-'" 4 10 ,(perf-in 'magit-status-mode))
    ("refresh Magit" "g" 3 10 ,(perf-in 'magit-status-mode))
    ("open the terminal" "C-`" 2 nil ,(perf-in 'eat-mode))
    ("close the terminal" "C-`" 1 nil perf-moved-p)
    ("wait for gopls" ignore 1)
    ("go to a function" ,(perf-goto "^func \\(NewMainKubelet\\)") 3)
    ;; The first search is slow in gopls itself.
    ("C-, the first time" "C-," 2 60 perf-list-p)
    ("quit C-," "C-g" 1)
    ("C-, again" "C-," 2 nil perf-list-p)
    ("quit C-, again" "C-g" 1)
    ("go to an interface" ,(perf-goto "^type \\(SyncHandler\\) interface") 2)
    ("C-. the first time" "C-." 2 60 perf-moved-p)
    ("go to a call" ,(perf-goto "= \\(newCrashLoopBackOff\\)(") 2)
    ("M-." "M-." 2 nil perf-moved-p)
    ("M-," "M-," 1 nil perf-moved-p)
    ("go into a method" ,(perf-goto "^\\(func\\) (kl \\*Kubelet) StartGarbageCollection") 2)
    ("type with completion" "C-e RET k l . g e t P" 3 nil perf-completing-p)
    ("save" ,(lambda () (undo-only 20) (perf-edit)) 3 nil perf-saved-p)
    ("change go.mod" ,(lambda ()
                        (find-file (concat perf-root "go.mod"))
                        (goto-char (point-max))
                        (insert "// perf\n")
                        (save-buffer))
     1)
    ;; This makes gopls load the project again.  The limit for formatting is 3 seconds.
    ("save while gopls loads again" ,(lambda ()
                                       (find-file (concat perf-root "pkg/kubelet/kubelet.go"))
                                       (perf-edit))
     3 6 perf-saved-p)
    ("M-m" "M-m" 2 nil perf-list-p)
    ("quit M-m again" "C-g" 1)
    ("close all Go files" ,(lambda ()
                             (dolist (buffer (match-buffers "\\.go\\'"))
                               (with-current-buffer buffer (set-buffer-modified-p nil))
                               (kill-buffer buffer)))
     3 4)))

(defun perf-log (format &rest args)
  "Add a line made from FORMAT and ARGS to the report."
  (write-region (concat (apply #'format format args) "\n") nil perf-report t 'quiet))

(defun perf-keys (keys)
  "Queue KEYS, as if typed."
  (setq unread-command-events
        (append unread-command-events (listify-key-sequence (kbd keys))))
  ;; Emacs may already wait for real input, and then it does not see these keys until it wakes up.
  (run-with-timer 0.2 nil (lambda ()
                            (when unread-command-events
                              (signal-process (emacs-pid) 'sigusr1)))))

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

(defun perf-exit ()
  "Report the result and quit."
  (perf-log "%s" (if perf-failed "FAILED" "PASSED"))
  (dolist (process (process-list))
    (set-process-query-on-exit-flag process nil))
  (setq kill-emacs-query-functions nil)
  (kill-emacs (if perf-failed 1 0)))

(defun perf-fail (format &rest args)
  "Report an error made from FORMAT and ARGS."
  (setq perf-failed t)
  (perf-log "ERROR  %s" (apply #'format format args)))

(defun perf-run (steps)
  "Do the first of STEPS, and the others after it."
  (pcase-let ((`((,_ ,action ,seconds . ,_) . ,_) steps))
    (setq perf-worst 0
          perf-tick (float-time)
          perf-place (cons (window-buffer) (window-point)))
    (if (stringp action)
        (perf-keys action)
      (setq perf-action action)
      (perf-keys "<f11>"))
    (perf-send-probe)
    (run-with-timer seconds nil #'perf-finish steps (float-time))))

(defun perf-finish (steps start)
  "Report the first of STEPS, which began at START, when Emacs is ready for it."
  (condition-case err
      (pcase-let ((`(,name ,action ,_ ,limit ,check) (car steps)))
        ;; C-g can drop the probe.  If Emacs is busy instead, the probe is still in this list.
        (when (and (equal action "C-g") perf-sent (null unread-command-events)
                   (> (- (float-time) perf-sent) 0.5))
          (setq perf-sent nil))
        (if (and (< (- (float-time) start) 90)
                 (or perf-sent
                     (and (equal name "wait for gopls") (perf-loading-p))))
            (run-with-timer 0.2 nil #'perf-finish steps start)
          (when perf-sent
            (setq perf-worst (max perf-worst (- (float-time) perf-sent))))
          (let ((slow (> perf-worst (or limit 2))))
            (setq perf-failed (or perf-failed slow))
            (perf-log "%-6s %5.2f s  %s" (if slow "SLOW" "ok") perf-worst name))
          (when (and check (not (funcall check)))
            (perf-fail "%s did not work" name))
          (when (and (active-minibuffer-window) (not (eq check 'perf-list-p)))
            (perf-fail "%s left a question open: %s" name
                       (with-current-buffer (window-buffer (active-minibuffer-window))
                         (minibuffer-prompt))))
          (when (and (equal name "wait for gopls") (perf-loading-p))
            (perf-fail "gopls did not load the project"))
          (if (cdr steps)
              (perf-run (cdr steps))
            (perf-exit))))
    (error (perf-fail "%s" (error-message-string err))
           (perf-exit))))

(keymap-global-set "<f11>" (lambda () (interactive) (funcall perf-action)))
(keymap-global-set "<f12>" #'perf-probe)
;; An error drops the keys that wait, and the probe with them.
(add-function :before command-error-function
              (lambda (data &rest _)
                (setq perf-sent nil)
                (unless (memq (car data) '(quit minibuffer-quit))
                  (perf-fail "%s" (error-message-string data)))))
(advice-add 'undefined :before (lambda () (perf-fail "Unbound key %s" (key-description
                                                                      (this-command-keys)))))
(advice-add 'y-or-n-p :override #'always)
;; After the change of go.mod, gopls may offer to run govulncheck.
(cl-defmethod eglot-handle-request :around
  (_server (_method (eql window/showMessageRequest)) &rest _))
(run-with-timer 1 1 #'perf-send-probe)
(run-with-timer 0.05 0.05 (lambda ()
                            (setq perf-worst (max perf-worst (- (float-time) perf-tick 0.05))
                                  perf-tick (float-time))))

(write-region "" nil perf-report nil 'quiet)
(setq recentf-list nil)
(if (and (let ((default-directory perf-root)) (executable-find "gopls" 'remote))
         (file-exists-p (concat perf-root "pkg/kubelet/kubelet.go")))
    (run-with-timer 1 nil #'perf-run perf-steps)
  (perf-fail "This needs gopls and a copy of Kubernetes in PERF_PROJECT")
  (perf-exit))
