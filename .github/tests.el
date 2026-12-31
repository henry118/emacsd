;;; tests.el --- Behaviour tests -*- lexical-binding: t; -*-

;; Run it after the configuration:
;; emacs --fg-daemon --init-directory=DIR -l DIR/.github/tests.el

(require 'ert)
(require 'ert-x)

(defun test-program (name script)
  "Create an executable NAME that runs the shell SCRIPT, and return its directory."
  (let* ((dir (make-temp-file "bin" 'dir))
         (file (expand-file-name name dir)))
    (write-region (concat "#!/bin/sh\n" script "\n") nil file nil 'quiet)
    (set-file-modes file #o755)
    (add-hook 'kill-emacs-hook (lambda () (delete-directory dir 'recursive)))
    dir))

(defun test-wait (condition)
  "Wait up to 30 seconds until the function CONDITION returns non-nil."
  (with-timeout (30 (ert-fail "Timed out"))
    (while (not (funcall condition))
      (accept-process-output nil 0.1))))

(defun test-contents (file)
  "Return the contents of FILE on disk."
  (with-temp-buffer
    (insert-file-contents file)
    (buffer-string)))

(ert-deftest trims-spaces-only-where-they-mean-nothing ()
  (dolist (case '((".el" . "x\n") (".md" . "x  \n") (".tsv" . "x  \n") (".patch" . "x  \n")))
    (ert-with-temp-file file
      :suffix (car case)
      (with-current-buffer (find-file-noselect file)
        (insert "x  \n")
        (save-buffer)
        (kill-buffer))
      (should (equal (test-contents file) (cdr case))))))

(ert-deftest claude-rewrite-waits-for-approval ()
  (ert-with-temp-file file
    :suffix ".txt"
    :text "one\ntwo\nthree\n"
    (let ((exec-path (cons (test-program "claude" "cat > /dev/null; echo changed") exec-path)))
      (with-current-buffer (find-file-noselect file)
        (goto-char (point-min))
        (forward-line)
        (my/claude-rewrite "change it" (point) (point))
        (test-wait (lambda () (get-buffer "*Claude rewrite*")))
        (should (equal (buffer-string) "one\ntwo\nthree\n"))
        (with-current-buffer "*Claude rewrite*"
          (diff-apply-buffer))
        (should (equal (buffer-string) "one\nchanged\nthree\n"))))))

(ert-deftest claude-rewrite-finds-the-right-copy ()
  (let ((block "a\nb\nc\nx\nd\ne\nf\n"))
    (ert-with-temp-file file
      :suffix ".txt"
      :text (concat block block)
      (let ((exec-path (cons (test-program "claude" "cat > /dev/null; sleep 1; echo changed")
                             exec-path)))
        (with-current-buffer (find-file-noselect file)
          (goto-char (point-max))
          (search-backward "x")
          (narrow-to-region (pos-bol) (point-max))
          (my/claude-rewrite "change it" (point) (point))
          (save-restriction
            (widen)
            (goto-char (point-min))
            (insert (make-string 12 ?\n)))
          (test-wait (lambda ()
                       (when-let* ((patch (get-buffer "*Claude rewrite*")))
                         (string-search file (with-current-buffer patch (buffer-string))))))
          (widen)
          (with-current-buffer "*Claude rewrite*"
            (diff-apply-buffer)
            (kill-buffer))
          (should (equal (buffer-string)
                         (concat (make-string 12 ?\n) block
                                 (string-replace "x" "changed" block)))))))))

(ert-deftest claude-rewrite-notices-changed-lines ()
  ;; Selected lines, where text is added meanwhile, and whether the patch still fits.
  (dolist (case '((1 5 1 t) (1 5 5 t) (1 5 3 nil) (1 4 4 nil) (5 5 5 nil)))
    (pcase-let ((`(,beg ,end ,place ,fits) case)
                (shown nil))
      (ert-with-temp-file file
        :suffix ".txt"
        :text "a\nb\n\nc\n"
        (with-current-buffer (find-file-noselect file)
          (cl-letf (((symbol-function 'my/claude-run)
                     (lambda (_system _input callback)
                       (goto-char place)
                       (insert (if fits "new\n" "new"))
                       (funcall callback "answer")))
                    ((symbol-function 'my/show-patch) (lambda (&rest _) (setq shown t))))
            (my/claude-rewrite "change it" beg end))
          (set-buffer-modified-p nil)
          (kill-buffer)))
      (should (eq shown fits)))))

(ert-deftest markdown-preview-keeps-the-whole-source ()
  (ert-with-temp-file file
    :suffix ".md"
    :text "# One\n\n# Two\n"
    (let ((exec-path (cons (test-program "comrak" "cat") exec-path))
          (page (make-temp-file "page" nil ".html")))
      (with-current-buffer (find-file-noselect file)
        (search-forward "# Two")
        (insert " new")
        (narrow-to-region (pos-bol) (point-max))
        (markdown-export page)
        (should (string-search "# One" (test-contents page)))
        (delete-file page)
        (should (equal (test-contents file) "# One\n\n# Two\n"))
        (should (buffer-modified-p))
        (widen)
        (should (equal (buffer-string) "# One\n\n# Two new\n"))
        (set-buffer-modified-p nil)))))

(ert-deftest markdown-preview-finds-local-files ()
  (ert-with-temp-directory dir
    (let ((exec-path (cons (test-program "comrak" "cat") exec-path)))
      (with-temp-buffer
        (setq default-directory (file-name-as-directory (expand-file-name "my dir" dir)))
        (make-directory default-directory)
        (insert "<img src=\"a%20b.png\"> <a href=\"../c.md\"> <a href=\"#part\"> "
                "<img src=\"https://x.org/d.png\"> <a href=\"mailto:e@x.org\">")
        (markdown-mode)
        (with-current-buffer (markdown-standalone)
          (should (string-search "\"a%20b.png\"" (buffer-string))))
        (cl-letf (((symbol-function 'browse-url-of-buffer) #'set-buffer))
          (markdown-preview)
          (dolist (link (list (format "\"file://%smy%%20dir/a%%20b.png\"" dir)
                              (format "\"file://%sc.md\"" dir)
                              "\"#part\"" "\"https://x.org/d.png\"" "\"mailto:e@x.org\""))
            (should (string-search link (buffer-string)))))))))

(ert-deftest markdown-preview-keeps-html-file ()
  (ert-with-temp-directory dir
    (let ((exec-path (cons (test-program "comrak" "echo '<p>preview</p>'; cat") exec-path))
          (html (expand-file-name "README.html" dir)))
      (write-region "mine" nil html)
      (with-current-buffer (find-file-noselect (expand-file-name "README.md" dir))
        (insert "text\n")
        (save-buffer)
        (markdown-live-preview-mode)
        (with-current-buffer (window-buffer)
          (should (derived-mode-p 'eww-mode))
          (should (string-match-p "preview" (buffer-string)))
          (my/markdown-live-preview-quit)))
      (should (equal (test-contents html) "mine")))))

(ert-deftest c-uses-gtags-only-without-compile-commands ()
  (dolist (case '((() . t)
                  (("GTAGS") . nil)
                  (("GTAGS" "compile_commands.json") . t)))
    (ert-with-temp-directory dir
      (let ((default-directory dir)
            clangd)
        (dolist (file (car case))
          (write-region "" nil file))
        (cl-letf (((symbol-function 'eglot-ensure) (lambda () (setq clangd t))))
          (my/c-setup))
        (should (eq clangd (cdr case)))))))

(ert-deftest watches-files-only-in-small-projects ()
  (require 'eglot)
  (dolist (case '((10 . t) (1000 . nil)))
    (let (watched)
      (cl-letf (((symbol-function 'project-files)
                 (lambda (&rest _)
                   (mapcar (lambda (n) (format "/p/%d/a.go" n)) (number-sequence 1 (car case)))))
                ((symbol-function 'project-root) (lambda (_) "/p/"))
                ((symbol-function 'eglot--project) #'ignore)
                ((symbol-function 'eglot-unregister-capability) #'ignore)
                ((symbol-function 'eglot--watch-globs) (lambda (&rest _) (setq watched t))))
        (eglot-register-capability nil 'workspace/didChangeWatchedFiles "id"
                                   :watchers [(:globPattern "**/*.go")]))
      (should (eq watched (cdr case))))))

(ert-deftest does-not-list-files-without-a-project ()
  (require 'eglot)
  (cl-letf (((symbol-function 'project-files) (lambda (&rest _) (ert-fail "Lists all files")))
            ((symbol-function 'eglot--project) (lambda (_) '(transient . "/"))))
    (eglot-register-capability nil 'workspace/didChangeWatchedFiles "id"
                               :watchers [(:globPattern "**/*.go")])))

(ert-deftest language-server-does-not-block ()
  (require 'eglot)
  (let ((request (lambda (&rest _) (make-vector 1500 'x)))
        loading)
    (cl-letf (((symbol-function 'my/eglot-loading-p) (lambda (_) loading))
              ((symbol-function 'y-or-n-p) #'always))
      (should (length= (my/eglot-request request nil :textDocument/references) 1000))
      (should (length= (my/eglot-request request nil :textDocument/completion) 1500))
      (setq loading t)
      (should-error (my/eglot-request request nil :textDocument/references) :type 'user-error)
      (should (my/eglot-request request nil :textDocument/completion)))))

;; This server starts, and then answers nothing, like gopls while it loads a large project.
(ert-deftest go-works-while-language-server-is-busy ()
  (require 'eglot)
  (require 'consult-imenu)
  (ert-with-temp-directory dir
    (let* ((replies '("{\"jsonrpc\":\"2.0\",\"id\":1,\"result\":{\"capabilities\":{\
\"documentSymbolProvider\":true,\"referencesProvider\":true,\"renameProvider\":true,\
\"documentFormattingProvider\":true}}}"
                      "{\"jsonrpc\":\"2.0\",\"method\":\"$/progress\",\"params\":{\"token\":1,\
\"value\":{\"kind\":\"begin\",\"title\":\"Setting up workspace\"}}}"))
           (script (concat (mapconcat (lambda (reply)
                                        (format "printf 'Content-Length: %d\\r\\n\\r\\n%%s' '%s'\n"
                                                (length reply) reply))
                                      replies)
                           "cat >/dev/null"))
           (exec-path (cons (test-program "gopls" script) exec-path))
           (eglot-autoreconnect nil)
           (jsonrpc--request-id 0)
           (default-directory dir)
           (project-find-functions (list (lambda (_) (cons 'transient dir))))
           one two)
      (dolist (name '("one" "two"))
        (write-region (format "package p\n\nfunc %s() {}\n" name) nil (concat name ".go")))
      ;; The first Go file may have to download and build the grammar.
      (with-temp-buffer (go-ts-mode))
      (with-timeout (40 (ert-fail "Blocked by the language server"))
        (setq one (find-file "one.go"))
        (run-hooks 'post-command-hook)
        (test-wait (lambda ()
                     (and (eglot-managed-p) (my/eglot-loading-p (eglot-current-server)))))
        (setq two (find-file "two.go"))
        (should (eglot-managed-p))
        (should (string-match-p "two" (format "%s" (consult-imenu--items))))
        (should-error (xref-find-references "two") :type 'user-error)
        (should-error (eglot-rename "three") :type 'user-error)
        (insert "// loading\n")
        (save-buffer)
        (should (string-prefix-p "// loading" (test-contents "two.go")))
        ;; Gopls can also be busy without saying so.
        (cl-letf (((symbol-function 'my/eglot-loading-p) #'ignore))
          (insert "// busy\n")
          (save-buffer))
        (should (string-search "// busy" (test-contents "two.go")))
        (kill-buffer one)
        (kill-buffer two)
        (should-not (buffer-live-p two))))))

(ert-deftest stops-programs-in-containers ()
  (require 'tramp)
  (ert-with-temp-file log
    (let* ((gone (make-temp-file "gone" 'dir))
           (exec-path (list (test-program "docker" (format "echo \"$@\" >> %s" log)) "/bin"))
           my/containers)
      (dolist (place '("/docker:one:/" "/docker:me@two:/" "/ssh:host:/"))
        (my/remember-container nil (tramp-dissect-file-name place)))
      (with-temp-buffer
        (setq default-directory (file-name-as-directory gone))
        (delete-directory gone)
        (my/container-hang-up))
      (test-wait (lambda ()
                   (let ((calls (test-contents log)))
                     (and (string-search "exec one sh" calls)
                          (string-search "exec -u me two sh" calls)
                          (string-search my/container-tag calls)))))
      (should-not (string-search "host" (test-contents log))))))

(ert-deftest positions-are-the-same-as-in-eglot ()
  (require 'eglot)
  (let ((eglots-own (advice--cd*r (symbol-function 'eglot--lsp-position-to-point))))
    (dolist (text '("" "aa\n  bé\n}\nlast" "aa\n  bé\n}\nlast\n"))
      (with-temp-buffer
        (insert text)
        (dolist (change '(nil t))
          (when change
            (goto-char (point-min))
            (insert "new\n")
            (narrow-to-region 2 3))
          (dolist (place '((1 3) (0 0) (3 2) (9 0) (-1 0) (4 0) (1 9) (2 0) (0 1) (3 0)))
            (let ((position (list :line (car place) :character (cadr place))))
              (should (equal (eglot--lsp-position-to-point position 'marker)
                             (funcall eglots-own position 'marker))))))))))

(ert-deftest language-servers-in-containers-use-a-pipe ()
  (require 'tramp)
  (ert-with-temp-file log
    (let* ((docker (format "echo \"$@\" >> %s
while [ $1 != box ]; do shift; done
shift
exec \"$@\"" log))
           (exec-path (cons (test-program "docker" docker) exec-path))
           (process-environment (cons (concat "PATH=" (string-join exec-path ":"))
                                      process-environment))
           ;; MacOS allows only a short command here.
           (tramp-remote-path '("/usr/bin" "/bin"))
           (default-directory "/docker:box:/")
           (text (concat (make-string 500000 ?x) "\n"))
           my/containers
           (start (lambda (name)
                    (make-process :name name :buffer (current-buffer) :command '("head" "-n" "1")
                                  :connection-type 'pipe :sentinel #'ignore :file-handler t))))
      (unwind-protect
          (with-temp-buffer
            (let ((server (funcall start "EGLOT (test)")))
              (should-not (process-tty-name server))
              (process-send-string server text)
              (test-wait (lambda () (= (buffer-size) (length text)))))
            ;; The main connection and other programs keep their terminal.
            (should (process-tty-name (tramp-get-connection-process
                                       (tramp-dissect-file-name default-directory))))
            (should (string-match-p " -it .*\n.* -i " (test-contents log)))
            (let ((other (funcall start "other")))
              (should (process-tty-name other))
              (delete-process other)))
        (tramp-cleanup-all-connections)))))

(ert-deftest search-falls-back-to-grep ()
  (cl-letf (((symbol-function 'consult-ripgrep) (lambda () (interactive) 'rg))
            ((symbol-function 'consult-grep) (lambda () (interactive) 'grep)))
    (let ((exec-path (list (test-program "rg" ""))))
      (should (eq (my/search-project) 'rg)))
    (let ((exec-path nil))
      (should (eq (my/search-project) 'grep)))))

(ert-deftest yamllint-prefers-project-rules ()
  (ert-with-temp-directory dir
    (let ((exec-path (list (test-program "yamllint" ""))))
      (cl-letf (((symbol-function 'flymake-mode) #'ignore))
        (with-temp-buffer
          (setq default-directory dir)
          (my/lint-yaml)
          (should (bound-and-true-p yaml-ts-mode-yamllint-options)))
        (write-region "" nil (expand-file-name ".yamllint" dir))
        (with-temp-buffer
          (setq default-directory dir)
          (my/lint-yaml)
          (should-not (bound-and-true-p yaml-ts-mode-yamllint-options)))))))

(ert-deftest shell-and-yaml-checks-run-in-any-file ()
  (let ((exec-path (append (list (test-program "shellcheck"
                                               "cat >/dev/null; echo '{\"comments\":[]}'")
                                 (test-program "yamllint"
                                               "cat >/dev/null; echo 'stdin:1:1: [error] x'"))
                           exec-path)))
    (dolist (case '((".sh" sh-mode my/lint-shell sh-shellcheck-flymake)
                    (".yaml" yaml-ts-mode my/lint-yaml yaml-ts-mode-flymake)))
      (pcase-let ((`(,suffix ,mode ,lint ,check) case))
        (ert-with-temp-file file
          :suffix suffix
          (with-current-buffer (find-file-noselect file)
            (delay-mode-hooks (funcall mode))
            (funcall lint)
            (flymake-start)
            (should-not (flymake-disabled-backends))
            (test-wait (lambda () (memq check (flymake-reporting-backends))))
            (kill-buffer)))))))

(ert-deftest recent-files-keep-remote-ones ()
  (ert-with-temp-file file
    (let ((recentf-list (list "/docker:container:/file" "/:/a*b" "/no/such/file" file)))
      (recentf-cleanup)
      (should (equal (mapcar #'expand-file-name recentf-list)
                     (list "/docker:container:/file" "/:/a*b" file))))))

(ert-deftest runs-the-test-at-point ()
  (require 'compile)
  (ert-with-temp-directory dir
    (let* ((log (expand-file-name "log" dir))
           (script (format "echo \"${PWD##*/} $*\" >> %s" log))
           (process-environment
            (cons (format "PATH=%s:%s:%s" (test-program "go" script)
                          (test-program "python3" script) (getenv "PATH"))
                  process-environment))
           (project-find-functions (list (lambda (_) (cons 'transient dir))))
           (directory (default-value 'compilation-directory))
           (root (file-name-nondirectory (directory-file-name dir)))
           (run (lambda (command)
                  (funcall command)
                  (test-wait (lambda () (not (get-buffer-process "*test*"))))
                  (car (last (split-string (test-contents log) "\n" t))))))
      (make-directory (expand-file-name "sub" dir))
      (cl-letf (((symbol-function 'my/go-setup) #'ignore)
                ((symbol-function 'eglot-ensure) #'ignore))
        (dolist (case '(("a_test.go" "package a\n\nfunc TestA() {}\n\nfunc TestB() {\n\tx()\n}\n"
                         "x()" "sub test -v -run ^TestB$")
                        ("test_a.py" "class TestC:\n    def test_d(self):\n        x()\n"
                         "x()" "ROOT -m pytest sub/test_a.py::TestC::test_d")
                        ("test_b.py" "def test_e():\n    def f():\n        x()\n"
                         "x()" "ROOT -m pytest sub/test_b.py::test_e")
                        ("test_c.py" "def test_f():\n    x = 1\n\n    assert x\n"
                         "x = 1\n" "ROOT -m pytest sub/test_c.py::test_f")))
          (pcase-let ((`(,name ,text ,place ,expected) case))
            (setq name (expand-file-name name (expand-file-name "sub" dir))
                  expected (string-replace "ROOT" root expected))
            (write-region text nil name)
            (with-current-buffer (find-file-noselect name)
              (setq-local compile-command "build")
              (search-forward place)
              (should (equal (string-trim (funcall run #'my/test-at-point)) expected))
              ;; M-p must still repeat the build.
              (should (equal compile-command "build"))
              (kill-buffer))
            (should (equal (default-value 'compilation-directory) directory))
            (write-region "" nil log)
            (with-temp-buffer
              (should (equal (string-trim (funcall run #'my/test-again)) expected))))))
      (with-temp-buffer
        (should-error (my/test-at-point) :type 'user-error)))))

(ert-deftest tabs-group-files-by-repository ()
  (ert-with-temp-directory dir
    (let (buffers)
      (unwind-protect
          (progn
            (dolist (name '("one/a" "two/b" "two/d" "one/c" "e"))
              (let ((file (expand-file-name name dir)))
                (make-directory (file-name-directory file) 'parents)
                (unless (equal name "e")
                  (make-directory (expand-file-name ".git" (file-name-directory file)) 'parents))
                (write-region "" nil file)
                (push (find-file file) buffers)))
            (let ((names (lambda ()
                           (mapcar (lambda (tab)
                                     (if (bufferp tab)
                                         (buffer-name tab)
                                       (string-trim (alist-get 'name (cdr tab)) "[^a-z]+")))
                                   (funcall tab-line-tabs-function)))))
              (should (equal (funcall names) '("one 2" "two 2" "other" "e")))
              (call-interactively #'tab-line-switch-to-prev-tab)
              (should (equal (funcall names) '("one 2" "two" "b" "d" "other 1")))
              ;; As after a real key.
              (set-buffer (window-buffer))
              (should (equal (buffer-name) "d"))
              ;; This must keep the current file and the other repositories.
              (tab-line-close-other-tabs)
              (should (equal (mapcar #'buffer-live-p (reverse buffers)) '(t nil t t t)))
              (should (equal (funcall names) '("one 2" "two" "d" "other 1")))))
        (mapc #'kill-buffer (seq-filter #'buffer-live-p buffers))))))

(ert-deftest terminal-toggles-and-keeps-its-shell ()
  (ert-with-temp-directory dir
    (let ((default-directory dir)
          (process-environment (cons "ESHELL=/bin/sh" process-environment)))
      (with-temp-buffer
        (setq default-directory dir)
        (switch-to-buffer (current-buffer))
        (my/terminal)
        (let* ((terminal (window-buffer))
               (shell (get-buffer-process terminal)))
          (should (process-live-p shell))
          (my/terminal)
          (should-not (get-buffer-window terminal))
          (should (process-live-p shell))
          (my/terminal)
          (should (eq (window-buffer) terminal))
          (should (eq (get-buffer-process terminal) shell))
          (my/terminal)
          (kill-buffer terminal))))))

(kill-emacs (if (zerop (ert-stats-completed-unexpected (ert-run-tests-batch))) 0 1))
