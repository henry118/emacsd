;;; init-packages.el --- Package archives and use-package -*- lexical-binding: t; -*-

(require 'package)
(require 'use-package)

(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)

;; GNU and NonGNU ELPA packages are signed releases; MELPA's are unsigned snapshots.
(setq package-archive-priorities '(("gnu" . 2) ("nongnu" . 1)))

(setq use-package-always-ensure t)

(provide 'init-packages)
