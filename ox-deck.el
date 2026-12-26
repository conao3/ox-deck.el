;;; ox-deck.el --- Export markdown for deck from org-mode document  -*- lexical-binding: t; -*-

;; Copyright (C) 2024  Naoya Yamashita

;; Author: Naoya Yamashita <conao3@gmail.com>
;; Version: 0.0.1
;; Keywords: convenience
;; Package-Requires: ((emacs "30.1") (org "9.0") (ox-gfm "0.1"))
;; URL: https://github.com/conao3/ox-deck.el

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; Export markdown for deck from org-mode document.


;;; Code:

(require 'ox-gfm)
(eval-when-compile (require 'rx))

(defgroup ox-deck nil
  "Export markdown for deck from `org-mode' document.
deck: https://github.com/k1LoW/deck"
  :group 'convenience
  :link '(url-link :tag "Github" "https://github.com/conao3/ox-deck.el"))

(org-export-define-derived-backend 'deckmd 'gfm
  :menu-entry
  '(?d "Export to Deck Flavored Markdown"
       ((?D "To temporary buffer"
            (lambda (a s v b) (org-deck-export-as-markdown a s v b)))
        (?d "To file" (lambda (a s v b) (org-deck-export-to-markdown a s v b)))
        (?o "To file and open"
            (lambda (a s v b)
              (if a (org-deck-export-to-markdown t s v b)
                (org-open-file (org-deck-export-to-markdown nil s v b)))))))
  :options-alist '((:with-toc nil "toc" nil)
                   (:deck-title-slide nil "deck-title" nil)
                   (:deck-fuzzy-targets nil nil nil))
  :translate-alist
  '((code . ox-deck--verbatim)
    (entity . ox-deck--entity)
    (example-block . ox-deck--code-block)
    (headline . org-deck-headline)
    (horizontal-rule . ox-deck--horizontal-rule)
    (inner-template . ox-deck--inner-template)
    (link . ox-deck--link)
    (plain-text . ox-deck--plain-text)
    (src-block . ox-deck--code-block)
    (table . ox-deck--table)
    (table-cell . ox-deck--table-cell)
    (timestamp . ox-deck--timestamp)
    (verbatim . ox-deck--verbatim))
  :filters-alist '((:filter-parse-tree . ox-deck--trim-table-rules)
                   (:filter-final-output . ox-deck--final-newline)))


;;; Transform functions

