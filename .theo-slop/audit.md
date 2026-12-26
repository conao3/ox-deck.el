# Stage 1 audit

The full exporter and all 22 Cort definitions cover 27 checks. Ten fresh
processes passed all 270 checks. See baseline.json for timing and dependency
revisions. Both findings require independent review before edits.

## D1  Repeated table column lookup

In ox-deck.el lines 273-279, ox-deck--table-cell asks for the cell address
after org-gfm-table-cell already reads it (ox-gfm.el line 165). Ordinary
non-group cells start with a space, so removing a leading pipe has no effect
there. Check for a leading pipe before the second lookup. The wrapper still
matters for column groups. Verify both ox-deck-test-column-groups and
ox-deck-test-content before accepting any change. No speedup is claimed.

## B1  Dash conversion depends on text boundaries

Export `"* Hello---\nHello---\n"` through org-export-string-as with backend
deckmd and default options. The heading keeps three ASCII hyphens while
the paragraph ends in U+2014. With two hyphens the paragraph ends in
U+2013 and the heading keeps both hyphens. Both positions should receive
the same special-string conversion. The patterns in ox-deck.el lines
209-224 consume a following non-hyphen. The heading text lacks that
character. Check end-of-string handling alongside disabled conversion
and literal separator lines in ox-deck-test-literal-hyphen-lines.

## Other checks

No unconditional passes, redundant wrappers, code-restating comments,
dead legacy paths or fixed sleeps found. The link predicates normalize
successful searches to true but preserve failed searches. The TOC check
also requires two links, so an empty list cannot pass. The two export
commands target different destinations. No victim processes or sleeps
require exclusions.
