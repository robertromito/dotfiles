;; init.el for Emacs 30.2  -*- lexical-binding: t; -*-

;; Open only *scratch* buffer, no startup screen
(setq inhibit-startup-screen t)
(setq inhibit-startup-message t)
(setq initial-buffer-choice t)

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

;; Enable window movement with Alt + arrow keys
(windmove-default-keybindings 'meta)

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

;; -------------------------
;; System clipboard bridge (wl-clipboard)
;; -------------------------
;; Terminal Emacs only has its internal kill ring and never touches the
;; Wayland clipboard.  When wl-clipboard is installed, bridge the two:
;;   - M-w (kill-ring-save) and C-w (kill-region) also copy to the
;;     system clipboard
;;   - my/wl-yank inserts from the system clipboard
;;   - middle-click yanks from the system clipboard in terminal frames
;; Everything uses the Wayland clipboard (CLIPBOARD); PRIMARY is never
;; updated from Emacs.
(setq x-select-enable-primary nil)

(when (executable-find "wl-copy")
  (defun my/wl-copy-region (beg end)
    "Copy the region to the Wayland system clipboard."
    (interactive "r")
    (let ((status (call-process-region beg end "wl-copy" nil nil nil)))
      (unless (eq status 0)
        (message "wl-copy exited with status %s; clipboard NOT updated" status))))

  (defun my/wl-yank ()
    "Insert the contents of the Wayland system clipboard at point."
    (interactive)
    (when (and last-input-event (mouse-event-p last-input-event))
      (mouse-set-point last-input-event))
    (let ((text (shell-command-to-string "wl-paste")))
      (if (string-empty-p text)
          (message "System clipboard is empty")
        (insert text))))

  ;; Keep the system clipboard in sync with interactive copy/kill.
  ;;
  ;; CUA mode's C-c / C-x run `cua-copy-region' / `cua-cut-region',
  ;; which internally call `copy-region-as-kill' / `kill-region'
  ;; directly (never `kill-ring-save').  Advise those two CUA commands
  ;; with :before so the region is still active when we read it (CUA
  ;; may deactivate it afterwards).  They only ever run as commands, so
  ;; no interactivity check is needed -- `called-interactively-p' is
  ;; documented as unreliable when the calling code is itself advised.
  (dolist (fn '(cua-copy-region cua-cut-region))
    (advice-add fn :before
                (lambda (&rest _)
                  (when (use-region-p)
                    (my/wl-copy-region (region-beginning) (region-end))))))

  ;; Non-CUA interactive copies (M-w -> kill-ring-save, C-w ->
  ;; kill-region) go through the low-level functions.  Detect
  ;; interactivity with `this-command' instead of
  ;; called-interactively-p, and skip when a CUA command is driving the
  ;; copy (it already synced via the advice above, avoiding a double
  ;; wl-copy).
  (dolist (fn '(kill-ring-save kill-region copy-region-as-kill))
    (advice-add fn :after
                (lambda (beg end &optional _restrict)
                  (unless (memq this-command '(cua-copy-region cua-cut-region))
                    (my/wl-copy-region beg end)))))

  ;; Middle-click pastes from the system clipboard (terminal and GUI
  ;; frames alike), never from PRIMARY
  (define-key global-map [mouse-2] #'my/wl-yank))

;; vterm package
(use-package vterm
  :ensure t
  :hook (vterm-mode . goto-address-mode)
  :config
  (define-key vterm-mode-map [remap undo] #'verterm-send-C-z)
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
