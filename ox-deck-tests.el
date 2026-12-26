;;; ox-deck-tests.el --- Test definitions for ox-deck  -*- lexical-binding: t; -*-

;; Copyright (C) 2024  Naoya Yamashita

;; Author: Naoya Yamashita <conao3@gmail.com>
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

;; Test definitions for `ox-deck'.


;;; Code:

(require 'cort)
(require 'ox-deck)

(cort-deftest ox-deck-test-slide-boundaries
  '((:equal
     (org-export-string-as "* First\n* \n** Child\n* Last\n" 'deckmd)
     "# First\n\n---\n\n# \n\n\n## Child\n\n---\n\n# Last\n")))

(cort-deftest ox-deck-test-preamble
  '((:equal
     (org-export-string-as "Opening paragraph.\n\n* First slide\n" 'deckmd)
     "Opening paragraph.\n\n---\n\n# First slide\n")))

(cort-deftest ox-deck-test-frontmatter
  '((:equal
     (org-export-string-as
      "#+begin_export md\n---\n\ntitle: \"日本語: Deck\"\n---\n#+end_export\n\n* First\n* Second\n"
      'deckmd)
     "---\n\ntitle: \"日本語: Deck\"\n---\n\n# First\n\n---\n\n# Second\n")))

(cort-deftest ox-deck-test-preamble-raw-rules
  '((:equal
     (org-export-string-as
      (concat "#+OPTIONS: toc:t\n"
              "#+begin_export md\n---\n#+end_export\n\nOpening.\n\n"
              "#+begin_export md\n---\n#+end_export\n\n"
              "* Slide\n:PROPERTIES:\n:CUSTOM_ID: slide\n:END:\n")
      'deckmd)
     "- [Slide](#slide)\n\n---\n\nOpening.\n\n---\n\n---\n\n<a id=\"slide\"></a>\n\n# Slide\n")))

(cort-deftest ox-deck-test-preamble-after-frontmatter
  '((:equal
     (org-export-string-as
      "#+begin_export md\n---\ntitle: Demo\n---\n#+end_export\n\nOpening.\n\n* Slide\n"
      'deckmd)
     "---\ntitle: Demo\n---\n\nOpening.\n\n---\n\n# Slide\n")))

(cort-deftest ox-deck-test-local-heading-links
  '((:equal
     (let* ((output
             (org-export-string-as
              (concat "* First\n[[*Last][Forward]] and [[#child][Nested]].\n"
                      "** Child #\n:PROPERTIES:\n:CUSTOM_ID: child\n:END:\n"
                      "* Last\n[[First][Backward]].\n"
                      "* Unlinked\n")
              'deckmd))
            (forward (and (string-match "\\[Forward\\](#\\([^)]*\\))" output)
                          (match-string 1 output)))
            (backward (and (string-match "\\[Backward\\](#\\([^)]*\\))" output)
                           (match-string 1 output))))
       (list (and forward (string-search (format "<a id=\"%s\"></a>\n\n# Last" forward)
                                         output) t)
             (and backward (string-prefix-p
                            (format "<a id=\"%s\"></a>\n\n# First" backward)
                            output))
             (and (string-search "[Nested](#child)" output)
                  (string-search "<a id=\"child\"></a>\n\n## Child \\#" output) t)
             (string-suffix-p "\n---\n\n# Unlinked\n" output)))
     '(t t t t))))

(cort-deftest ox-deck-test-custom-id-without-local-link
  '((:equal
     (org-export-string-as
      "* Stable\n:PROPERTIES:\n:CUSTOM_ID: stable\n:END:\n"
      'deckmd)
     "<a id=\"stable\"></a>\n\n# Stable\n")))

(cort-deftest ox-deck-test-title-slide
  '((:equal
     (let ((document "#+TITLE: *日本語* #\n%s\nOpening.\n\n* Slide\n"))
       (mapcar (lambda (option)
                 (org-export-string-as (format document option) 'deckmd))
               '("#+OPTIONS: deck-title:t" "#+OPTIONS: deck-title:nil" "")))
     '("# **日本語** \\#\n\n---\n\nOpening.\n\n---\n\n# Slide\n"
       "Opening.\n\n---\n\n# Slide\n"
       "Opening.\n\n---\n\n# Slide\n"))
    (:equal
     (org-export-string-as "#+TITLE: Cover\n#+OPTIONS: deck-title:t\n" 'deckmd)
     "# Cover\n")
    (:equal
     (org-export-string-as "#+OPTIONS: deck-title:t\n* Slide\n" 'deckmd)
     "# Slide\n")))

(cort-deftest ox-deck-test-title-slide-link
  '((:equal
     (let ((output (org-export-string-as
                    "#+TITLE: [[*Slide][Jump]]\n#+OPTIONS: deck-title:t\n* Slide\n"
                    'deckmd)))
       (and (eq 0 (string-match "# \\[Jump\\](#\\([^)]*\\))" output))
            (string-suffix-p
             (format "\n---\n\n<a id=\"%s\"></a>\n\n# Slide\n"
                     (match-string 1 output))
             output)))
     t)))

(cort-deftest ox-deck-test-title-slide-with-frontmatter-and-toc
  '((:equal
     (org-export-string-as
      (concat "#+TITLE: Cover\n#+OPTIONS: deck-title:t toc:t\n"
              "#+begin_export md\n---\ntitle: Metadata\n---\n#+end_export\n\n"
              "* Slide\n:PROPERTIES:\n:CUSTOM_ID: slide\n:END:\n")
      'deckmd)
     "---\ntitle: Metadata\n---\n\n# Cover\n\n---\n\n- [Slide](#slide)\n\n---\n\n<a id=\"slide\"></a>\n\n# Slide\n")))

(cort-deftest ox-deck-test-toc-links
  '((:equal
     (let* ((output
             (org-export-string-as
              "#+OPTIONS: toc:t\n#+begin_export md\n---\ntitle: Demo\n---\n#+end_export\n\n* First\n** Child\n"
              'deckmd))
            (start 0)
            links)
       (while (string-match "](#\\([^)]*\\))" output start)
         (push (match-string 1 output) links)
         (setq start (match-end 0)))
       (list (string-prefix-p "---\ntitle: Demo\n---\n\n- [First]" output)
             (length links)
             (seq-every-p
              (lambda (id)
                (string-search (format "<a id=\"%s\"></a>" id) output))
              links)))
     '(t 2 t))))

(cort-deftest ox-deck-test-fences-and-thematic-break
  '((:equal
     (org-export-string-as
      "* Code: \"日本語\", =a``b=, `literal`\n\n#+begin_src text\n---\n```\nliteral\n#+end_src\n\n-----\n"
      'deckmd)
     "# Code: \"日本語\", ```a``b```, \\`literal\\`\n\n````text\n---\n```\nliteral\n````\n\n***\n")))

