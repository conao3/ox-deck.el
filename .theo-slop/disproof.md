# Stage 2 independent review

Reviewed ff2904bda477a63ca8b7ac339d293dcc2584333f. One finding survived,
one was disproved and none required a veto.

## D1 - Disproved as duplicate logic

The address is read twice. In ox-gfm.el:165, org-gfm-table-cell uses
the column for padding and returns only the formatted string. Its left
border marks the start of each column group. In ox-deck.el:273-279,
ox-deck--table-cell needs the exported column to keep the row opener.
Org counts only exportable cells, so a group marker can precede column zero.

I traced the GFM return strings before Deck processed the first data row
of ox-deck-test-column-groups and repeated the export without the marker row.

| Input | Column 0 | Column 1 | Column 2 |
| --- | --- | --- | --- |
| Ordinary | `\| a \|` | ` b \|` | ` c \|` |
| Grouped | `\| a \|` | `\| b \|` | `\| c \|` |

Both exported as `| a | b | c |`. Removing the wrapper would leave
extra delimiters in grouped rows. A prefix guard could skip the lookup
for space-prefixed cells, but would still need it for every grouped cell
shown above. No measurement establishes a 1.5x improvement. The 10wh.md
benchmark concerns plain-text options and supplies no table evidence.

## B1 - Survived as an export bug

I ran `(org-export-string-as "* Hello---\nHello---\n" 'deckmd)` and
repeated it with two hyphens. The table gives the suffix after Hello.

| Input suffix | Heading | Paragraph | Expected in both |
| --- | --- | --- | --- |
| `---` | `---` | U+2014 | U+2014 |
| `--` | `--` | U+2013 | U+2013 |

Org documents both conversions under org-export-with-special-strings.
Org HTML uses the same restrictive patterns, but Deck registers its own
plain-text transcoder and disables subsequent Markdown conversions.
At ox-deck.el:209-224 the required following non-hyphen can match the
paragraph newline. The heading text ends immediately after the run.
An internal triple dash in a heading converted correctly.

Limit a fix to special-string handling at the end of plain text. With
`#+OPTIONS: -:nil`, both triple-dash suffixes stayed literal and the
standalone line became `\---`. Inline code `=Hello---=` also retained
its hyphens under default options. Preserve these cases and the separate
rules for slide boundaries, raw Markdown and thematic breaks.

## Verification and scope

All 27 Cort checks passed uninstrumented on Emacs 30.1 and Org 9.7.11
with the three dependency commits in baseline.json. This includes
ox-deck-test-content, ox-deck-test-column-groups, ox-deck-test-unicode-text
and ox-deck-test-literal-hyphen-lines. The suite lacks a heading ending
in a dash pair or triple with conversion enabled.

The dispatcher, buffer, file, region and publishing paths all use deckmd.
Keep the backend, options, public symbols and signatures in
api-surface.before.txt intact. No timeout or cancellation victim sleeps
were found. No CI change or actions.lock update is needed.
