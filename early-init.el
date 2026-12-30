;;; early-init.el --- Runs before the first frame -*- lexical-binding: t; -*-

(setq default-frame-alist '((tool-bar-lines . 0)
                            (vertical-scroll-bars . nil)
                            (ns-transparent-titlebar . t)))
(setq frame-title-format "%b")