(cort-deftest ox-deck-test-content
  '((:equal
     (let ((output
            (org-export-string-as
             "* Content\n- parent\n  - child\n\n[[file:sample.png]]\n\n| Name | Value |\n|------+-------|\n| 雪 | 42 |\n\n| x | 1 |\n| y | 2 |\n"
             'deckmd)))
       (mapcar (lambda (pattern) (and (string-match-p pattern output) t))
               '("^- +parent\n +-[ \t]+child$"
                 "^!\\[img\\](sample\\.png)$"
                 "^| Name +| Value +|\n|[- ]+|[- ]+|\n| 雪 +| 42 +|$"
                 "^| +| +|\n| --- | --- |\n| x +| 1 +|\n| y +| 2 +|$")))
     '(t t t t))))

(cort-deftest ox-deck-test-heading-hashes
  '((:equal
     (org-export-string-as
      "* C# demo #\n** ###\nKeep this #\n\n#+begin_example\n# code #\n#+end_example\n"
      'deckmd)
     "# C# demo \\#\n\n\n## \\###\n\nKeep this #\n\n```\n# code #\n```\n")))

(cort-deftest ox-deck-test-ruled-table
  '((:equal
     (org-export-string-as
      "* Table\n|----+---|\n| Name | V |\n|------+---|\n| x | 1 |\n\n|----|\n"
      'deckmd)
     "# Table\n\n| Name | V |\n|---- |--- |\n| x    | 1 |\n")))

(cort-deftest ox-deck-test-unicode-text
  '((:equal
     (org-export-string-as
      "#+OPTIONS: ':t\n* A --- b...\n1--2 \"q\" co\\-op \\alpha \\ast \\lt\n\n---\n"
      'deckmd)
     "# A \u2014 b\u2026\n\n1\u20132 \u201cq\u201d co\u00adop \u03b1 \\* \\<\n\n\u2014\n")
    (:equal
     (let ((output (org-export-string-as
                    "* A\n<2024-01-01 Mon>--<2024-01-02 Tue>\n" 'deckmd)))
       (list (and (string-search "\\<2024-01-01 Mon\\>\u2013\\<2024-01-02 Tue\\>" output) t)
             (string-search "&" output)))
     '(t nil))
    (:equal
     (org-export-string-as "* T\n| a \\vert b | c |\n|---+---|\n| d | e |\n" 'deckmd)
     "# T\n\n| a \\| b | c |\n|------ |--- |\n| d      | e |\n")))

(cort-deftest ox-deck-test-trailing-dashes
  '((:equal
     (mapcar (lambda (document) (org-export-string-as document 'deckmd))
             '("* A---\nA---\n" "* A--\nA--\n" "* A----\nA----\n"
               "* A\na---*b* c--/d/\n"
               "* A =b---=\n" "#+OPTIONS: -:nil\n* A---\nA--\n"))
     '("# A\u2014\n\nA\u2014\n" "# A\u2013\n\nA\u2013\n" "# A-\u2014\n\nA-\u2014\n"
       "# A\n\na\u2014**b** c\u2013*d*\n"
       "# A `b---`\n" "# A---\n\nA--\n"))))

(cort-deftest ox-deck-test-literal-hyphen-lines
  '((:equal
     (org-export-string-as "#+OPTIONS: -:nil\n* A\n---\n\na---b\n" 'deckmd)
     "# A\n\n\\---\n\na---b\n")
    (:equal
     (org-export-string-as "#+OPTIONS: -:nil \\n:t\n* A\nfoo\n--\nbar\n" 'deckmd)
     "# A\n\nfoo  \n\\--  \nbar\n")))

(cort-deftest ox-deck-test-column-groups
  '((:equal
     (org-export-string-as
      "* T\n| / | <> | < |\n| a | b | c |\n|---+---+---|\n| d | e | f |\n"
      'deckmd)
     "# T\n\n| a | b | c |\n|--- |--- |--- |\n| d | e | f |\n")))

(cort-deftest ox-deck-test-file-destinations
  '((:equal
     (org-export-string-as
      (concat "* A\n#+CAPTION: say \"hi\"\n[[file:a b.png]]\n\n[[file:a(1.png]]\n\n"
              "[[file:a.png]]\n\n[[file:a b.txt][x]] [[https://e.com/a_(b)][y]]\n")
      'deckmd)
     "# A\n\n![img](<a b.png> \"say \\\"hi\\\"\")\n\n![img](<a(1.png>)\n\n![img](a.png)\n\n[x](<a b.txt>) [y](https://e.com/a_(b))\n")))

(cort-deftest ox-deck-test-export-entry-points
  '((:equal
     (let ((directory (make-temp-file "ox-deck-test-" t))
           (org-export-show-temporary-export-buffer nil)
           export-buffer)
       (unwind-protect
           (with-temp-buffer
             (org-mode)
             (setq default-directory (file-name-as-directory directory)
                   buffer-file-name (expand-file-name "slides.org" directory)
                   buffer-file-coding-system 'utf-8-unix)
             (insert "* 日本語\n** Subtitle\n")
             (setq export-buffer (org-deck-export-as-markdown))
             (let* ((output (org-deck-export-to-markdown))
                    (initial (with-temp-buffer
                               (insert-file-contents output)
                               (buffer-string)))
                    (initial-buffer (with-current-buffer export-buffer
                                      (buffer-string))))
               (erase-buffer)
               (list initial initial-buffer
                     (eq export-buffer (org-deck-export-as-markdown))
                     (with-current-buffer export-buffer (buffer-string))
                     (progn
                       (org-deck-export-to-markdown)
                       (file-attribute-size (file-attributes output))))))
         (when (buffer-live-p export-buffer) (kill-buffer export-buffer))
         (delete-directory directory t)))
     '("# 日本語\n\n\n## Subtitle\n" "# 日本語\n\n\n## Subtitle\n" t "" 0))))

(cort-deftest ox-deck-test-subtree
  '((:equal
     (with-temp-buffer
       (org-mode)
       (insert "* Outer\n** First\n*** Child\n** Second\n* Later\n")
       (goto-char (point-min))
       (org-export-as 'deckmd t))
     "# First\n\n\n## Child\n\n---\n\n# Second\n")))

(cort-deftest ox-deck-test-reregister-backend
  '((:equal
     (progn
       (load "ox-deck" nil t)
       (list (seq-count (lambda (backend)
                          (eq (org-export-backend-name backend) 'deckmd))
                        org-export-registered-backends)
             (mapcar #'car
                     (nth 2 (org-export-backend-menu
                             (org-export-get-backend 'deckmd))))))
     '(1 (?D ?d ?o)))))

;;; ox-deck-tests.el ends here
