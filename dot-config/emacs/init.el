;; init.el for Emacs 30.2  -*- lexical-binding: t; -*-

;; Open only *scratch* buffer, no startup screen.
;; Only set `initial-buffer-choice' when Emacs is started without a
;; file argument; otherwise the *scratch* buffer would be displayed
;; in a second window next to the file.
(setq inhibit-startup-screen t)
(setq initial-buffer-choice 'nil)

;; Other global settings
(global-visual-line-mode 1)
(column-number-mode 1)
(fido-vertical-mode 1)
(setq require-final-newline t)
(add-hook 'before-save-hook #'delete-trailing-whitespace)

;; -------------------------
;; Custom-file
;; -------------------------
(setq custom-file (expand-file-name "custom.el" user-emacs-directory))
(load custom-file 'noerror)

;; -------------------------
;; Autosave directory
;; -------------------------
(setq auto-save-file-name-transforms
      `((".*" ,(expand-file-name "autosave/" user-emacs-directory) t)))
(make-directory (expand-file-name "autosave/" user-emacs-directory) t)

;; -------------------------
;; Backups (*~)  directory
;; -------------------------
;; Create the backup directory if it doesn't exist
(setq backup-directory-alist
      `((".*" . ,(expand-file-name "backup/" user-emacs-directory))))
(make-directory (expand-file-name "backup/" user-emacs-directory) t)

;; -------------------------
;; Disable tool bar
;; -------------------------
(when (fboundp 'tool-bar-mode)
  (tool-bar-mode -1))

;; -------------------------
;; Package management
;; -------------------------
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(unless package--initialized
  (package-initialize))

(unless package-archive-contents
  (package-refresh-contents))

;; -------------------------
;; Themes
;; -------------------------
(use-package nord-theme
  :ensure t
  :config
  (load-theme 'nord t)
  (set-face-background 'default "#000000"))

;; Set default font to FiraCode Nerd Font
(set-face-attribute 'default nil :family "FiraCode Nerd Font" :height 120)

;; Seamless window/pane movement with Alt + arrow keys across Emacs and tmux
(defun my/tmux-navigate (dir tmux-flag)
  "Move to Emacs window in DIR, or switch tmux pane using TMUX-FLAG at the edge."
  (condition-case nil
      (funcall (intern (format "windmove-%s" dir)))
    (error
     (when (getenv "TMUX")
       (call-process "tmux" nil nil nil "select-pane" tmux-flag)))))

(global-set-key (kbd "M-<left>")  (lambda () (interactive) (my/tmux-navigate "left" "-L")))
(global-set-key (kbd "M-<right>") (lambda () (interactive) (my/tmux-navigate "right" "-R")))
(global-set-key (kbd "M-<up>")    (lambda () (interactive) (my/tmux-navigate "up" "-U")))
(global-set-key (kbd "M-<down>")  (lambda () (interactive) (my/tmux-navigate "down" "-D")))


;; Enable mouse window resizing (vertical and horizontal)
(when (fboundp 'window-divider-mode)
  (window-divider-mode 1)
  (setq window-divider-default-right-width 4)
  (setq window-divider-default-bottom-width 4))

(setq window-resize-pixelwise t)
(setq frame-resize-pixelwise t)

;; -------------------------
;; Mouse friendliness
;; -------------------------
;; Emacs 31's terminal driver picks up xterm mouse tracking, so clicks,
;; drags, and wheel events all work in gnome-terminal.  The settings
;; below cover wheel scrolling and GUI-frame extras (pixel scrolling,
;; context menus); the GUI-only bits are harmless no-ops in a terminal.

;; Smoother, terminal-friendly wheel scrolling
(setq mouse-wheel-scroll-amount '(2 ((shift) . 4)))
(setq mouse-wheel-progressive-speed nil)
;; Pixel-precise scrolling on GUI frames (no-op in a terminal)
(pixel-scroll-precision-mode 1)

;; Enable xterm mouse tracking on terminal frames.  Emacs only enables
;; `xterm-mouse-mode' automatically for terminals on an explicit
;; allowlist (VTE/gnome-terminal, kitty, WezTerm, alacritty, ...), and
;; tmux/screen are deliberately not on it (bug#74833) -- inside tmux,
;; `terminal-init-screen' also skips the terminal-type query entirely.
;; tmux forwards the mouse escape sequences (with `mouse on'), so turn
;; the mode on explicitly for terminal frames; GUI frames are unaffected.
(unless (display-graphic-p)
  (xterm-mouse-mode 1))
  (setq interprogram-cut-function
	(lambda (text &optional _push)
	  (let ((proc (make-process
		       :name "wl-copy"
		       :command '("wl-copy" "-n")
		       :connection-type 'pipe
		       :noquery t)))
	    (process-send-string proc text)
	    (process-send-eof proc))))

  (setq interprogram-paste-function
	(lambda ()
	  (let ((text (shell-command-to-string "wl-paste -n 2>/dev/null")))
	    (unless (string-empty-p text) text))))

;; Right-click context menu on GUI frames
(when (fboundp 'context-menu-mode)
  (context-menu-mode 1))

;; Ctrl+wheel zooms text in and out (useful inside vterm too)
(global-set-key [C-mouse-4] (lambda () (interactive) (text-scale-adjust 1)))
(global-set-key [C-mouse-5] (lambda () (interactive) (text-scale-adjust -1)))

;; Make URLs in ordinary buffers clickable (middle-click / Ctrl+click
;; opens them; works in GUI frames and in eshell/vterm)
(dolist (hook '(text-mode prog-mode eshell-mode shell-mode))
  (add-hook hook #'goto-address-mode))

;; vterm package
(use-package vterm
  :ensure t
  :hook (vterm-mode . goto-address-mode)
  :config
  (define-key vterm-mode-map [remap undo] #'vterm-send-C-z)
  (define-key vterm-mode-map (kbd "C-S-v") #'vterm-yank))

(use-package markdown-mode
  :ensure t)

(use-package markdown-mermaid
  :ensure t)

(use-package go-mode
  :ensure t)

;; FiraCode ligature support (concise)
(use-package ligature
  :ensure t
  :config
  (ligature-set-ligatures 't '("www" "==" "===" "!=" "!=="
                               "->" "=>" "<-" "<=" ">=" "&&" "||"
                               "++" "--" "**" "/*" "*/" "//" ";;"
                               "<<" ">>" "<<<" ">>>"))
  (global-ligature-mode t))

(use-package yaml-mode
  :ensure t
  :mode "\\.ya?ml\\'"
  :config
  (setq yaml-indent-offset 2))

;; Tmux zooming

(defvar my/window-zoom--last-config nil
  "Stores the window configuration before zooming.")

(defun my/window-zoom-toggle ()
  "Toggle zoom of the current window like tmux pane zoom."
  (interactive)
  (if (and my/window-zoom--last-config (window-configuration-p my/window-zoom--last-config))
      (progn
        (let ((config my/window-zoom--last-config))
          (setq my/window-zoom--last-config nil)
          (set-window-configuration config)))
    (setq my/window-zoom--last-config (current-window-configuration))
    (delete-other-windows)))

(global-set-key (kbd "C-c z") #'my/window-zoom-toggle)
