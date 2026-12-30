;;; lueur-transient.el --- A transient interface for lueur  -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Théo Bori

;; Author: Théo Bori <theobori@disroot.org>
;; Maintainer: Théo Bori <theobori@disroot.org>
;; Keywords: tools
;; URL: https://github.com/theobori/lueur-transient
;; Version: 1.0.0
;; Package-Requires: ((emacs "30.1") (transient "0.12"))

;; This file is NOT part of GNU Emacs.

;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.
;;
;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;;
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; lueur-transient is an Emacs package providing a Transient interface for the lueur CLI.

;;; Code:

(require 'transient)
(require 'dired)
(require 'cl-lib)

(defgroup lueur-transient ()
  "Transient interface for lueur."
  :group 'tools
  :link '(url-link :tag "GitHub Repository" "https://github.com/theobori/lueur-transient"))

;;;; User options

(defcustom lueur-transient-executable-path (executable-find "lueur")
  "lueur executable path"
  :type 'string
  :group 'lueur-transient)

(defcustom lueur-transient-extra-arguments nil
  "lueur executable extra arguments."
  :type '(repeat string)
  :group 'lueur-transient)

(defcustom lueur-transient-stdout-buffer-name "lueur-transient-stdout"
  "lueur transient stdout buffer name."
  :type 'strings
  :group 'lueur-transient)

(defcustom lueur-transient-stderr-buffer-name "lueur-transient-stderr"
  "lueur transient stderr buffer name."
  :type 'strings
  :group 'lueur-transient)

(defconst lueur-transient--file-formats
  '("gophermap" "gph" "txt")
  "The available configuration languages for lueur.")

(defconst lueur-transient--reference-positions
  '("after-block" "after-all")
  "The available lueur sort iterators keywords.")

;;;; Functions and Emacs user commands

(transient-define-argument lueur-transient--argument-directory ()
  :description "Read inputs from a directory, it will recursively take each markdown files as separated inputs"
  :class 'transient-option
  :key "-di"
  :argument "--directory="
  :reader #'transient-read-directory)

(transient-define-argument lueur-transient--argument-domain ()
  :description "Gopher domain"
  :class 'transient-option
  :key "-do"
  :argument "--domain=")

(transient-define-argument lueur-transient--argument-fancy-header ()
  :description "Write fancy headers (with hashtags as prefix)"
  :key "-fh"
  :argument "--fancy-header")

(transient-define-argument lueur-transient--argument-file ()
  :description "Read input from a file"
  :class 'transient-option
  :key "-fi"
  :argument "--file="
  :reader #'transient-read-file)

(transient-define-argument lueur-transient--argument-file-format ()
  :description "Output file format"
  :class 'transient-option
  :key "-ff"
  :argument "--file-format="
  :reader #'lueur-transient--read-file-format)

(transient-define-argument lueur-transient--argument-output-directory ()
  :description "It specifies an output directory name when -directory-path is used"
  :class 'transient-option
  :key "-o"
  :argument "--output-directory="
  :reader #'transient-read-directory) ;; probably incorrect because its looking for a existent dir

(transient-define-argument lueur-transient--argument-path-prefix ()
  :description "Prefix applied to the reference paths"
  :key "-pp"
  :class 'transient-option
  :argument "--path-prefix=")

(transient-define-argument lueur-transient--argument-port ()
  :description "Gopher port"
  :class 'transient-option
  :key "-po"
  :argument "--port="
  :reader #'transient-read-number-N+)

(transient-define-argument lueur-transient--argument-reference-position ()
  :description "Used to control where the references are outputed"
  :class 'transient-option
  :key "-r"
  :argument "--reference-position="
  :reader #'lueur-transient--read-reference-position)

(transient-define-argument lueur-transient--argument-word-wrap-limit ()
  :description "Word wrap limit"
  :class 'transient-option
  :key "-w"
  :argument "--word-wrap-limit="
  :reader #'transient-read-number-N+)

;;;###autoload (autoload 'lueur-transient "lueur-transient" nil t)
(transient-define-prefix lueur-transient ()
  "Run lueur from region."
  :value '("--reference-position=after-block"
	   "--port=70"
	   "--file-format=gophermap"
	   "--word-wrap-limit=80")

  ["lueur options"
   (lueur-transient--argument-directory)
   (lueur-transient--argument-domain)
   (lueur-transient--argument-fancy-header)
   (lueur-transient--argument-file)
   (lueur-transient--argument-file-format)
   (lueur-transient--argument-output-directory)
   (lueur-transient--argument-path-prefix)
   (lueur-transient--argument-port)
   (lueur-transient--argument-reference-position)
   (lueur-transient--argument-word-wrap-limit)]
  ["Write the standard output"
   ("f" "To file" lueur-transient--to-file)
   ("b" "To temporary buffer" lueur-transient--to-temporary-buffer)
   ("s" "To active region" lueur-transient--to-region)])

(defun lueur-transient--read-choice (choices prompt initial-input history)
  "Ask user for a configuration language then return it."
  (completing-read (format-prompt prompt choices)
		   choices nil t initial-input history))

(defun lueur-transient--read-file-format (prompt initial-input history)
  "Ask user for the file-format command line flag then return it."
  (lueur-transient--read-choice lueur-transient--file-formats
				prompt initial-input history))

(defun lueur-transient--read-reference-position (prompt initial-input history)
  "Ask user for a configuration reference-position then return it."
  (lueur-transient--read-choice lueur-transient--reference-positions
				prompt initial-input history))

(cl-defun lueur-transient--exec (&key string-or-nil if-success arguments)
  "Execute a lueur command with given ARGUMENTS. STRING-OR-NIL is a
string or a nil value, it's wrote to the process stdin if it has string
type. IF-SUCCESS is an optional function called if non-nil and has
function type."
  (unless (stringp lueur-transient-executable-path)
    (user-error "Invalid lueur executable path"))
  (let* ((sentinel
	  (lambda (proc _)
	    (let* ((status (process-exit-status proc))
		   (buffer (process-buffer proc))
		   (stdout (with-current-buffer buffer
			     (buffer-string))))
	      (with-current-buffer buffer
		(kill-buffer))
	      (unless (equal status 0)
		(user-error "%s failed with status code %s" proc status))
	      (when (functionp if-success)
		(funcall if-success proc stdout)))))
	 (process (make-process
		   :name lueur-transient-executable-path
		   :buffer (generate-new-buffer "*lueur-transient exec*")
		   :command (append (list lueur-transient-executable-path)
				    arguments lueur-transient-extra-arguments)
		   :stderr lueur-transient-stderr-buffer-name
                   :connection-type 'pipe
		   :sentinel sentinel)))
    (when (stringp string-or-nil)
      (process-send-string process string-or-nil)
      (process-send-eof process))))

(cl-defun lueur-transient--exec-helper (&key if-success (arguments nil))
  "Helper function for `lueur-transient--exec'."
  (setq arguments (or arguments
		      (lueur-transient--arguments)))
  (let* ((source-type (lueur-transient--source-type arguments))
	 (string-or-nil (pcase source-type
			  ('region (lueur-transient--get-active-region-content))
			  ('directory nil)
			  ('file nil)
			  (_ (user-error "Illegal source-type.")))))
    (lueur-transient--exec
     :string-or-nil string-or-nil
     :if-success if-success
     :arguments arguments)))

(defun lueur-transient--get-active-region-content ()
  "Return the text of the active region, else nil."
  (when-let* ((_ (region-active-p))
              (beg (region-beginning))
              (end (region-end))
              (contents (buffer-substring-no-properties beg end))
              (_ (not (string-blank-p contents))))
    (string-trim contents)))

(defun lueur-transient--arguments ()
  "Returns the current transient arguments. Returns nil if this function is
not called from a Transient suffix."
  (flatten-list (and transient-current-command
		     (transient-args transient-current-command))))

(defun lueur-transient--source-type (arguments)
  (or
   (seq-some (lambda (elt)
	       (and (stringp elt)
		    (cond ((string-prefix-p "--file=" elt) 'file)
			  ((string-prefix-p "--directory=" elt) 'directory))))
	     arguments)
   (and (use-region-p) 'region)))

(defun lueur-transient--to-file (to-file)
  "Write the conversion result to a file."
  (interactive (list (read-file-name "Filename: ")))
  (lueur-transient--exec-helper
   :if-success (lambda (_ stdout)
		 (with-temp-file to-file
		   (insert stdout)))))

(defun lueur-transient--to-region ()
  "Write the conversion result the active region."
  (interactive)
  (lueur-transient--exec-helper
   :if-success (lambda (_ stdout)
		 (when-let* ((_ (use-region-p))
			     (beg (region-beginning))
			     (end (region-end)))
		   (delete-region beg end)
		   (insert stdout)))))

(defun lueur-transient--to-temporary-buffer ()
  "Write the conversion result a temporary buffer."
  (interactive)
  (lueur-transient--exec-helper
   :if-success (lambda (_ stdout)
		 (with-output-to-temp-buffer lueur-transient-stdout-buffer-name
		   (pop-to-buffer lueur-transient-stdout-buffer-name)
		   (insert stdout)))))

(provide 'lueur-transient)

;;; lueur-transient.el ends here
