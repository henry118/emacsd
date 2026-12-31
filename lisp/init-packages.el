;;; init-packages.el --- Package archives and use-package -*- lexical-binding: t; -*-

(require 'use-package)

;; GNU and NonGNU ELPA packages are signed releases; MELPA's are unsigned snapshots.
;; Loading package.el to change its defaults would slow down each start.
(setq package-archives '(("gnu" . "https://elpa.gnu.org/packages/")
                         ("nongnu" . "https://elpa.nongnu.org/nongnu/")
                         ("melpa" . "https://melpa.org/packages/"))
      package-archive-priorities '(("gnu" . 2) ("nongnu" . 1)))

;; The default loads package.el at each start, even if nothing is missing.
(defun my/ensure-package (name &rest args)
  "Install package NAME if it is missing."
  (unless (package-installed-p name)
    (apply #'use-package-ensure-elpa name args)))
(setopt use-package-always-ensure t
        use-package-ensure-function #'my/ensure-package)

(provide 'init-packages)