(defun org-deck-headline (headline contents info)
  "Transcode HEADLINE and CONTENTS using export options in INFO."
  (let* ((slidep (= 1 (org-export-get-relative-level headline info)))
         (headline-info
          (if slidep
              (org-combine-plists info '(:md-headline-style atx :md-toplevel-hlevel 1))
            info))
         (output (org-md-headline headline contents headline-info)))
    (when slidep
      (plist-put info :internal-references
                 (plist-get headline-info :internal-references)))
    (when output
      (when (and (string-prefix-p "\n" output)
                 (not (string-prefix-p "\n<a id=\"" output))
                 (or (org-element-property :CUSTOM_ID headline)
                     (gethash headline (ox-deck--fuzzy-targets info))))
        (setq output
              (concat "\n<a id=\""
                      (or (org-element-property :CUSTOM_ID headline)
                          (org-export-get-reference headline info))
                      "\"></a>\n" output)))
      (setq output (ox-deck--escape-heading-hashes output))
      (if slidep
          (concat "---\n\n" (string-remove-prefix "\n" output))
        output))))

(defun ox-deck--fuzzy-targets (info)
  "Return the table of headings targeted by fuzzy links in INFO."
  (or (plist-get info :deck-fuzzy-targets)
      (let ((targets (make-hash-table :test #'eq)))
        (org-element-map
            (list (plist-get info :parse-tree)
                  (and (plist-get info :deck-title-slide) (plist-get info :title)))
            'link
          (lambda (link)
            (when (equal (org-element-property :type link) "fuzzy")
              (let ((target
                     (condition-case nil
                         (org-export-resolve-fuzzy-link link info)
                       (org-link-broken nil))))
                (when (eq (org-element-type target) 'headline)
                  (puthash target t targets)))))
          info)
        (plist-put info :deck-fuzzy-targets targets)
        targets)))

(defun ox-deck--escape-heading-hashes (output)
  "Protect literal trailing hashes in the ATX heading in OUTPUT."
  (if (string-match
       (rx string-start "\n" (? "<a id=\"" (+ nonl) "\"></a>\n\n")
           (+ "#") (+ blank) (? (* nonl) blank)
           (group (+ "#")) (* blank) "\n\n")
       output)
      (replace-match (concat "\\" (match-string 1 output)) t t output 1)
    output))

(defun ox-deck--first-preamble-element (section info)
  "Return the first nonempty export of an element in SECTION with INFO."
  (catch 'exported
    (dolist (element (org-element-contents section))
      (let ((text (string-trim-left (or (org-export-data element info) ""))))
        (unless (string-empty-p text)
          (throw 'exported text))))))

(defun ox-deck--title-slide (info)
  "Return the optional title slide from INFO, or nil."
  (when (plist-get info :deck-title-slide)
    (let ((title (string-trim
                  (or (org-export-data (plist-get info :title) info) ""))))
      (unless (string-empty-p title)
        (string-trim
         (ox-deck--escape-heading-hashes
          (concat "\n# " (replace-regexp-in-string "[ \t]*\n[ \t]*" " " title)
                  "\n\n")))))))

(defun ox-deck--inner-template (contents info)
  "Format slide CONTENTS and apply the GFM options in INFO."
  (let* ((body (string-trim-left contents))
         (section (car (org-element-contents (plist-get info :parse-tree))))
         (preamble (and (eq (org-element-type section) 'section)
                        (string-trim-left (or (org-export-data section info) ""))))
         (first (and preamble (string-prefix-p "---\n" preamble)
                     (ox-deck--first-preamble-element section info)))
         (frontmatter-end
          (and first (string-prefix-p "---\n" first)
               (string-match "^---$" first 4)
               (let* ((end (match-end 0))
                      (frontmatter (substring first 0 end)))
                 (and (string-prefix-p frontmatter preamble)
                      (string-prefix-p frontmatter body)
                      end))))
         (slide-body (if frontmatter-end
                         (string-trim-left (substring body frontmatter-end))
                       body))
         (preamble-text (if frontmatter-end
                            (substring preamble frontmatter-end)
                          preamble))
         (slides (org-gfm-inner-template
                  (if (or (org-string-nw-p preamble-text) (plist-get info :with-toc))
                      slide-body
                    (string-remove-prefix "---\n\n" slide-body))
                  info))
         (title-slide (ox-deck--title-slide info)))
    (concat (and frontmatter-end (concat (substring body 0 frontmatter-end) "\n\n"))
            title-slide
            (and title-slide (not (string-empty-p slides)) "\n\n---\n\n")
            slides)))

(defun ox-deck--horizontal-rule (_rule _contents _info)
  "Render a thematic break within a slide."
  "***")

(defun ox-deck--trim-table-rules (tree _backend info)
  "Remove leading table rules from TREE before GFM export with INFO."
  (org-element-map tree 'table
    (lambda (table)
      (let ((row (car (org-element-contents table))))
        (while (eq (org-element-property :type row) 'rule)
          (org-element-extract-element row)
          (setq row (car (org-element-contents table))))))
    info)
  tree)

(defun ox-deck--table (table contents info)
  "Transcode TABLE and CONTENTS using export options in INFO."
  (let ((rows (org-element-map table 'table-row #'identity info)))
    (when rows
      (let ((output (org-gfm-table table contents info)))
        (if (and (cdr rows)
                 (not (eq (org-element-property :type (cadr rows)) 'rule)))
            (let ((columns (cdr (org-export-table-dimensions table info))))
              (concat "|" (apply #'concat (make-list columns "     |")) "\n"
                      "|" (apply #'concat (make-list columns " --- |")) "\n"
                      output))
          output)))))

(defconst ox-deck--special-strings
  '(("\\\\-" . "\u00ad")
    ("---\\([^-]\\|\\'\\)" . "\u2014\\1")
    ("--\\([^-]\\|\\'\\)" . "\u2013\\1")
    ("\\.\\.\\." . "\u2026"))
  "Alist of Org special string regexps and their Unicode replacements.
Deck shows HTML character references as literal text.")

(defun ox-deck--plain-text (text info)
  "Transcode TEXT using export options in INFO."
  (let ((output text))
    (when (plist-get info :with-smart-quotes)
      (setq output (org-export-activate-smart-quotes output :utf-8 info text)))
    (when (plist-get info :with-special-strings)
      (pcase-dolist (`(,regexp . ,replacement) ox-deck--special-strings)
        (setq output (replace-regexp-in-string regexp replacement output t))))
    ;; A line of literal hyphens is a slide separator or a heading underline.
    (replace-regexp-in-string
     "^[ \t]*\\(-\\)-+[ \t]*$" "\\\\-"
     (org-md-plain-text
      output
      (org-combine-plists
       info '(:with-smart-quotes nil :with-special-strings nil)))
     t nil 1)))

(defun ox-deck--entity (entity _contents _info)
  "Transcode ENTITY to Unicode, escaping Markdown punctuation."
  (replace-regexp-in-string "[!-/:-@[-`{-~]" "\\\\\\&"
                            (org-element-property :utf-8 entity)))

(defun ox-deck--timestamp (timestamp contents info)
  "Transcode TIMESTAMP and CONTENTS using export options in INFO."
  (let ((output (org-html-timestamp timestamp contents info)))
    (pcase-dolist (`(,regexp . ,replacement)
                   '(("&lt;" . "\\<") ("&gt;" . "\\>")
                     ("&#x2013;\\|&ndash;" . "\u2013")))
      (setq output (replace-regexp-in-string regexp replacement output t t)))
    output))

(defun ox-deck--link (link description info)
  "Transcode LINK with DESCRIPTION using export options in INFO.
Enclose file destinations with spaces or parentheses in angle brackets."
  (let* ((output (org-md-link link description info))
         (imagep (org-export-inline-image-p link org-html-inline-image-rules))
         (caption (and imagep
                       (org-string-nw-p
                        (org-export-data
                         (org-export-get-caption
                          (org-element-parent-element link))
                         info))))
         (prefix (if imagep "![img](" (format "[%s](" description)))
         (suffix (if caption (format " \"%s\")" caption) ")")))
    (if (and (or imagep description)
             (equal (org-element-property :type link) "file")
             (string-prefix-p prefix output)
             (string-suffix-p suffix output))
        (let ((path (substring output (length prefix) (- (length suffix)))))
          (concat prefix
                  (if (string-match-p "[ \t()]" path) (format "<%s>" path) path)
                  (if caption
                      (format " \"%s\")" (string-replace "\"" "\\\"" caption))
                    ")")))
      output)))

(defun ox-deck--table-cell (cell contents info)
  "Transcode table CELL and CONTENTS using export options in INFO.
Only the first exported column opens the row with a delimiter."
  (let ((output (org-gfm-table-cell cell contents info)))
    (if (zerop (cdr (org-export-table-cell-address cell info)))
        output
      (string-remove-prefix "|" output))))

(defun ox-deck--backticks (text minimum)
  "Return a backtick run longer than any in TEXT, with length at least MINIMUM."
  (let ((position 0)
        (width minimum))
    (while (string-match "`+" text position)
      (setq position (match-end 0)
            width (max width (1+ (- position (match-beginning 0))))))
    (make-string width ?`)))

(defun ox-deck--code-block (block _contents info)
  "Transcode source or example BLOCK using export options in INFO."
  (let* ((code (org-export-format-code-default block info))
         (fence (ox-deck--backticks code 3)))
    (concat fence (org-element-property :language block) "\n"
            code fence)))

(defun ox-deck--verbatim (object _contents _info)
  "Transcode an inline code or verbatim OBJECT."
  (let* ((value (org-element-property :value object))
         (fence (ox-deck--backticks value 1))
         (padding (if (or (string-prefix-p "`" value)
                          (string-suffix-p "`" value)
                          (and (string-prefix-p " " value)
                               (string-suffix-p " " value)
                               (string-match-p "[^ ]" value)))
                      " " "")))
    (concat fence padding value padding fence)))

(defun ox-deck--final-newline (output _backend _info)
  "Ensure nonempty OUTPUT has a final newline in buffers and files."
  (if (or (string-empty-p output) (string-suffix-p "\n" output))
      output
    (concat output "\n")))


;;; Frontend

;;;###autoload
(defun org-deck-export-as-markdown (&optional async subtreep visible-only body-only)
  "Export current buffer to a Deck Flavored Markdown buffer.

If narrowing is active in the current buffer, only export its
narrowed part.

If a region is active, export that region.

A non-nil optional argument ASYNC means the process should happen
asynchronously.  The resulting buffer should be accessible
through the `org-export-stack' interface.

When optional argument SUBTREEP is non-nil, export the sub-tree
at point, extracting information from the headline properties
first.

When optional argument VISIBLE-ONLY is non-nil, don't export
contents of hidden elements.

When optional argument BODY-ONLY is non-nil, export only the body.

Export is done in a buffer named \"*Org DeckMD Export*\", which will
be displayed when `org-export-show-temporary-export-buffer' is
non-nil."
  (interactive)
  (org-export-to-buffer 'deckmd "*Org DeckMD Export*"
    async subtreep visible-only body-only nil #'text-mode))

;;;###autoload
(defun org-deck-convert-region-to-md ()
  "Assume `org-mode' syntax, and convert it to Deck Flavored Markdown.
This can be used in any buffer.  For example, you can write an
itemized list in `org-mode' syntax in a Markdown buffer and use
this command to convert it."
  (interactive)
  (org-export-replace-region-by 'deckmd))

;;;###autoload
(defun org-deck-export-to-markdown (&optional async subtreep visible-only body-only)
  "Export current buffer to a Deck Flavored Markdown file.

If narrowing is active in the current buffer, only export its
narrowed part.

If a region is active, export that region.

A non-nil optional argument ASYNC means the process should happen
asynchronously.  The resulting file should be accessible through
the `org-export-stack' interface.

When optional argument SUBTREEP is non-nil, export the sub-tree
at point, extracting information from the headline properties
first.

When optional argument VISIBLE-ONLY is non-nil, don't export
contents of hidden elements.

When optional argument BODY-ONLY is non-nil, export only the body.

Return output file's name."
  (interactive)
  (let ((outfile (org-export-output-file-name ".md" subtreep)))
    (org-export-to-file 'deckmd outfile async subtreep visible-only body-only)))

;;;###autoload
(defun org-deck-publish-to-markdown (plist filename pub-dir)
  "Publish an org file to Markdown.
FILENAME is the filename of the Org file to be published.  PLIST
is the property list for the given project.  PUB-DIR is the
publishing directory.
Return output file name."
  (org-publish-org-to 'deckmd filename ".md" plist pub-dir))

(provide 'ox-deck)

;;; ox-deck.el ends here
