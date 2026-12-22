# KIT-CLASS: MIXED — self-test harness, the comment cut read against a CommonMark reader. See process/EXTRACTION.md.
# =============================================================================
# scripts/test/cases/comment-cut-oracle.sh — sourced by scripts/test/run.sh, never run on its own.
#
# THE COMMENT CUT AGAINST AN ORACLE. Every reader of a card reads it through _qav_cut_comments
# (lib/qa-gate.sh), which drops what a CommonMark reader hides in an HTML comment and keeps the rest. The
# rule it must hold is one-sided: the cut never hides a line a reader sees. A cut that keeps a line the
# reader hides is fail-safe (the gate reads more than the board shows); one that drops a line the reader
# shows is not, because a row the gate never reads is a row it never refuses.
#
# The documents below were generated, not written: Markdown around comments, HTML-start lines, list
# items, quotes, fences and indented code, each content line carrying a marker word (mkNNz), rendered by
# a CommonMark reader (markdown-it, its commonmark preset) and read as a browser reads the comments. Each
# is one row: the document, then the cut this library made of it when the row was recorded, which the
# case compares byte for byte. A row is
#   @@doc <id> agree    the cut keeps exactly the markers the reader shows;
#   @@doc <id> safe reads-hidden=<markers>
#                       the cut keeps every marker the reader shows and also the ones named, which the
#                       reader hides (mostly text inside a raw HTML block): a fail-safe row, recorded so
#                       a change to it is seen, not because the cut must read what is hidden.
# A document the cut drops a shown marker from is not a row: it is a defect, and was filed as one. A
# document holding an empty comment ('<!-->' or '<!--->') is not a row either, whatever its class, so
# the change that closes those changes no row; the second case holds such documents to what the reader shows, and
# the third holds documents with a '--!>' (none of the first case's documents has one), the fourth documents with a
# comment in indented code, and the fifth documents around an item's own line, an empty item, a setext '-', a lazy
# line and an HTML block's quote, item and fence, some of them written by hand.
# =============================================================================

# =============================================================================
# CASE — THE COMMENT CUT MAKES, OF EACH ORACLE DOCUMENT, THE CUT RECORDED FOR IT. A row that
# differs names its id and its class: an agree row that now differs may hide what a reader shows,
# and a safe row that differs changed what the gate reads beyond the reader.
# =============================================================================
case_the_comment_cut_makes_the_recorded_cut_of_each_commonmark_oracle_document() {
  cf_reset
  local L="_qav_cut_comments makes, of each generated document, the cut recorded beside it: the documents whose cut keeps exactly what a CommonMark reader shows, and the fail-safe ones whose cut also keeps what the reader hides"
  local lib="$REAL_REPO_ROOT/scripts/lib" d n_doc n_end n_agree n_safe out
  d="$(_tmp_make d kit-cut-oracle)" || _fixture_die "${FUNCNAME[0]}: no scratch directory"
  _scratch_register "$d"
  _cco_rows | LC_ALL=C awk -v d="$d" '
    /^@@doc / { id = $2; cls = $3; part = "md"; f = d "/" id ".md"; printf "" > f; print id " " cls >> (d "/rows"); ndoc++; next }
    /^@@cut$/ { close(f); part = "cut"; f = d "/" id ".cut"; printf "" > f; next }
    /^@@end$/ { close(f); part = ""; nend++; next }
    part != "" { print >> f }
    END { print ndoc + 0, nend + 0 > (d "/count") }' || _fixture_die "${FUNCNAME[0]}: the rows were not split"
  read -r n_doc n_end < "$d/count" || _fixture_die "${FUNCNAME[0]}: the split left no count"
  n_agree="$(LC_ALL=C awk '$2 == "agree"' "$d/rows" | wc -l | tr -d ' ')"
  n_safe="$(LC_ALL=C awk '$2 == "safe"' "$d/rows" | wc -l | tr -d ' ')"
  { [ "$n_doc" -gt 0 ] && [ "$n_doc" = "$n_end" ] && [ "$n_agree" -gt 0 ] && [ "$n_safe" -gt 0 ] \
      && [ "$((n_agree + n_safe))" = "$n_doc" ]; } \
    || _fixture_die "${FUNCNAME[0]}: the rows did not split whole ($n_doc @@doc, $n_end @@end, $n_agree agree, $n_safe safe)"
  out="$( bash -c '. "$1/refuse.sh" && . "$1/qa-gate.sh" || { echo "LIB-NOT-SOURCED"; exit 0; }
    while read -r id cls; do
      _qav_cut_comments < "$2/$id.md" > "$2/$id.got" 2>&1 || { echo "$id $cls status"; continue; }
      cmp -s "$2/$id.got" "$2/$id.cut" || echo "$id $cls"
    done < "$2/rows"' _ "$lib" "$d" 2>&1 )"
  case "$out" in
    *LIB-NOT-SOURCED*) cf "lib/qa-gate.sh did not source beside lib/refuse.sh" ;;
    ?*) local n_bad ex
        n_bad="$(printf '%s\n' "$out" | wc -l | tr -d ' ')"
        ex="$(printf '%s\n' "$out" | head -5 | while read -r id cls st; do
                printf '%s (%s%s): %s | ' "$id" "$cls" "${st:+, the cut failed}" "$(diff "$d/$id.cut" "$d/$id.got" 2>/dev/null | LC_ALL=C grep '^[<>]' | head -2 | tr '\n' ' ' | cut -c1-120)"
              done)"
        cf "$n_bad of $n_doc documents cut otherwise than recorded (< recorded, > now); first: $ex" ;;
  esac
  rm -rf "${d:?}"
  finish "$L"
}

# =============================================================================
# CASE — THE CUT HIDES NO MARKER A COMMONMARK READER SHOWS AROUND AN EMPTY COMMENT. '<!-->' and '<!--->' are whole,
# empty comments to CommonMark and to a browser; each row is a generated document holding one, with the markers the
# reader shows, and the cut must keep every one of them. Rows (_cco_empty_rows): '@@doc <id> shown=<markers>', the
# document, '@@end', from the oracle run whose documents the cut once hid a shown marker in and no longer does.
# RED FIRST: the cut read '<!-->' as an opener with no '-->' after it, so one starting its line hid the rest of the
# card (or of its item), and one followed by a '-->' later on its line hid the text between.
# =============================================================================
case_the_comment_cut_hides_no_marker_a_commonmark_reader_shows_around_an_empty_comment() {
  _cco_keeps_shown _cco_empty_rows kit-cut-empty "_qav_cut_comments keeps, of each generated document holding a '<!-->' or a '<!--->', every marker a CommonMark reader shows"
}

# =============================================================================
# CASE — THE CUT HIDES NO MARKER A COMMONMARK READER SHOWS AROUND A '--!>'. A browser closes a comment at '--!>' as at
# '-->', in the raw HTML CommonMark passes it; '<!--!>' and '<!---!>' hold one, so they close a comment that is open.
# Each row (_cco_bang_rows, the same shape as _cco_empty_rows) is a generated document holding a '--!>', from the
# oracle run whose documents the cut once hid a shown marker in and no longer does.
# RED FIRST: a comment ran past a '--!>' to the next '-->' or to the end, and '<!--!>' and '<!---!>' opened one.
# =============================================================================
case_the_comment_cut_hides_no_marker_a_commonmark_reader_shows_around_a_bang_close() {
  _cco_keeps_shown _cco_bang_rows kit-cut-bang "_qav_cut_comments keeps, of each generated document holding a '--!>', every marker a CommonMark reader shows"
}

# =============================================================================
# CASE — THE CUT HIDES NO MARKER A COMMONMARK READER SHOWS IN INDENTED CODE. A line indented four columns past its
# container, where no paragraph is open and no HTML block runs, is indented code, which a reader shows literally, comment
# and all. Each row (_cco_code_rows, the same shape as _cco_empty_rows) is a generated document from the oracle's two
# runs whose documents the cut once hid a shown marker in and no longer does; the second run's ids carry a 'b'.
# RED FIRST: the cut dropped a comment's text inside indented code.
# =============================================================================
case_the_comment_cut_hides_no_marker_a_commonmark_reader_shows_in_indented_code() {
  _cco_keeps_shown _cco_code_rows kit-cut-code "_qav_cut_comments keeps, of each generated document with a comment in indented code, every marker a CommonMark reader shows"
}

# =============================================================================
# CASE — THE CUT HIDES NO MARKER A COMMONMARK READER SHOWS AROUND AN ITEM, A QUOTE OR AN HTML BLOCK. The cut keeps the
# container a reader reads: an item's own line is read past its marker (indented code there, a whole comment or a
# '<pre></pre>' block, and the code below them); an empty item or one not at 1 cannot interrupt a paragraph, so it is
# no item, and a bare '-' under one is a setext underline; an empty item ends at a blank line; a lazy line ends no
# item; an HTML block ends with its quote and with its item, a blank ends one of kinds 6 and 7 inside a comment too,
# and inside one no fence opens. Each row (_cco_block_rows, the same shape as _cco_empty_rows) is a document: an 'h-'
# row is written by hand, its shown markers from the reader; an 's<seed>' row is generated (a 'b' after the seed: the
# '--!>' run), three that the cut once hid a shown marker in and two that a first draft of this rule hid one in.
# RED FIRST: 34 of the 'h-' rows and the three generated ones lost a marker the reader shows. The other three
# (h-e-pre-fence, h-l-lazy-blank-6, h-l-lazy-td-fence) and the first draft's two pass on the cut before too:
# h-l-lazy-td-fence and the two documents go red when the lazy-line, block-container or blank-in-comment rule is
# taken out; h-e-pre-fence and h-l-lazy-blank-6 hold readings the cut before already made, beside rules that move them.
# =============================================================================
case_the_comment_cut_hides_no_marker_a_commonmark_reader_shows_around_an_item_a_quote_or_an_html_block() {
  _cco_keeps_shown _cco_block_rows kit-cut-block "_qav_cut_comments keeps, of each document around an item's own line, an empty item, a setext '-', a lazy line or an HTML block's quote, item and fence, every marker a CommonMark reader shows"
}

# _cco_keeps_shown <rows-fn> <scratch-name> <label> — the body of the cases above: splits the rows and holds the
# cut to keeping every marker each row says the reader shows.
_cco_keeps_shown() {
  cf_reset
  local rows_fn="$1" L="$3" caller="${FUNCNAME[1]}"
  local lib="$REAL_REPO_ROOT/scripts/lib" d n_doc n_end out
  d="$(_tmp_make d "$2")" || _fixture_die "$caller: no scratch directory"
  _scratch_register "$d"
  "$rows_fn" | LC_ALL=C awk -v d="$d" '
    /^@@doc / { id = $2; sh = $3; sub(/^shown=/, "", sh); f = d "/" id ".md"; printf "" > f; print id " " sh >> (d "/rows"); ndoc++; part = 1; next }
    /^@@end$/ { close(f); part = 0; nend++; next }
    part { print >> f }
    END { print ndoc + 0, nend + 0 > (d "/count") }' || _fixture_die "$caller: the rows were not split"
  read -r n_doc n_end < "$d/count" || _fixture_die "$caller: the split left no count"
  { [ "$n_doc" -gt 0 ] && [ "$n_doc" = "$n_end" ] && LC_ALL=C awk 'NF != 2 { bad = 1 } END { exit bad }' "$d/rows"; } \
    || _fixture_die "$caller: the rows did not split whole ($n_doc @@doc, $n_end @@end)"
  out="$( bash -c '. "$1/refuse.sh" && . "$1/qa-gate.sh" || { echo "LIB-NOT-SOURCED"; exit 0; }
    while read -r id shown; do
      _qav_cut_comments < "$2/$id.md" > "$2/$id.got" 2>&1 || { echo "$id the cut failed"; continue; }
      miss=""
      for m in $(printf "%s\n" "$shown" | tr , " "); do LC_ALL=C grep -F "$m" "$2/$id.got" >/dev/null || miss="$miss $m"; done
      [ -z "$miss" ] || echo "$id hides$miss"
    done < "$2/rows"' _ "$lib" "$d" 2>&1 )"
  case "$out" in
    *LIB-NOT-SOURCED*) cf "lib/qa-gate.sh did not source beside lib/refuse.sh" ;;
    ?*) cf "$(printf '%s\n' "$out" | wc -l | tr -d ' ') of $n_doc documents lose a marker the reader shows; first: $(printf '%s\n' "$out" | head -5 | tr '\n' ';')" ;;
  esac
  rm -rf "${d:?}"
  finish "$L"
}

# _cco_rows — the oracle's rows (the header says how they were made and what a row is). Generated by
# the generator and the selector its record names; never edited by hand: regenerate them instead.
_cco_rows() {
  cat <<'COMMENT_CUT_ORACLE_ROWS'
@@doc 00020 agree
</details>
  - nested mk01z
<div>
<details>
	```
<td>mk02z
<p>
<div>
a <!-- b --> mk03z <!-- c
> -->
1. numbered mk04z
<!DOCTYPE html>
@@cut
</details>
  - nested mk01z
<div>
<details>
	```
<td>mk02z
<p>
<div>
a  mk03z <!-- c
> -->
1. numbered mk04z
<!DOCTYPE html>
@@end
@@doc 00031 agree
mk01z <!-- -->
  ```
<!-- a --> mk02z
~~~
--> mk03z
  <details>


text mk04z
text mk05z
a <!-- b --> mk06z <!-- c
   -->
@@cut
mk01z 
  ```
<!-- a --> mk02z
~~~
--> mk03z
  <details>


text mk04z
text mk05z
a <!-- b --> mk06z <!-- c
   -->
@@end
@@doc 00035 agree
- [ ] AC1 — mk01z
  - nested mk02z
more text mk03z
- item mk04z
<span>mk05z</span>
  - nested mk06z
       code mk07z
~~~
<!-- a --> mk08z
<!DOCTYPE html>
```
@@cut
- [ ] AC1 — mk01z
  - nested mk02z
more text mk03z
- item mk04z
<span>mk05z</span>
  - nested mk06z
       code mk07z
~~~
<!-- a --> mk08z
<!DOCTYPE html>
```
@@end
@@doc 00066 agree
    <!-- mk01z -->
<div>mk02z</div>
<div>
 ```
<div>
mk03z -->
```
 <div>
  text mk04z
<td>mk05z
text mk06z
@@cut
    <!-- mk01z -->
<div>mk02z</div>
<div>
 ```
<div>
mk03z -->
```
 <div>
  text mk04z
<td>mk05z
text mk06z
@@end
@@doc 00081 agree
  - nested mk01z
    mk02z</div>
 > -->

    <?php mk03z ?>
  ## Heading mk04z
<!--
<?php mk05z ?>
@@cut
  - nested mk01z
    mk02z</div>
 > -->

    <?php mk03z ?>
  ## Heading mk04z


@@end
@@doc 00104 agree
--> mk01z

<!---->
-->
	mk02z -->
- item mk03z
1. numbered mk04z
   ```
> quoted mk05z
<td>mk06z
  > quoted mk07z
<!--
@@cut
--> mk01z


-->
	mk02z -->
- item mk03z
1. numbered mk04z
   ```
> quoted mk05z
<td>mk06z
  > quoted mk07z

@@end
@@doc 00115 agree
   1. numbered mk01z
a <!-- b --> mk02z <!-- c
- [ ] AC1 — mk03z
<!-- a --> mk04z
    <div>
* star mk05z
       code mk06z
<div>
</details>
- [ ] AC1 — mk07z
</details>
@@cut
   1. numbered mk01z
a  mk02z <!-- c
- [ ] AC1 — mk03z
 mk04z
    <div>
* star mk05z
       code mk06z
<div>
</details>
- [ ] AC1 — mk07z
</details>
@@end
@@doc 00121 agree
<!---->
mk01z <!-- -->
```
 mk02z <!-- x -->
 <div>
```
- item mk03z
<!--
	</div>
  - nested mk04z
1. numbered mk05z
@@cut

mk01z 
```
 mk02z <!-- x -->
 <div>
```
- item mk03z




@@end
@@doc 00151 agree
> -->
```
</div>
<p>
<div>
> <!-- mk01z
<!-- a --> mk02z
1. numbered mk03z
more text mk04z
    > quoted mk05z
	  - nested mk06z
- [ ] AC1 — mk07z
@@cut
> -->
```
</div>
<p>
<div>
> <!-- mk01z
<!-- a --> mk02z
1. numbered mk03z
more text mk04z
    > quoted mk05z
	  - nested mk06z
- [ ] AC1 — mk07z
@@end
@@doc 00152 agree
--> mk01z
  ## Heading mk02z
> quoted mk03z
<!---->
	mk04z -->
<div>
<!-- mk05z -->
      - nested mk06z
</details>
<!-- mk07z -->
@@cut
--> mk01z
  ## Heading mk02z
> quoted mk03z

	mk04z -->
<div>

      - nested mk06z
</details>

@@end
@@doc 00164 agree
  mk01z <!-- -->
</div>
~~~
 > quoted mk02z
- [ ] AC1 — mk03z
text mk04z
<!-- mk05z -->
mk06z <!-- x -->
mk07z -->
   mk08z <!--
@@cut
  mk01z 
</div>
~~~
 > quoted mk02z
- [ ] AC1 — mk03z
text mk04z

mk06z 
mk07z -->
   mk08z <!--
@@end
@@doc 00166 agree
<!---->
	<!-- a --> mk01z
* star mk02z
```
-->
> <!-- mk03z
1. numbered mk04z
mk05z -->
> <!-- mk06z
<p>

@@cut

	<!-- a --> mk01z
* star mk02z
```
-->
> <!-- mk03z
1. numbered mk04z
mk05z -->
> <!-- mk06z
<p>

@@end
@@doc 00190 agree
```
more text mk01z
<!-- mk02z
<span>mk03z</span>

<!DOCTYPE html>
  - nested mk04z
~~~
 mk05z <!-- -->
<div>
## Heading mk06z
@@cut
```
more text mk01z
<!-- mk02z
<span>mk03z</span>

<!DOCTYPE html>
  - nested mk04z
~~~
 mk05z <!-- -->
<div>
## Heading mk06z
@@end
@@doc 00195 agree
   * star mk01z
   ```
    ```
text mk02z
-->
<span>mk03z</span>
## Heading mk04z
	```
<!--
> <!-- mk05z
- [ ] AC1 — mk06z
@@cut
   * star mk01z
   ```
    ```
text mk02z
-->
<span>mk03z</span>
## Heading mk04z
	```
<!--
> <!-- mk05z
- [ ] AC1 — mk06z
@@end
@@doc 00198 agree
	## Heading mk01z
<!--
<!--
<div>mk02z</div>
~~~
    -->
<p>
 --> mk03z
  <div>
- item mk04z
@@cut
	## Heading mk01z





<p>
 --> mk03z
  <div>
- item mk04z
@@end
@@doc 00202 agree
--> mk01z
  mk02z <!-- x -->
more text mk03z
	<!-- mk04z -->
<!-- mk05z
more text mk06z
</details>
> quoted mk07z
   <div>mk08z</div>
<!-- mk09z -->
  - nested mk10z
@@cut
--> mk01z
  mk02z 
more text mk03z
	






  - nested mk10z
@@end
@@doc 00206 agree
    <div>
## Heading mk01z
--> mk02z
mk03z</div>
  <!-- a --> mk04z
1. numbered mk05z
<details>
</div>
  1. numbered mk06z
* star mk07z
@@cut
    <div>
## Heading mk01z
--> mk02z
mk03z</div>
   mk04z
1. numbered mk05z
<details>
</div>
  1. numbered mk06z
* star mk07z
@@end
@@doc 00231 agree
<div>mk01z</div>
--> mk02z
<!-- mk03z
<p>
    code mk04z
## Heading mk05z
   a <!-- b --> mk06z <!-- c
 <!-- a --> mk07z
	--> mk08z
      - nested mk09z
> -->
more text mk10z
@@cut
<div>mk01z</div>
--> mk02z




 mk06z <!-- c
  mk07z
	--> mk08z
      - nested mk09z
> -->
more text mk10z
@@end
@@doc 00289 agree
   ## Heading mk01z

* star mk02z
```
	- item mk03z
  mk04z <!-- x -->
<!-- mk05z
a <!-- b --> mk06z <!-- c
</div>
1. numbered mk07z
mk08z <!-- -->
@@cut
   ## Heading mk01z

* star mk02z
```
	- item mk03z
  mk04z <!-- x -->
<!-- mk05z
a <!-- b --> mk06z <!-- c
</div>
1. numbered mk07z
mk08z <!-- -->
@@end
@@doc 00316 agree
<p>
  more text mk01z
<!--
mk02z -->
  <!DOCTYPE html>
	- item mk03z
   <!-- mk04z
* star mk05z
<!DOCTYPE html>
@@cut
<p>
  more text mk01z


  <!DOCTYPE html>
	- item mk03z
   


@@end
@@doc 00321 agree
 <!--
* star mk01z

> <!-- mk02z
```
mk03z -->
<!-- mk04z -->
mk05z <!--
> -->
 <div>
text mk06z
<div>
@@cut
 






mk05z <!--
> -->
 <div>
text mk06z
<div>
@@end
@@doc 00343 agree
</details>
mk01z <!-- -->
<!---->
--> mk02z
</div>
- item mk03z
- item mk04z
 <span>mk05z</span>
  - nested mk06z
-->
   ~~~
@@cut
</details>
mk01z 

--> mk02z
</div>
- item mk03z
- item mk04z
 <span>mk05z</span>
  - nested mk06z
-->
   ~~~
@@end
@@doc 00370 agree
text mk01z
	mk02z -->
text mk03z
     - nested mk04z
- [ ] AC1 — mk05z
mk06z <!-- -->
<div>mk07z</div>
mk08z -->
text mk09z
    code mk10z
@@cut
text mk01z
	mk02z -->
text mk03z
     - nested mk04z
- [ ] AC1 — mk05z
mk06z 
<div>mk07z</div>
mk08z -->
text mk09z
    code mk10z
@@end
@@doc 00379 agree
- item mk01z
  mk02z <!--
    ```
```
<!-- a --> mk03z
-->
a <!-- b --> mk04z <!-- c
text mk05z
    code mk06z
1. numbered mk07z
<div>
mk08z -->
@@cut
- item mk01z
  mk02z <!--
    ```
```
<!-- a --> mk03z
-->
a <!-- b --> mk04z <!-- c
text mk05z
    code mk06z
1. numbered mk07z
<div>
mk08z -->
@@end
@@doc 00385 agree
-->
~~~
mk01z <!--
    -->

  - nested mk02z
* star mk03z
</div>
<!--
@@cut
-->
~~~
mk01z <!--
    -->

  - nested mk02z
* star mk03z
</div>
<!--
@@end
@@doc 00411 agree
## Heading mk01z
## Heading mk02z
mk03z -->
    ## Heading mk04z
<!-- mk05z
> <!-- mk06z
<!--
<!-- mk07z
mk08z</div>
## Heading mk09z
@@cut
## Heading mk01z
## Heading mk02z
mk03z -->
    ## Heading mk04z






@@end
@@doc 00421 agree
</details>
```
* star mk01z
a <!-- b --> mk02z <!-- c
<div>
> -->
> quoted mk03z
<!-- mk04z -->
<div>
	## Heading mk05z

	> <!-- mk06z
@@cut
</details>
```
* star mk01z
a  mk02z <!-- c
<div>
> -->
> quoted mk03z

<div>
	## Heading mk05z

	> <!-- mk06z
@@end
@@doc 00432 agree
<td>mk01z

  -->
 mk02z -->
mk03z <!-- -->
  <span>mk04z</span>
</details>
> quoted mk05z
    code mk06z
<p>
<!DOCTYPE html>
<td>mk07z
@@cut
<td>mk01z

  -->
 mk02z -->
mk03z 
  <span>mk04z</span>
</details>
> quoted mk05z
    code mk06z
<p>
<!DOCTYPE html>
<td>mk07z
@@end
@@doc 00468 agree
a <!-- b --> mk01z <!-- c
1. numbered mk02z
<div>
<div>
mk03z -->
 <!DOCTYPE html>
   - nested mk04z
    - [ ] AC1 — mk05z
<div>
    code mk06z
<details>
  <!-- mk07z
@@cut
a  mk01z <!-- c
1. numbered mk02z
<div>
<div>
mk03z -->
 <!DOCTYPE html>
   - nested mk04z
    - [ ] AC1 — mk05z
<div>
    code mk06z
<details>
  
@@end
@@doc 00478 agree
    1. numbered mk01z
more text mk02z
    mk03z -->
> quoted mk04z
- item mk05z
<div>
<!-- mk06z
<?php mk07z ?>
<div>mk08z</div>
mk09z</div>
<div>
@@cut
    1. numbered mk01z
more text mk02z
    mk03z -->
> quoted mk04z
- item mk05z
<div>





@@end
@@doc 00481 agree
  > quoted mk01z
<div>mk02z</div>
* star mk03z
<!---->
 > quoted mk04z

```
~~~
  * star mk05z
	mk06z</div>

@@cut
  > quoted mk01z
<div>mk02z</div>
* star mk03z

 > quoted mk04z

```
~~~
  * star mk05z
	mk06z</div>

@@end
@@doc 00486 agree
   > -->
## Heading mk01z
* star mk02z
 - [ ] AC1 — mk03z
~~~

<td>mk04z
<span>mk05z</span>
~~~

mk06z <!--
    ## Heading mk07z
@@cut
   > -->
## Heading mk01z
* star mk02z
 - [ ] AC1 — mk03z
~~~

<td>mk04z
<span>mk05z</span>
~~~

mk06z <!--
    ## Heading mk07z
@@end
@@doc 00533 agree
text mk01z
<!--
<td>mk02z
```
<div>
<span>mk03z</span>
	<span>mk04z</span>
```
mk05z</div>
<details>
> -->
</div>
@@cut
text mk01z










</div>
@@end
@@doc 00577 agree
```
mk01z</div>
  <!-- mk02z
    - item mk03z
mk04z <!--
1. numbered mk05z
* star mk06z
	<span>mk07z</span>
  mk08z <!--
  more text mk09z
mk10z <!--
@@cut
```
mk01z</div>
  <!-- mk02z
    - item mk03z
mk04z <!--
1. numbered mk05z
* star mk06z
	<span>mk07z</span>
  mk08z <!--
  more text mk09z
mk10z <!--
@@end
@@doc 00602 agree
	-->
<!--
<div>
    <p>
mk01z -->
  ```
<!-- --> <!-- mk02z
> quoted mk03z
</details>
-->
<!-- a --> mk04z
@@cut
	-->




  ```
<!-- --> <!-- mk02z
> quoted mk03z
</details>
-->
<!-- a --> mk04z
@@end
@@doc 00648 agree
<!-- a --> mk01z
mk02z <!-- x -->
<!-- a --> mk03z
	<!--
text mk04z
* star mk05z
   - item mk06z

<!---->
  <div>
@@cut
 mk01z
mk02z 
 mk03z
	<!--
text mk04z
* star mk05z
   - item mk06z


  <div>
@@end
@@doc 00649 agree
    mk01z -->
mk02z <!--
<!---->
  <details>
<div>
text mk03z
more text mk04z
    <p>
<details>
    1. numbered mk05z
<!--
@@cut
    mk01z -->
mk02z <!--

  <details>
<div>
text mk03z
more text mk04z
    <p>
<details>
    1. numbered mk05z

@@end
@@doc 00664 agree
<!--
1. numbered mk01z
   <td>mk02z

<span>mk03z</span>
   mk04z <!-- -->
1. numbered mk05z
    <!DOCTYPE html>

<!-- a --> mk06z
@@cut






1. numbered mk05z
    <!DOCTYPE html>

 mk06z
@@end
@@doc 00682 agree
<!DOCTYPE html>
        code mk01z
> quoted mk02z
	<td>mk03z
  </div>
<!--
 <!DOCTYPE html>
<!--
<!---->
  mk04z -->
<!---->
-->
@@cut
<!DOCTYPE html>
        code mk01z
> quoted mk02z
	<td>mk03z
  </div>




  mk04z -->

-->
@@end
@@doc 00710 agree
  <p>
	> quoted mk01z
</details>
```
mk02z <!-- -->
  mk03z <!-- x -->
	  - nested mk04z
text mk05z
<!-- a --> mk06z
<details>
  > -->
@@cut
  <p>
	> quoted mk01z
</details>
```
mk02z 
  mk03z 
	  - nested mk04z
text mk05z
 mk06z
<details>
  > -->
@@end
@@doc 00714 agree
1. numbered mk01z
> -->
more text mk02z
## Heading mk03z
~~~
<!-- mk04z -->
-->
```
 <!DOCTYPE html>

 <div>
@@cut
1. numbered mk01z
> -->
more text mk02z
## Heading mk03z
~~~
<!-- mk04z -->
-->
```
 <!DOCTYPE html>

 <div>
@@end
@@doc 00726 agree
  - nested mk01z
<!---->
> quoted mk02z
```
<details>
mk03z <!-- -->
> quoted mk04z
mk05z</div>
 <?php mk06z ?>
@@cut
  - nested mk01z

> quoted mk02z
```
<details>
mk03z <!-- -->
> quoted mk04z
mk05z</div>
 <?php mk06z ?>
@@end
@@doc 00736 agree
more text mk01z
~~~
<p>
mk02z -->
-->
    code mk03z
- item mk04z

```
--> mk05z
    - nested mk06z
@@cut
more text mk01z
~~~
<p>
mk02z -->
-->
    code mk03z
- item mk04z

```
--> mk05z
    - nested mk06z
@@end
@@doc 00745 agree
    code mk01z
* star mk02z
> quoted mk03z

 text mk04z
> -->
more text mk05z
<td>mk06z
 <!---->
@@cut
    code mk01z
* star mk02z
> quoted mk03z

 text mk04z
> -->
more text mk05z
<td>mk06z
 
@@end
@@doc 00748 agree

 > -->
	a <!-- b --> mk01z <!-- c
</details>
## Heading mk02z
	mk03z -->
	<div>
> quoted mk04z
a <!-- b --> mk05z <!-- c
```
  </details>
<!-- a --> mk06z
@@cut

 > -->
	a  mk01z <!-- c
</details>
## Heading mk02z
	mk03z -->
	<div>
> quoted mk04z
a  mk05z <!-- c
```
  </details>
 mk06z
@@end
@@doc 00770 agree
> -->
<!-- a --> mk01z
## Heading mk02z
mk03z</div>
```
<div>mk04z</div>

- [ ] AC1 — mk05z
<!--
mk06z</div>
	<p>
- item mk07z
@@cut
> -->
 mk01z
## Heading mk02z
mk03z</div>
```
<div>mk04z</div>

- [ ] AC1 — mk05z
<!--
mk06z</div>
	<p>
- item mk07z
@@end
@@doc 00821 agree
<!DOCTYPE html>
## Heading mk01z
mk02z <!-- -->
* star mk03z
~~~
mk04z <!-- x -->
text mk05z
<!-- mk06z -->
<div>mk07z</div>
<!-- a --> mk08z
 <div>mk09z</div>
@@cut
<!DOCTYPE html>
## Heading mk01z
mk02z 
* star mk03z
~~~
mk04z <!-- x -->
text mk05z
<!-- mk06z -->
<div>mk07z</div>
<!-- a --> mk08z
 <div>mk09z</div>
@@end
@@doc 00883 agree
	<p>
<span>mk01z</span>
	<!-- mk02z
```
## Heading mk03z
    <details>
text mk04z

<!-- a --> mk05z
<div>
mk06z <!--
@@cut
	<p>
<span>mk01z</span>
	<!-- mk02z
```
## Heading mk03z
    <details>
text mk04z

<!-- a --> mk05z
<div>
mk06z <!--
@@end
@@doc 00919 agree
<!-- mk01z -->
</details>
1. numbered mk02z

mk03z <!--
    </div>

- [ ] AC1 — mk04z
   <!DOCTYPE html>
text mk05z
<details>
<details>
@@cut

</details>
1. numbered mk02z

mk03z <!--
    </div>

- [ ] AC1 — mk04z
   <!DOCTYPE html>
text mk05z
<details>
<details>
@@end
@@doc 00938 agree
    -->
<!-- a --> mk01z
  - nested mk02z
-->
<td>mk03z
  - item mk04z
</div>
<div>
  </details>
    mk05z -->
<div>
  - nested mk06z
@@cut
    -->
 mk01z
  - nested mk02z
-->
<td>mk03z
  - item mk04z
</div>
<div>
  </details>
    mk05z -->
<div>
  - nested mk06z
@@end
@@doc 01041 agree
   --> mk01z
mk02z <!-- x -->
	</div>
- [ ] AC1 — mk03z
  - nested mk04z
<span>mk05z</span>
## Heading mk06z
<div>
mk07z</div>
- [ ] AC1 — mk08z
mk09z <!-- x -->
	mk10z <!-- -->
@@cut
   --> mk01z
mk02z 
	</div>
- [ ] AC1 — mk03z
  - nested mk04z
<span>mk05z</span>
## Heading mk06z
<div>
mk07z</div>
- [ ] AC1 — mk08z
mk09z 
	mk10z 
@@end
@@doc 01059 agree
<!-- mk01z
text mk02z
> <!-- mk03z
<div>
- [ ] AC1 — mk04z
<!-- mk05z -->
 text mk06z
- [ ] AC1 — mk07z
    - item mk08z
mk09z <!-- x -->
</details>
* star mk10z
@@cut






 text mk06z
- [ ] AC1 — mk07z
    - item mk08z
mk09z 
</details>
* star mk10z
@@end
@@doc 01105 agree
<!-- mk01z -->
<p>
1. numbered mk02z
 ```

<!-- mk03z
 -->
mk04z</div>
```
	--> mk05z
<!---->
@@cut

<p>
1. numbered mk02z
 ```



mk04z</div>
```
	--> mk05z
<!---->
@@end
@@doc 01174 agree
  ## Heading mk01z

```
   </div>
  - nested mk02z
mk03z -->
<!-- mk04z -->
* star mk05z
```
<span>mk06z</span>
</div>
<details>
@@cut
  ## Heading mk01z

```
   </div>
  - nested mk02z
mk03z -->
<!-- mk04z -->
* star mk05z
```
<span>mk06z</span>
</div>
<details>
@@end
@@doc 01182 agree

mk01z <!-- x -->
<!DOCTYPE html>
    code mk02z
text mk03z
<span>mk04z</span>
</div>
mk05z -->
</div>
  - nested mk06z
    code mk07z
 <!-- mk08z -->
@@cut

mk01z 
<!DOCTYPE html>
    code mk02z
text mk03z
<span>mk04z</span>
</div>
mk05z -->
</div>
  - nested mk06z
    code mk07z
 
@@end
@@doc 01199 agree
-->
-->
<div>
more text mk01z
<!DOCTYPE html>
## Heading mk02z
   mk03z <!-- x -->
</div>
mk04z</div>
<!--
text mk05z
 * star mk06z
@@cut
-->
-->
<div>
more text mk01z
<!DOCTYPE html>
## Heading mk02z
   mk03z 
</div>
mk04z</div>



@@end
@@doc 01204 agree
</div>
<!-- a --> mk01z
mk02z <!-- x -->
1. numbered mk03z
<span>mk04z</span>
<!--
  ## Heading mk05z
- [ ] AC1 — mk06z

<span>mk07z</span>
    <p>
> -->
@@cut
</div>
 mk01z
mk02z 
1. numbered mk03z
<span>mk04z</span>







@@end
@@doc 01231 agree
```
- item mk01z
more text mk02z
> quoted mk03z
	## Heading mk04z
<?php mk05z ?>
	<span>mk06z</span>
<details>
* star mk07z
mk08z</div>
<!-- mk09z -->
<div>mk10z</div>
@@cut
```
- item mk01z
more text mk02z
> quoted mk03z
	## Heading mk04z
<?php mk05z ?>
	<span>mk06z</span>
<details>
* star mk07z
mk08z</div>
<!-- mk09z -->
<div>mk10z</div>
@@end
@@doc 01256 agree
```
<td>mk01z
</details>
  - nested mk02z
<td>mk03z
a <!-- b --> mk04z <!-- c
	mk05z <!--
```
   ## Heading mk06z
<!-- mk07z
@@cut
```
<td>mk01z
</details>
  - nested mk02z
<td>mk03z
a <!-- b --> mk04z <!-- c
	mk05z <!--
```
   ## Heading mk06z

@@end
@@doc 01273 agree
```
<!-- --> <!-- mk01z

</details>
mk02z</div>
    mk03z <!-- -->
-->
> -->
mk04z -->
   - nested mk05z
@@cut
```
<!-- --> <!-- mk01z

</details>
mk02z</div>
    mk03z <!-- -->
-->
> -->
mk04z -->
   - nested mk05z
@@end
@@doc 01285 agree
   ```
</details>
- item mk01z
<details>
more text mk02z
 - [ ] AC1 — mk03z
~~~
 > <!-- mk04z
  -->

@@cut
   ```
</details>
- item mk01z
<details>
more text mk02z
 - [ ] AC1 — mk03z
~~~
 > <!-- mk04z
  -->

@@end
@@doc 01331 agree
--> mk01z
* star mk02z
-->
  - [ ] AC1 — mk03z
  more text mk04z
<!-- a --> mk05z
mk06z</div>
-->
-->
1. numbered mk07z
@@cut
--> mk01z
* star mk02z
-->
  - [ ] AC1 — mk03z
  more text mk04z
 mk05z
mk06z</div>
-->
-->
1. numbered mk07z
@@end
@@doc 01344 agree
</div>
--> mk01z

<!-- a --> mk02z
	<!-- mk03z -->
    a <!-- b --> mk04z <!-- c
<!-- a --> mk05z
```
 mk06z -->
## Heading mk07z
 <div>
  <div>mk08z</div>
@@cut
</div>
--> mk01z

 mk02z
	<!-- mk03z -->
    a <!-- b --> mk04z <!-- c
 mk05z
```
 mk06z -->
## Heading mk07z
 <div>
  <div>mk08z</div>
@@end
@@doc 01362 agree
text mk01z
```
> <!-- mk02z
<td>mk03z
-->
	1. numbered mk04z
 mk05z <!--
* star mk06z
> -->

```
<!DOCTYPE html>
@@cut
text mk01z
```
> <!-- mk02z
<td>mk03z
-->
	1. numbered mk04z
 mk05z <!--
* star mk06z
> -->

```
<!DOCTYPE html>
@@end
@@doc 01375 agree
  --> mk01z
</div>
  - [ ] AC1 — mk02z
<div>mk03z</div>
1. numbered mk04z

mk05z -->
> quoted mk06z
<div>
-->
   > quoted mk07z
mk08z <!-- -->
@@cut
  --> mk01z
</div>
  - [ ] AC1 — mk02z
<div>mk03z</div>
1. numbered mk04z

mk05z -->
> quoted mk06z
<div>
-->
   > quoted mk07z
mk08z 
@@end
@@doc 01384 agree
</div>
 <details>
--> mk01z
<div>
   * star mk02z
<span>mk03z</span>
~~~
mk04z <!-- -->
    code mk05z
@@cut
</div>
 <details>
--> mk01z
<div>
   * star mk02z
<span>mk03z</span>
~~~
mk04z 
    code mk05z
@@end
@@doc 01390 agree
	<span>mk01z</span>
mk02z -->
   <!---->
mk03z <!-- -->
```
<!---->
text mk04z
</div>
mk05z <!-- x -->
<!-- --> <!-- mk06z
--> mk07z
@@cut
	<span>mk01z</span>
mk02z -->
   
mk03z 
```
<!---->
text mk04z
</div>
mk05z <!-- x -->
<!-- --> <!-- mk06z
--> mk07z
@@end
@@doc 01421 agree
<details>
> quoted mk01z
mk02z <!-- x -->
~~~

<td>mk03z
</details>
	--> mk04z
<!-- mk05z
<p>
<?php mk06z ?>
    text mk07z
@@cut
<details>
> quoted mk01z
mk02z 
~~~

<td>mk03z
</details>
	--> mk04z




@@end
@@doc 01437 agree
a <!-- b --> mk01z <!-- c
```
	<!---->
## Heading mk02z
<!-- mk03z -->
  <!-- a --> mk04z
   > <!-- mk05z
  - nested mk06z
a <!-- b --> mk07z <!-- c
> <!-- mk08z
   <div>mk09z</div>
* star mk10z
@@cut
a  mk01z <!-- c
```
	<!---->
## Heading mk02z
<!-- mk03z -->
  <!-- a --> mk04z
   > <!-- mk05z
  - nested mk06z
a <!-- b --> mk07z <!-- c
> <!-- mk08z
   <div>mk09z</div>
* star mk10z
@@end
@@doc 01438 agree
mk01z</div>
mk02z -->
    mk03z <!-- x -->
    code mk04z
<!-- mk05z
 mk06z -->
    > <!-- mk07z
 <!-- mk08z
> -->
@@cut
mk01z</div>
mk02z -->
    mk03z 
    code mk04z


    > <!-- mk07z
 

@@end
@@doc 01473 agree
    <!-- mk01z -->
    code mk02z
    <!-- --> <!-- mk03z
<div>
</details>
   <p>
   <p>
<div>
text mk04z
<!-- a --> mk05z
@@cut
    <!-- mk01z -->
    code mk02z
    <!-- --> <!-- mk03z
<div>
</details>
   <p>
   <p>
<div>
text mk04z
 mk05z
@@end
@@doc 01508 agree
 mk01z <!-- x -->
a <!-- b --> mk02z <!-- c
<!DOCTYPE html>
	~~~
## Heading mk03z
mk04z <!-- x -->
  mk05z <!-- -->
a <!-- b --> mk06z <!-- c
@@cut
 mk01z 
a  mk02z <!-- c
<!DOCTYPE html>
	~~~
## Heading mk03z
mk04z 
  mk05z 
a  mk06z <!-- c
@@end
@@doc 01576 agree

    <!---->

more text mk01z


more text mk02z
<!-- mk03z -->
text mk04z
~~~
<!-- mk05z
 more text mk06z
@@cut

    <!---->

more text mk01z


more text mk02z

text mk04z
~~~
<!-- mk05z
 more text mk06z
@@end
@@doc 01582 agree
<!---->
    <details>
more text mk01z
  -->
	<!---->
-->
<details>
    mk02z <!-- x -->
<!---->
* star mk03z
@@cut

    <details>
more text mk01z
  -->
	
-->
<details>
    mk02z 

* star mk03z
@@end
@@doc 01677 agree

<span>mk01z</span>
<!-- mk02z -->
<td>mk03z
mk04z</div>
- item mk05z
<span>mk06z</span>
-->
  <!--

  mk07z <!--
@@cut

<span>mk01z</span>

<td>mk03z
mk04z</div>
- item mk05z
<span>mk06z</span>
-->
  


@@end
@@doc 01682 agree
1. numbered mk01z
 > -->
    > -->
 --> mk02z
 ```
- [ ] AC1 — mk03z
<!-- a --> mk04z
	--> mk05z

a <!-- b --> mk06z <!-- c
@@cut
1. numbered mk01z
 > -->
    > -->
 --> mk02z
 ```
- [ ] AC1 — mk03z
<!-- a --> mk04z
	--> mk05z

a <!-- b --> mk06z <!-- c
@@end
@@doc 01689 agree
~~~
   <details>
	```
- item mk01z
<td>mk02z
  - nested mk03z
<!-- --> <!-- mk04z
<div>
- item mk05z
## Heading mk06z
</div>
@@cut
~~~
   <details>
	```
- item mk01z
<td>mk02z
  - nested mk03z
<!-- --> <!-- mk04z
<div>
- item mk05z
## Heading mk06z
</div>
@@end
@@doc 01691 agree
```
 <!-- mk01z -->
--> mk02z
	> <!-- mk03z
     code mk04z
<div>
<?php mk05z ?>

<div>
    ~~~
    </details>
mk06z <!-- x -->
@@cut
```
 <!-- mk01z -->
--> mk02z
	> <!-- mk03z
     code mk04z
<div>
<?php mk05z ?>

<div>
    ~~~
    </details>
mk06z <!-- x -->
@@end
@@doc 01705 agree
    1. numbered mk01z
  - nested mk02z
mk03z <!-- -->
1. numbered mk04z
 - item mk05z
<!--
mk06z <!-- x -->
mk07z</div>
@@cut
    1. numbered mk01z
  - nested mk02z
mk03z 
1. numbered mk04z
 - item mk05z


mk07z</div>
@@end
@@doc 01707 agree
<div>
<td>mk01z
- item mk02z
   -->
```
<!-- mk03z
* star mk04z
   text mk05z
	<div>
    code mk06z
text mk07z
--> mk08z
@@cut
<div>
<td>mk01z
- item mk02z
   -->
```






 mk08z
@@end
@@doc 01736 agree
text mk01z
## Heading mk02z
	<?php mk03z ?>
1. numbered mk04z
- [ ] AC1 — mk05z
- [ ] AC1 — mk06z
<details>
    text mk07z
more text mk08z
--> mk09z
    code mk10z
@@cut
text mk01z
## Heading mk02z
	<?php mk03z ?>
1. numbered mk04z
- [ ] AC1 — mk05z
- [ ] AC1 — mk06z
<details>
    text mk07z
more text mk08z
--> mk09z
    code mk10z
@@end
@@doc 01737 agree
-->
  <!-- a --> mk01z
    code mk02z

   <span>mk03z</span>
text mk04z
  <!DOCTYPE html>
## Heading mk05z
   ```
   mk06z -->
 ## Heading mk07z

@@cut
-->
   mk01z
    code mk02z

   <span>mk03z</span>
text mk04z
  <!DOCTYPE html>
## Heading mk05z
   ```
   mk06z -->
 ## Heading mk07z

@@end
@@doc 01761 agree
	a <!-- b --> mk01z <!-- c
-->
<div>mk02z</div>
- [ ] AC1 — mk03z
<div>
<td>mk04z
- [ ] AC1 — mk05z
  > quoted mk06z
- [ ] AC1 — mk07z
   - nested mk08z
</details>
  </details>
@@cut
	a <!-- b --> mk01z <!-- c
-->
<div>mk02z</div>
- [ ] AC1 — mk03z
<div>
<td>mk04z
- [ ] AC1 — mk05z
  > quoted mk06z
- [ ] AC1 — mk07z
   - nested mk08z
</details>
  </details>
@@end
@@doc 01778 agree
   <div>
 mk01z -->
    mk02z <!-- x -->
	```
mk03z -->
<!-- a --> mk04z
	</div>
- item mk05z
 1. numbered mk06z
-->
@@cut
   <div>
 mk01z -->
    mk02z 
	```
mk03z -->
 mk04z
	</div>
- item mk05z
 1. numbered mk06z
-->
@@end
@@doc 01780 agree
   mk01z</div>
~~~
~~~
</details>
text mk02z
 </div>
  </details>
mk03z <!-- x -->
</div>
-->
mk04z</div>
~~~
@@cut
   mk01z</div>
~~~
~~~
</details>
text mk02z
 </div>
  </details>
mk03z 
</div>
-->
mk04z</div>
~~~
@@end
@@doc 01900 agree

-->
 mk01z <!-- x -->
> quoted mk02z

<div>mk03z</div>
<p>
    --> mk04z
</details>
mk05z -->
	    code mk06z

@@cut

-->
 mk01z 
> quoted mk02z

<div>mk03z</div>
<p>
    --> mk04z
</details>
mk05z -->
	    code mk06z

@@end
@@doc 01913 agree
> quoted mk01z
- [ ] AC1 — mk02z
<!---->
 <p>
<details>
<span>mk03z</span>
<div>mk04z</div>
  mk05z</div>
<!-- mk06z
<div>
    <div>mk07z</div>
@@cut
> quoted mk01z
- [ ] AC1 — mk02z

 <p>
<details>
<span>mk03z</span>
<div>mk04z</div>
  mk05z</div>



@@end
@@doc 01930 agree
	more text mk01z
<!DOCTYPE html>
<span>mk02z</span>
    code mk03z
> -->
> -->
<td>mk04z
text mk05z
> -->
text mk06z
	<div>mk07z</div>
--> mk08z
@@cut
	more text mk01z
<!DOCTYPE html>
<span>mk02z</span>
    code mk03z
> -->
> -->
<td>mk04z
text mk05z
> -->
text mk06z
	<div>mk07z</div>
--> mk08z
@@end
@@doc 01939 agree
```
    code mk01z

> -->
    <div>
mk02z <!-- x -->
- item mk03z
<p>
	* star mk04z
  - nested mk05z
<div>
<!-- --> <!-- mk06z
@@cut
```
    code mk01z

> -->
    <div>
mk02z <!-- x -->
- item mk03z
<p>
	* star mk04z
  - nested mk05z
<div>
<!-- --> <!-- mk06z
@@end
@@doc 01953 agree
- item mk01z
> quoted mk02z
a <!-- b --> mk03z <!-- c
-->
* star mk04z
</details>
-->
<p>
- item mk05z
- item mk06z
<p>
    <!--
@@cut
- item mk01z
> quoted mk02z
a  mk03z <!-- c
-->
* star mk04z
</details>
-->
<p>
- item mk05z
- item mk06z
<p>
    <!--
@@end
@@doc 01978 agree
<div>mk01z</div>
> quoted mk02z
--> mk03z
text mk04z
<!DOCTYPE html>

mk05z <!--
- [ ] AC1 — mk06z
    code mk07z
<div>
```
	<!DOCTYPE html>
@@cut
<div>mk01z</div>
> quoted mk02z
--> mk03z
text mk04z
<!DOCTYPE html>

mk05z <!--
- [ ] AC1 — mk06z
    code mk07z
<div>
```
	<!DOCTYPE html>
@@end
@@doc 02008 agree
</details>
text mk01z
 <!-- mk02z
```
mk03z</div>
<p>
    mk04z <!--
* star mk05z
  > -->
~~~
more text mk06z
  - nested mk07z
@@cut
</details>
text mk01z
 






~~~
more text mk06z
  - nested mk07z
@@end
@@doc 02025 agree
a <!-- b --> mk01z <!-- c
<!-- mk02z -->
more text mk03z
text mk04z
more text mk05z
<div>
	<td>mk06z
<td>mk07z
mk08z <!--
--> mk09z
  <!-- mk10z -->
   <!---->
@@cut
a  mk01z <!-- c

more text mk03z
text mk04z
more text mk05z
<div>
	<td>mk06z
<td>mk07z
mk08z <!--
--> mk09z
  
   
@@end
@@doc 02030 agree
    - item mk01z

<details>
--> mk02z
	<!---->
  <!--
   - [ ] AC1 — mk03z
  mk04z</div>
```
@@cut
    - item mk01z

<details>
--> mk02z
	
  



@@end
@@doc 02094 agree
    code mk01z
mk02z -->

~~~
<!DOCTYPE html>
text mk03z
<p>
<!-- --> <!-- mk04z
1. numbered mk05z
</details>
	<?php mk06z ?>
@@cut
    code mk01z
mk02z -->

~~~
<!DOCTYPE html>
text mk03z
<p>
<!-- --> <!-- mk04z
1. numbered mk05z
</details>
	<?php mk06z ?>
@@end
@@doc 02095 agree
	<details>
```
> -->
-->
mk01z</div>
<!-- --> <!-- mk02z
  <div>mk03z</div>
  mk04z <!--
```
	> -->
   mk05z <!-- x -->
<div>
@@cut
	<details>
```
> -->
-->
mk01z</div>
<!-- --> <!-- mk02z
  <div>mk03z</div>
  mk04z <!--
```
	> -->
   mk05z 
<div>
@@end
@@doc 02149 agree
--> mk01z
a <!-- b --> mk02z <!-- c
> quoted mk03z
~~~
  ```
 <!-- --> <!-- mk04z
    code mk05z
  mk06z -->
## Heading mk07z
<div>mk08z</div>
<?php mk09z ?>
@@cut
--> mk01z
a  mk02z <!-- c
> quoted mk03z
~~~
  ```
 <!-- --> <!-- mk04z
    code mk05z
  mk06z -->
## Heading mk07z
<div>mk08z</div>
<?php mk09z ?>
@@end
@@doc 02197 agree
</details>
   <!-- a --> mk01z
<!-- mk02z -->
    ## Heading mk03z
</div>
<td>mk04z
> -->
<!--
	<!-- a --> mk05z
@@cut
</details>
    mk01z

    ## Heading mk03z
</div>
<td>mk04z
> -->

 mk05z
@@end
@@doc 02291 agree
```
</details>
<!--
  - nested mk01z
  - nested mk02z
<!DOCTYPE html>
1. numbered mk03z
<!-- mk04z -->
   mk05z <!-- x -->
--> mk06z
    <div>
@@cut
```
</details>
<!--
  - nested mk01z
  - nested mk02z
<!DOCTYPE html>
1. numbered mk03z
<!-- mk04z -->
   mk05z <!-- x -->
--> mk06z
    <div>
@@end
@@doc 02292 agree
    <!-- a --> mk01z
<!--
~~~
> quoted mk02z
mk03z -->
<td>mk04z
    ```
    code mk05z
<!DOCTYPE html>
<div>
```
@@cut
    <!-- a --> mk01z




<td>mk04z
    ```
    code mk05z
<!DOCTYPE html>
<div>
```
@@end
@@doc 02317 agree
 --> mk01z
  <td>mk02z
- [ ] AC1 — mk03z
-->
> -->
<span>mk04z</span>
--> mk05z
```
    <details>
	mk06z -->
mk07z</div>
<!--
@@cut
 --> mk01z
  <td>mk02z
- [ ] AC1 — mk03z
-->
> -->
<span>mk04z</span>
--> mk05z
```
    <details>
	mk06z -->
mk07z</div>

@@end
@@doc 02319 agree
mk01z</div>
   ```
  mk02z <!-- -->
~~~
<td>mk03z
mk04z <!--
<!-- mk05z
    code mk06z
mk07z <!-- -->
       code mk08z
@@cut
mk01z</div>
   ```
  mk02z <!-- -->
~~~
<td>mk03z
mk04z <!--
<!-- mk05z
    code mk06z
mk07z <!-- -->
       code mk08z
@@end
@@doc 02420 agree
<!-- a --> mk01z
```
mk02z <!-- -->
> <!-- mk03z
    more text mk04z
    * star mk05z
- item mk06z
<!DOCTYPE html>
   </details>
<!-- mk07z
<!DOCTYPE html>
</div>
@@cut
 mk01z
```
mk02z <!-- -->
> <!-- mk03z
    more text mk04z
    * star mk05z
- item mk06z
<!DOCTYPE html>
   </details>
<!-- mk07z
<!DOCTYPE html>
</div>
@@end
@@doc 02473 agree
```
  - nested mk01z
text mk02z
<details>
<p>
> -->
  - item mk03z
## Heading mk04z
1. numbered mk05z
  - nested mk06z
   </div>
a <!-- b --> mk07z <!-- c
@@cut
```
  - nested mk01z
text mk02z
<details>
<p>
> -->
  - item mk03z
## Heading mk04z
1. numbered mk05z
  - nested mk06z
   </div>
a <!-- b --> mk07z <!-- c
@@end
@@doc 02484 agree
text mk01z
<td>mk02z
> quoted mk03z
-->
<div>
* star mk04z

  mk05z</div>
-->
	> -->
       code mk06z
</details>
@@cut
text mk01z
<td>mk02z
> quoted mk03z
-->
<div>
* star mk04z

  mk05z</div>
-->
	> -->
       code mk06z
</details>
@@end
@@doc 02487 agree
~~~
## Heading mk01z
<?php mk02z ?>
   -->
<!DOCTYPE html>
1. numbered mk03z
<!--
<span>mk04z</span>
- item mk05z
text mk06z
    <td>mk07z
<div>
@@cut
~~~
## Heading mk01z
<?php mk02z ?>
   -->
<!DOCTYPE html>
1. numbered mk03z
<!--
<span>mk04z</span>
- item mk05z
text mk06z
    <td>mk07z
<div>
@@end
@@doc 02572 agree

mk01z <!-- -->
```

</div>
> -->
    mk02z <!--
<p>
a <!-- b --> mk03z <!-- c
<p>
<!-- a --> mk04z
<p>
@@cut

mk01z 
```

</div>
> -->
    mk02z <!--
<p>
a <!-- b --> mk03z <!-- c
<p>
<!-- a --> mk04z
<p>
@@end
@@doc 02618 agree
<!--
<!-- mk01z -->
<!-- mk02z
<div>mk03z</div>
	<div>
  <td>mk04z
<!DOCTYPE html>
   * star mk05z
~~~
   a <!-- b --> mk06z <!-- c
@@cut









 mk06z <!-- c
@@end
@@doc 02641 agree
a <!-- b --> mk01z <!-- c
	```
<!---->
   ~~~
   <!--
   mk02z <!--
1. numbered mk03z
```
text mk04z
 ~~~
@@cut
a  mk01z <!-- c
	```

   ~~~
   <!--
   mk02z <!--
1. numbered mk03z
```
text mk04z
 ~~~
@@end
@@doc 02668 agree
<!DOCTYPE html>
  <details>
* star mk01z
  - nested mk02z
```
```
	</details>
<!---->
```
<p>
~~~
@@cut
<!DOCTYPE html>
  <details>
* star mk01z
  - nested mk02z
```
```
	</details>

```
<p>
~~~
@@end
@@doc 02683 agree
1. numbered mk01z
	<span>mk02z</span>
   mk03z</div>
<div>mk04z</div>
	mk05z -->
<details>
    - [ ] AC1 — mk06z

* star mk07z


   </div>
@@cut
1. numbered mk01z
	<span>mk02z</span>
   mk03z</div>
<div>mk04z</div>
	mk05z -->
<details>
    - [ ] AC1 — mk06z

* star mk07z


   </div>
@@end
@@doc 02686 agree
    </div>
    code mk01z
<!--
- item mk02z
	more text mk03z
> <!-- mk04z
* star mk05z
> <!-- mk06z
   <span>mk07z</span>
```
@@cut
    </div>
    code mk01z








@@end
@@doc 02707 agree
</div>
   <td>mk01z
	text mk02z
<!DOCTYPE html>
	- [ ] AC1 — mk03z
more text mk04z
* star mk05z
<span>mk06z</span>
<div>
<!DOCTYPE html>
@@cut
</div>
   <td>mk01z
	text mk02z
<!DOCTYPE html>
	- [ ] AC1 — mk03z
more text mk04z
* star mk05z
<span>mk06z</span>
<div>
<!DOCTYPE html>
@@end
@@doc 02741 agree
- [ ] AC1 — mk01z
<td>mk02z
</details>
--> mk03z
## Heading mk04z

```
mk05z <!--
<!DOCTYPE html>
<!--
  ~~~
  <!---->
@@cut
- [ ] AC1 — mk01z
<td>mk02z
</details>
--> mk03z
## Heading mk04z

```
mk05z <!--
<!DOCTYPE html>
<!--
  ~~~
  <!---->
@@end
@@doc 02784 agree
```
</div>
    code mk01z
<?php mk02z ?>
</div>
<!-- mk03z
<!---->

    <div>
<p>
<p>
<span>mk04z</span>
@@cut
```
</div>
    code mk01z
<?php mk02z ?>
</div>
<!-- mk03z
<!---->

    <div>
<p>
<p>
<span>mk04z</span>
@@end
@@doc 02806 agree
<details>
- [ ] AC1 — mk01z
-->
	```
```
<!-- mk02z
<details>
</details>
 ```
  a <!-- b --> mk03z <!-- c
```
> -->
@@cut
<details>
- [ ] AC1 — mk01z
-->
	```
```




 mk03z <!-- c
```
> -->
@@end
@@doc 02856 agree
more text mk01z
> quoted mk02z
## Heading mk03z
mk04z <!--
</details>
    - nested mk05z
    code mk06z
text mk07z
  - nested mk08z
<div>
<!-- a --> mk09z
 mk10z <!-- x -->
@@cut
more text mk01z
> quoted mk02z
## Heading mk03z
mk04z <!--
</details>
    - nested mk05z
    code mk06z
text mk07z
  - nested mk08z
<div>
 mk09z
 mk10z 
@@end
@@doc 02903 agree

    <!-- mk01z -->
text mk02z
</details>
    ```
> quoted mk03z
        code mk04z
> quoted mk05z
<span>mk06z</span>
 -->
<td>mk07z
@@cut

    <!-- mk01z -->
text mk02z
</details>
    ```
> quoted mk03z
        code mk04z
> quoted mk05z
<span>mk06z</span>
 -->
<td>mk07z
@@end
@@doc 02907 agree
<details>
 a <!-- b --> mk01z <!-- c
<!-- mk02z -->
    code mk03z
  - nested mk04z
<p>
</div>

1. numbered mk05z
<div>
- item mk06z
> -->
@@cut
<details>
 a  mk01z <!-- c

    code mk03z
  - nested mk04z
<p>
</div>

1. numbered mk05z
<div>
- item mk06z
> -->
@@end
@@doc 02920 agree
mk01z -->
    code mk02z
-->
<div>mk03z</div>
   > -->
   more text mk04z
<td>mk05z
<td>mk06z
	mk07z <!-- x -->
</div>
 <td>mk08z
@@cut
mk01z -->
    code mk02z
-->
<div>mk03z</div>
   > -->
   more text mk04z
<td>mk05z
<td>mk06z
	mk07z 
</div>
 <td>mk08z
@@end
@@doc 00107 safe reads-hidden=mk07z
  text mk01z
mk02z <!-- x -->
-->
    code mk03z
<div>mk04z</div>
<td>mk05z
    code mk06z
<div>
> <!-- mk07z
  <!-- mk08z
text mk09z
    mk10z <!-- x -->
@@cut
  text mk01z
mk02z 
-->
    code mk03z
<div>mk04z</div>
<td>mk05z
    code mk06z
<div>
> <!-- mk07z
  


@@end
@@doc 00267 safe reads-hidden=mk04z,mk05z
mk01z -->
</details>
<span>mk02z</span>
<!-- mk03z -->
~~~
```
 > <!-- mk04z
mk05z <!--

 <!-- mk06z -->
 * star mk07z
@@cut
mk01z -->
</details>
<span>mk02z</span>

~~~
```
 > <!-- mk04z
mk05z <!--

 
 * star mk07z
@@end
@@doc 00270 safe reads-hidden=mk04z,mk05z
> -->
	<!DOCTYPE html>
<!-- a --> mk01z
    - nested mk02z
mk03z <!--
 <div>
<!-- --> <!-- mk04z
<div>
~~~
   <?php mk05z ?>
 --> mk06z
@@cut
> -->
	<!DOCTYPE html>
 mk01z
    - nested mk02z
mk03z <!--
 <div>
 <!-- mk04z
<div>
~~~
   <?php mk05z ?>
 --> mk06z
@@end
@@doc 00313 safe reads-hidden=mk06z,mk07z

- [ ] AC1 — mk01z
<!--
> <!-- mk02z
    <p>
text mk03z
   <!-- a --> mk04z
<span>mk05z</span>
<?php mk06z ?>
<?php mk07z ?>
more text mk08z
@@cut

- [ ] AC1 — mk01z




 mk04z
<span>mk05z</span>
<?php mk06z ?>
<?php mk07z ?>
more text mk08z
@@end
@@doc 00319 safe reads-hidden=mk03z,mk04z,mk05z
mk01z</div>
> quoted mk02z
<!-- --> <!-- mk03z
   1. numbered mk04z
text mk05z
-->
<!--
 more text mk06z
<p>
 > quoted mk07z
> <!-- mk08z
@@cut
mk01z</div>
> quoted mk02z
 <!-- mk03z
   1. numbered mk04z
text mk05z
-->





@@end
@@doc 00333 safe reads-hidden=mk02z
> quoted mk01z
<!---->
<?php mk02z ?>
    code mk03z
- [ ] AC1 — mk04z
 ~~~
mk05z <!-- x -->
<div>
~~~
    > quoted mk06z
<!-- mk07z
<div>mk08z</div>
@@cut
> quoted mk01z

<?php mk02z ?>
    code mk03z
- [ ] AC1 — mk04z
 ~~~
mk05z <!-- x -->
<div>
~~~
    > quoted mk06z


@@end
@@doc 00359 safe reads-hidden=mk05z
## Heading mk01z
<td>mk02z
mk03z</div>
mk04z <!--
 </div>
mk05z <!-- -->
<!-- a --> mk06z
text mk07z
<!-- mk08z -->
  - nested mk09z
 <details>
<!-- mk10z
@@cut
## Heading mk01z
<td>mk02z
mk03z</div>
mk04z <!--
 </div>
mk05z 
 mk06z
text mk07z

  - nested mk09z
 <details>

@@end
@@doc 00412 safe reads-hidden=mk06z
   - item mk01z
    code mk02z
--> mk03z
mk04z <!--
<!DOCTYPE html>

a <!-- b --> mk05z <!-- c
<?php mk06z ?>
a <!-- b --> mk07z <!-- c

```
	> -->
@@cut
   - item mk01z
    code mk02z
--> mk03z
mk04z <!--
<!DOCTYPE html>

a  mk05z <!-- c
<?php mk06z ?>
a  mk07z <!-- c

```
	> -->
@@end
@@doc 00526 safe reads-hidden=mk06z,mk07z,mk08z
	<div>
- item mk01z

  <!-- a --> mk02z
    mk03z <!-- -->
 more text mk04z
    > quoted mk05z
  <!--
<p>
- [ ] AC1 — mk06z
<span>mk07z</span>
- [ ] AC1 — mk08z
@@cut
	<div>
- item mk01z

   mk02z
    mk03z 
 more text mk04z
    > quoted mk05z
  
<p>
- [ ] AC1 — mk06z
<span>mk07z</span>
- [ ] AC1 — mk08z
@@end
@@doc 00528 safe reads-hidden=mk04z
	- item mk01z
<!-- mk02z -->
<p>
mk03z</div>
<!DOCTYPE html>
  <div>

<?php mk04z ?>
   <div>mk05z</div>
## Heading mk06z
<div>mk07z</div>
@@cut
	- item mk01z

<p>
mk03z</div>
<!DOCTYPE html>
  <div>

<?php mk04z ?>
   <div>mk05z</div>
## Heading mk06z
<div>mk07z</div>
@@end
@@doc 00554 safe reads-hidden=mk04z,mk05z
<!-- mk01z
  mk02z <!-- x -->
- [ ] AC1 — mk03z
<!-- --> <!-- mk04z
	<td>mk05z
<!---->
> quoted mk06z
   <!-- mk07z
mk08z <!-- x -->
more text mk09z
   text mk10z
 </div>
@@cut


- [ ] AC1 — mk03z
 <!-- mk04z
	<td>mk05z

> quoted mk06z
   

more text mk09z
   text mk10z
 </div>
@@end
@@doc 00583 safe reads-hidden=mk03z,mk04z,mk05z
<!-- a --> mk01z
## Heading mk02z
</div>
<!-- --> <!-- mk03z
text mk04z
> quoted mk05z
<!-- mk06z -->
   <span>mk07z</span>
<div>mk08z</div>
   - [ ] AC1 — mk09z
mk10z <!-- x -->
<span>mk11z</span>
@@cut
 mk01z
## Heading mk02z
</div>
 <!-- mk03z
text mk04z
> quoted mk05z

   <span>mk07z</span>
<div>mk08z</div>
   - [ ] AC1 — mk09z
mk10z 
<span>mk11z</span>
@@end
@@doc 00591 safe reads-hidden=mk01z,mk02z,mk04z
> <!-- mk01z
- item mk02z
a <!-- b --> mk03z <!-- c
<div>
<?php mk04z ?>
	~~~
  <span>mk05z</span>
```
   <details>
  </details>
<!---->
<!--
@@cut
> <!-- mk01z
- item mk02z
a  mk03z <!-- c
<div>
<?php mk04z ?>
	~~~
  <span>mk05z</span>
```
   <details>
  </details>


@@end
@@doc 00605 safe reads-hidden=mk01z
<?php mk01z ?>
	<?php mk02z ?>
## Heading mk03z
<!-- a --> mk04z
<!--
<!-- mk05z
        code mk06z
1. numbered mk07z
<!-- mk08z
~~~
text mk09z
 <td>mk10z
@@cut
<?php mk01z ?>
	<?php mk02z ?>
## Heading mk03z
 mk04z








@@end
@@doc 00660 safe reads-hidden=mk03z,mk04z,mk05z,mk06z
   > quoted mk01z
</details>
   > -->
    <span>mk02z</span>
-->
<!---->
	<!-- --> <!-- mk03z
 <!DOCTYPE html>
- item mk04z
text mk05z
## Heading mk06z
@@cut
   > quoted mk01z
</details>
   > -->
    <span>mk02z</span>
-->

	 <!-- mk03z
 <!DOCTYPE html>
- item mk04z
text mk05z
## Heading mk06z
@@end
@@doc 00719 safe reads-hidden=mk05z,mk06z,mk08z
	</details>
 <span>mk01z</span>
	--> mk02z
mk03z <!--
  <div>mk04z</div>
</div>
   > <!-- mk05z
> quoted mk06z
--> mk07z
<?php mk08z ?>
    code mk09z
@@cut
	</details>
 <span>mk01z</span>
	--> mk02z
mk03z <!--
  <div>mk04z</div>
</div>
   > <!-- mk05z
> quoted mk06z
--> mk07z
<?php mk08z ?>
    code mk09z
@@end
@@doc 00740 safe reads-hidden=mk03z,mk04z
<!---->
  <!-- mk01z -->
<details>
 a <!-- b --> mk02z <!-- c
> quoted mk03z
  mk04z <!-- x -->
	<span>mk05z</span>
```
  ```
</div>
<!-- mk06z -->
<span>mk07z</span>
@@cut

  
<details>
 a  mk02z <!-- c
> quoted mk03z
  mk04z 
	<span>mk05z</span>
```
  ```
</div>

<span>mk07z</span>
@@end
@@doc 00753 safe reads-hidden=mk05z
  text mk01z
a <!-- b --> mk02z <!-- c
<!-- mk03z
<!--
	-->
   --> mk04z
<?php mk05z ?>
-->
> quoted mk06z
<div>
<span>mk07z</span>
* star mk08z
@@cut
  text mk01z
a  mk02z <!-- c



   --> mk04z
<?php mk05z ?>
-->
> quoted mk06z
<div>
<span>mk07z</span>
* star mk08z
@@end
@@doc 00839 safe reads-hidden=mk03z,mk04z,mk05z
mk01z <!--
mk02z</div>
<details>
> <!-- mk03z
    mk04z</div>
mk05z -->
> -->
	## Heading mk06z
  > quoted mk07z
  - nested mk08z
  <td>mk09z
@@cut
mk01z <!--
mk02z</div>
<details>
> <!-- mk03z
    mk04z</div>
mk05z -->
> -->
	## Heading mk06z
  > quoted mk07z
  - nested mk08z
  <td>mk09z
@@end
@@doc 01100 safe reads-hidden=mk01z,mk04z
</details>
<?php mk01z ?>
> -->
mk02z <!-- -->
* star mk03z
 > <!-- mk04z
> -->
-->
<div>
      - nested mk05z
<!-- mk06z
<div>
@@cut
</details>
<?php mk01z ?>
> -->
mk02z 
* star mk03z
 > <!-- mk04z
> -->
-->
<div>
      - nested mk05z


@@end
@@doc 01121 safe reads-hidden=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z
> <!-- mk01z
<span>mk02z</span>
--> mk03z
~~~
<!-- a --> mk04z
  > -->
* star mk05z
	<details>
  more text mk06z
</details>
  mk07z <!--
@@cut
> <!-- mk01z
<span>mk02z</span>
--> mk03z
~~~
<!-- a --> mk04z
  > -->
* star mk05z
	<details>
  more text mk06z
</details>
  mk07z <!--
@@end
@@doc 01147 safe reads-hidden=mk02z,mk04z,mk06z,mk08z
   more text mk01z

  <?php mk02z ?>
  - [ ] AC1 — mk03z
	<?php mk04z ?>
<!DOCTYPE html>
   -->
> quoted mk05z
<?php mk06z ?>
- [ ] AC1 — mk07z
   > <!-- mk08z
@@cut
   more text mk01z

  <?php mk02z ?>
  - [ ] AC1 — mk03z
	<?php mk04z ?>
<!DOCTYPE html>
   -->
> quoted mk05z
<?php mk06z ?>
- [ ] AC1 — mk07z
   > <!-- mk08z
@@end
@@doc 01218 safe reads-hidden=mk01z,mk02z,mk03z
<!-- --> <!-- mk01z
    code mk02z
  mk03z <!-- -->
 -->
</div>
<!-- a --> mk04z
<span>mk05z</span>
    text mk06z
mk07z</div>
- [ ] AC1 — mk08z
<!-- mk09z -->
-->
@@cut
 <!-- mk01z
    code mk02z
  mk03z 
 -->
</div>
 mk04z
<span>mk05z</span>
    text mk06z
mk07z</div>
- [ ] AC1 — mk08z

-->
@@end
@@doc 01246 safe reads-hidden=mk07z,mk08z
<!-- mk01z -->
<details>
<td>mk02z
<!--
```
    * star mk03z
	- [ ] AC1 — mk04z
mk05z</div>
a <!-- b --> mk06z <!-- c
<p>
  * star mk07z
<td>mk08z
@@cut

<details>
<td>mk02z





 mk06z <!-- c
<p>
  * star mk07z
<td>mk08z
@@end
@@doc 01251 safe reads-hidden=mk02z,mk03z,mk05z,mk06z
<details>
  </div>
a <!-- b --> mk01z <!-- c
## Heading mk02z
<!-- --> <!-- mk03z
a <!-- b --> mk04z <!-- c
	    code mk05z
mk06z -->
## Heading mk07z
    <div>
<!DOCTYPE html>
@@cut
<details>
  </div>
a  mk01z <!-- c
## Heading mk02z
 <!-- mk03z
a  mk04z <!-- c
	    code mk05z
mk06z -->
## Heading mk07z
    <div>
<!DOCTYPE html>
@@end
@@doc 01383 safe reads-hidden=mk03z
 </details>
    code mk01z
<!--
<!-- mk02z -->
<?php mk03z ?>
## Heading mk04z
 <!DOCTYPE html>
<!DOCTYPE html>
   <!DOCTYPE html>
    text mk05z
  <p>
```
@@cut
 </details>
    code mk01z


<?php mk03z ?>
## Heading mk04z
 <!DOCTYPE html>
<!DOCTYPE html>
   <!DOCTYPE html>
    text mk05z
  <p>
```
@@end
@@doc 01483 safe reads-hidden=mk07z,mk08z

mk01z <!-- x -->
mk02z</div>
text mk03z
<!-- a --> mk04z
   mk05z -->
   <div>
    mk06z <!--
  <!---->

> <!-- mk07z
<!-- --> <!-- mk08z
@@cut

mk01z 
mk02z</div>
text mk03z
 mk04z
   mk05z -->
   <div>
    mk06z <!--
  

> <!-- mk07z
 <!-- mk08z
@@end
@@doc 01570 safe reads-hidden=mk02z,mk03z,mk07z,mk08z
mk01z <!-- x -->
    <?php mk02z ?>
> <!-- mk03z
a <!-- b --> mk04z <!-- c
<div>mk05z</div>
    a <!-- b --> mk06z <!-- c
    code mk07z
```
mk08z <!-- x -->
   ```
<div>
mk09z <!-- -->
@@cut
mk01z 
    <?php mk02z ?>
> <!-- mk03z
a  mk04z <!-- c
<div>mk05z</div>
    a  mk06z <!-- c
    code mk07z
```
mk08z 
   ```
<div>
mk09z 
@@end
@@doc 01890 safe reads-hidden=mk07z,mk08z
1. numbered mk01z
    - nested mk02z
- [ ] AC1 — mk03z
	<div>mk04z</div>
mk05z</div>
<div>
</div>
    <!---->
text mk06z
	<!-- mk07z
- item mk08z
<!--
@@cut
1. numbered mk01z
    - nested mk02z
- [ ] AC1 — mk03z
	<div>mk04z</div>
mk05z</div>
<div>
</div>
    
text mk06z
	<!-- mk07z
- item mk08z

@@end
@@doc 01895 safe reads-hidden=mk02z,mk03z,mk04z,mk05z,mk09z
   ## Heading mk01z
<!-- --> <!-- mk02z
   - nested mk03z
mk04z</div>
 mk05z -->
<!-- mk06z -->
* star mk07z
more text mk08z
<?php mk09z ?>
	```
@@cut
   ## Heading mk01z
 <!-- mk02z
   - nested mk03z
mk04z</div>
 mk05z -->

* star mk07z
more text mk08z
<?php mk09z ?>
	```
@@end
@@doc 02029 safe reads-hidden=mk01z
 <?php mk01z ?>
~~~
	1. numbered mk02z
```
> -->
text mk03z
a <!-- b --> mk04z <!-- c
    code mk05z
	mk06z <!-- x -->
<!-- mk07z
<span>mk08z</span>
<!-- a --> mk09z
@@cut
 <?php mk01z ?>
~~~
	1. numbered mk02z
```
> -->
text mk03z
a <!-- b --> mk04z <!-- c
    code mk05z
	mk06z <!-- x -->
<!-- mk07z
<span>mk08z</span>
<!-- a --> mk09z
@@end
@@doc 02049 safe reads-hidden=mk02z,mk03z,mk04z,mk06z,mk07z,mk08z
    <!-- mk01z -->

<!-- --> <!-- mk02z
  - nested mk03z
</div>
    more text mk04z
<!DOCTYPE html>
	<!-- a --> mk05z
> <!-- mk06z
	* star mk07z
mk08z <!-- x -->
@@cut
    <!-- mk01z -->

 <!-- mk02z
  - nested mk03z
</div>
    more text mk04z
<!DOCTYPE html>
	 mk05z
> <!-- mk06z
	* star mk07z
mk08z 
@@end
@@doc 02150 safe reads-hidden=mk02z,mk09z
<p>
<div>mk01z</div>
<?php mk02z ?>
mk03z</div>
1. numbered mk04z
<span>mk05z</span>
	text mk06z
	mk07z</div>
* star mk08z
<!-- --> <!-- mk09z
<!---->
<p>
@@cut
<p>
<div>mk01z</div>
<?php mk02z ?>
mk03z</div>
1. numbered mk04z
<span>mk05z</span>
	text mk06z
	mk07z</div>
* star mk08z
 <!-- mk09z

<p>
@@end
@@doc 02200 safe reads-hidden=mk05z,mk08z
mk01z</div>
<details>
 text mk02z
    <!-- a --> mk03z
```
   a <!-- b --> mk04z <!-- c
mk05z <!-- -->
text mk06z
	text mk07z
	<!--
text mk08z
~~~
@@cut
mk01z</div>
<details>
 text mk02z
     mk03z
```
   a  mk04z <!-- c
mk05z 
text mk06z
	text mk07z
	<!--
text mk08z
~~~
@@end
@@doc 02400 safe reads-hidden=mk04z,mk05z,mk06z,mk08z
</details>
	<div>

<details>
 mk01z <!--
    --> mk02z
<!-- mk03z
<!-- --> <!-- mk04z
 mk05z <!--
 mk06z <!-- x -->
a <!-- b --> mk07z <!-- c
  - nested mk08z
@@cut
</details>
	<div>

<details>
 mk01z <!--
    --> mk02z

 <!-- mk04z
 mk05z <!--
 mk06z 
a  mk07z <!-- c
  - nested mk08z
@@end
@@doc 02485 safe reads-hidden=mk07z
    <details>
mk01z -->
a <!-- b --> mk02z <!-- c
<div>
mk03z</div>

<!-- mk04z
  mk05z <!-- x -->
    > -->
a <!-- b --> mk06z <!-- c
   </div>
  <!-- --> <!-- mk07z
@@cut
    <details>
mk01z -->
a  mk02z <!-- c
<div>
mk03z</div>



    > -->
a  mk06z <!-- c
   </div>
   <!-- mk07z
@@end
@@doc 02497 safe reads-hidden=mk05z,mk06z,mk07z,mk08z,mk09z
<!-- mk01z
</div>
- [ ] AC1 — mk02z
```
* star mk03z
> <!-- mk04z
    <!-- --> <!-- mk05z
    <!-- mk06z
- item mk07z
- item mk08z
   <!-- --> <!-- mk09z
<details>
@@cut






 <!-- mk05z
    <!-- mk06z
- item mk07z
- item mk08z
    <!-- mk09z
<details>
@@end
@@doc 02519 safe reads-hidden=mk01z,mk02z
  > <!-- mk01z
-->
more text mk02z
a <!-- b --> mk03z <!-- c
> -->
  --> mk04z
--> mk05z
* star mk06z
 <div>
    code mk07z
text mk08z
mk09z -->
@@cut
  > <!-- mk01z
-->
more text mk02z
a  mk03z <!-- c
> -->
  --> mk04z
--> mk05z
* star mk06z
 <div>
    code mk07z
text mk08z
mk09z -->
@@end
@@doc 02664 safe reads-hidden=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
<!-- --> <!-- mk01z
-->
> -->
--> mk02z
    - [ ] AC1 — mk03z
- [ ] AC1 — mk04z
~~~
<!DOCTYPE html>
<!--
mk05z <!-- x -->
    <div>mk06z</div>

@@cut
 <!-- mk01z
-->
> -->
--> mk02z
    - [ ] AC1 — mk03z
- [ ] AC1 — mk04z
~~~
<!DOCTYPE html>
<!--
mk05z <!-- x -->
    <div>mk06z</div>

@@end
@@doc 02730 safe reads-hidden=mk02z,mk03z,mk07z
<div>mk01z</div>
	> <!-- mk02z
mk03z <!--
    ```
<!---->
	<td>mk04z
 <!--
mk05z <!-- -->
> quoted mk06z
	<!--
mk07z <!-- x -->
</div>
@@cut
<div>mk01z</div>
	> <!-- mk02z
mk03z <!--
    ```

	<td>mk04z
 

> quoted mk06z
	<!--
mk07z 
</div>
@@end
COMMENT_CUT_ORACLE_ROWS
}

# _cco_empty_rows — the empty-comment case's rows, chosen by the oracle's second selector from one run cut before and
# after the cut closed an empty comment (the case's header says what a row is). Never edited by hand: regenerate them.
_cco_empty_rows() {
  cat <<'COMMENT_CUT_EMPTY_ROWS'
@@doc 00022 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z
<!-->
	text mk01z
   ```
    code mk02z
<!-- mk03z -->
<!-- mk04z -->
1. numbered mk05z
> quoted mk06z
mk07z -->
<!---->

* star mk08z
@@end
@@doc 00058 shown=mk01z,mk02z,mk04z,mk05z
   <!-->
    mk01z <!-- -->
   <!DOCTYPE html>
<details>
    <details>
<span>mk02z</span>
<!-- mk03z -->

</div>
1. numbered mk04z
    code mk05z
<!--
@@end
@@doc 00061 shown=mk04z,mk05z
<p>
> -->
-->
   <!--
<td>mk01z
    code mk02z
text mk03z
	a <!-- b --> mk04z <!-- c
<div>
   <!-->
    <div>mk05z</div>
@@end
@@doc 00070 shown=mk01z,mk02z,mk03z,mk05z,mk07z
<!-->
text mk01z
a <!-- b --> mk02z <!-- c
mk03z</div>
<details>
<!-- mk04z -->
-->
<span>mk05z</span>
<!-- mk06z -->
    ```
    ~~~
<td>mk07z
@@end
@@doc 00103 shown=mk03z,mk04z,mk06z,mk07z
<?php mk01z ?>
<!-- mk02z

-->
  --> mk03z
<!-- a --> mk04z
<!-- mk05z
> -->
<!---->
<!-->
 more text mk06z
text mk07z
@@end
@@doc 00141 shown=mk01z,mk02z,mk03z,mk05z
   </div>
mk01z <!-- -->
- item mk02z
mk03z -->
<!-- mk04z -->
</details>
 <p>
<div>
<!-->
text mk05z
    <?php mk06z ?>
```
@@end
@@doc 00403 shown=mk01z,mk02z,mk05z,mk06z,mk07z,mk08z,mk09z
<div>
<td>mk01z
<!-->
mk02z <!--
	<span>mk03z</span>
mk04z -->
   text mk05z
</div>
more text mk06z
	mk07z <!-- x -->
* star mk08z
 mk09z</div>
@@end
@@doc 00532 shown=mk04z
<!-- --> <!-- mk01z
--> mk02z
<div>
text mk03z
<!-->
mk04z <!--
- item mk05z
    code mk06z
 - [ ] AC1 — mk07z
> -->

<details>
@@end
@@doc 00555 shown=mk01z,mk02z,mk03z,mk04z,mk05z
	</div>
<!-->


> quoted mk01z
mk02z <!-- x -->
	<!-- --> <!-- mk03z
mk04z <!--
</div>
   > quoted mk05z
</details>
-->
@@end
@@doc 00630 shown=mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z
   <!-- mk01z
<!---->
 <!-->
```
  - item mk02z
mk03z -->
<details>
  <!-- a --> mk04z
> <!-- mk05z
- [ ] AC1 — mk06z
* star mk07z
mk08z -->
@@end
@@doc 00792 shown=mk01z,mk02z,mk03z,mk04z
text mk01z
   - nested mk02z
<div>
<!---->
-->
<!-->
mk03z <!-- x -->
## Heading mk04z
  -->
<!-- mk05z -->
> <!-- mk06z
	> <!-- mk07z
@@end
@@doc 00913 shown=mk01z,mk02z,mk04z,mk05z
mk01z <!--
~~~
~~~
 <div>
mk02z <!--
    <span>mk03z</span>

> -->
<!-->
	mk04z <!-- -->
  - nested mk05z
<div>
@@end
@@doc 01078 shown=mk01z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
   <span>mk01z</span>
> <!-- mk02z
* star mk03z
    <!-->
<!-- a --> mk04z
mk05z <!-- -->
<span>mk06z</span>
> quoted mk07z
mk08z <!-- -->

<!-->
mk09z -->
@@end
@@doc 01447 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
- [ ] AC1 — mk01z
    code mk02z
<!-->
 <div>mk03z</div>
  - nested mk04z
- item mk05z
text mk06z
1. numbered mk07z
## Heading mk08z
<div>
    mk09z</div>
-->
@@end
@@doc 01531 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z
mk01z <!-- x -->
mk02z</div>
 mk03z <!-- x -->
<!-- a --> mk04z
<!-->
<!DOCTYPE html>
     - nested mk05z
~~~
<td>mk06z
--> mk07z
<span>mk08z</span>
@@end
@@doc 01538 shown=mk01z,mk02z,mk03z,mk04z,mk05z
      code mk01z
<details>
   <!-->
   <div>mk02z</div>
  - nested mk03z
<p>
 1. numbered mk04z
## Heading mk05z
<!--
    code mk06z
1. numbered mk07z
@@end
@@doc 01603 shown=mk02z,mk03z,mk04z,mk05z,mk06z,mk07z
<!-->

 <?php mk01z ?>
mk02z <!-- -->
</div>
mk03z <!-- -->
  text mk04z
mk05z <!-- x -->
<!---->
text mk06z
> quoted mk07z
@@end
@@doc 01812 shown=mk01z,mk02z,mk03z,mk04z,mk06z,mk07z
- item mk01z
```
```
  - [ ] AC1 — mk02z
    <div>
  - nested mk03z
<!-->
more text mk04z
<!-- mk05z -->
> -->
mk06z <!-- x -->
- item mk07z
@@end
@@doc 01830 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z
<!DOCTYPE html>
mk01z -->
mk02z <!-- x -->
    code mk03z
<div>mk04z</div>
    <p>

## Heading mk05z
<!-->
mk06z <!--
    code mk07z
@@end
@@doc 02114 shown=mk05z
<!-- mk01z
<!-- --> <!-- mk02z
- [ ] AC1 — mk03z
> <!-- mk04z
<!-->
    code mk05z
 </div>
```
<div>

> <!-- mk06z
    1. numbered mk07z
@@end
@@doc 02158 shown=mk04z
<div>
<!-- --> <!-- mk01z
1. numbered mk02z
 > -->
<!-- --> <!-- mk03z
	</details>
> -->
<!-->
</div>
mk04z <!--
	<p>
@@end
@@doc 02364 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
<!-->
    <!DOCTYPE html>
    * star mk01z
--> mk02z
 <!-->
more text mk03z
<span>mk04z</span>
--> mk05z
more text mk06z
  ```
   <div>
@@end
@@doc 02493 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk07z
 <!-->
  - nested mk01z
a <!-- b --> mk02z <!-- c
 <span>mk03z</span>
<div>
mk04z</div>
more text mk05z
<!-- mk06z
-->
	<details>
    > quoted mk07z
@@end
@@doc 02576 shown=mk01z,mk02z,mk03z
  <!-->
    > <!-- mk01z
<p>
<!-->
* star mk02z
</details>
```
  <!DOCTYPE html>
      code mk03z
</details>
@@end
COMMENT_CUT_EMPTY_ROWS
}

# _cco_bang_rows — the bang case's rows, chosen by the second selector, given the pattern '--!>', from a run that adds
# '--!>' fragments, cut before and after the cut closed a comment there. Never edited by hand: regenerate them.
_cco_bang_rows() {
  cat <<'COMMENT_CUT_BANG_ROWS'
@@doc 00109 shown=mk01z,mk02z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
text mk01z
<!----!> mk02z
<!-- mk03z -->
more text mk04z
~~~
* star mk05z
<details>
<!-->
> <!-- mk06z
<!-- a --> mk07z
  1. numbered mk08z
 mk09z</div>
@@end
@@doc 00115 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk09z,mk10z
  <p>
* star mk01z
  mk02z <!--
 a <!-- b --> mk03z <!-- c
 --!> mk04z
a <!-- b --!> mk05z -->
  - nested mk06z
mk07z <!-- x -->
	<?php mk08z ?>
1. numbered mk09z
* star mk10z
@@end
@@doc 00288 shown=mk01z,mk02z,mk04z,mk05z,mk06z,mk08z
more text mk01z
a <!-- b --!> mk02z -->
<!-- mk03z -->
 > -->
	  - nested mk04z
  a <!-- b --> mk05z <!-- c
mk06z <!--
<div>
<?php mk07z ?>
> quoted mk08z
</details>
   <div>
@@end
@@doc 00355 shown=mk01z,mk02z,mk03z,mk04z,mk05z
<!---->
<td>mk01z
mk02z <!--
a <!-- b --> mk03z <!-- c
	```
a <!-- b --!> mk04z -->
```
<!---->
   ```
~~~
mk05z <!-- x -->
   <details>
@@end
@@doc 00389 shown=mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
<!--!> mk01z
	mk02z --!>
mk03z</div>
```
 <details>
    mk04z <!--
	x <!-- y --!> mk05z
mk06z <!-- x -->
mk07z -->
1. numbered mk08z
<!----!> mk09z
  > -->
@@end
@@doc 00396 shown=mk03z,mk04z,mk05z,mk07z,mk08z,mk09z
<!-- --> <!-- mk01z
 more text mk02z
<!-- a --!> mk03z <!-- c
--!> mk04z
text mk05z
	<!-- mk06z -->
    mk07z <!-- -->
	text mk08z
<!-->
* star mk09z
<!-- mk10z --!>
@@end
@@doc 00413 shown=mk01z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z,mk10z
    --> mk01z
<!---!> mk02z
```
<!----!> mk03z
  - nested mk04z
  <!---->
    x <!-- y --!> mk05z
<div>mk06z</div>
    code mk07z
* star mk08z
    mk09z <!-- x -->
--!> mk10z
@@end
@@doc 00736 shown=mk02z,mk03z,mk04z,mk05z,mk06z
</details>
 <!-- --> <!-- mk01z
> -->
  --> mk02z
	~~~
a <!-- b --!> mk03z -->
  a <!-- b --!> mk04z -->
<!DOCTYPE html>
mk05z -->
~~~
    mk06z -->
</details>
@@end
@@doc 00887 shown=mk01z,mk02z,mk03z,mk05z,mk06z,mk07z,mk08z,mk09z
  ## Heading mk01z
    mk02z</div>
mk03z</div>
<!-- mk04z -->
<!---->
    <div>mk05z</div>
   <!-- x --!> mk06z
  mk07z -->
	mk08z <!-- x -->
x <!-- y --!> mk09z
@@end
@@doc 00968 shown=mk01z,mk02z,mk04z,mk06z,mk08z,mk09z
</div>
<span>mk01z</span>
  <!-- x --!> mk02z
<!-- mk03z
-->
- item mk04z
<?php mk05z ?>
 <!-- a --!> mk06z <!-- c
mk07z <!-- -->
--!> mk08z
```
<td>mk09z
@@end
@@doc 01027 shown=mk01z,mk03z,mk04z,mk05z,mk06z,mk07z
<p>
<!-- a --!> mk01z <!-- c
<!--
mk02z <!-- x -->
 * star mk03z
--> mk04z
- [ ] AC1 — mk05z
      code mk06z
> quoted mk07z
<!-- --> <!-- mk08z
    code mk09z

@@end
@@doc 01052 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z,mk10z
  <!DOCTYPE html>
<!---->
    mk01z --!>
1. numbered mk02z
    mk03z -->
    <td>mk04z
mk05z <!-- -->
  --> mk06z
<!----!> mk07z
      code mk08z
mk09z --!>
1. numbered mk10z
@@end
@@doc 01151 shown=mk02z,mk03z,mk04z,mk05z,mk06z,mk07z
<!--!> mk01z
<!-- x --!> mk02z
x <!-- y --!> mk03z
<div>
* star mk04z
--> mk05z
	<!-- x --!> mk06z
<div>
    <details>
    > -->
> quoted mk07z
```
@@end
@@doc 01299 shown=mk01z,mk03z,mk05z,mk07z
a <!-- b --> mk01z <!-- c
 mk02z <!-- x -->
<div>
a <!-- b --> mk03z <!-- c
<div>mk04z</div>
   <!-- x --!> mk05z
 <?php mk06z ?>
 </details>
   a <!-- b --!> mk07z -->
<!DOCTYPE html>
<!--!> mk08z
## Heading mk09z
@@end
@@doc 01373 shown=mk01z,mk02z,mk03z,mk05z,mk06z,mk09z,mk10z
</div>
<!-- x --!> mk01z
   mk02z</div>
--!> mk03z
<!--!> mk04z
 a <!-- b --!> mk05z -->
text mk06z
    <!-- --> <!-- mk07z
mk08z --!>
  <div>
mk09z <!--
<!--!> mk10z
@@end
@@doc 01478 shown=mk01z,mk02z,mk06z,mk07z,mk08z,mk09z
    <div>
-->
mk01z</div>
<div>
<span>mk02z</span>
    <!--!> mk03z
text mk04z
mk05z --!>
text mk06z
<!----!> mk07z
   --!> mk08z
	* star mk09z
@@end
@@doc 01575 shown=mk01z,mk02z,mk05z,mk06z,mk07z
<!-- x --!> mk01z
	<!-->
<div>
text mk02z
> -->
<?php mk03z ?>
> <!-- mk04z
	--> mk05z
    code mk06z
   <!-->
   a <!-- b --!> mk07z -->
   <!---!> mk08z
@@end
@@doc 01589 shown=mk01z,mk09z
    <!-->
* star mk01z
    <!-- mk02z
<!-->
<!---!> mk03z
text mk04z
## Heading mk05z
<!-- --> <!-- mk06z
text mk07z
  text mk08z
<!--!> mk09z
    ```
@@end
@@doc 01634 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk08z
<div>
<!DOCTYPE html>
<!-- x --!> mk01z
~~~
  <!-- x --!> mk02z
<!---->
	- item mk03z
<!-- x --!> mk04z
 text mk05z
  <!---!> mk06z
mk07z <!-- -->
mk08z -->
@@end
@@doc 01688 shown=mk02z,mk03z,mk04z,mk05z,mk07z,mk08z,mk09z
<!-- mk01z --!>
1. numbered mk02z
<!-->
  - item mk03z
 <!-- x --!> mk04z
x <!-- y --!> mk05z
<!--!> mk06z
x <!-- y --!> mk07z
  - nested mk08z
   <!---->
a <!-- b --!> mk09z -->
-->
@@end
@@doc 01914 shown=mk01z,mk02z,mk03z,mk07z,mk08z,mk09z,mk10z
 --!> mk01z
  <!-- a --!> mk02z <!-- c
<!-- a --!> mk03z <!-- c
<!-- mk04z
	</div>
```
  - nested mk05z
  <!-- mk06z -->
	> quoted mk07z
1. numbered mk08z
--!> mk09z
<span>mk10z</span>
@@end
@@doc 02119 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z

   mk01z -->
<div>mk02z</div>
--> mk03z
<td>mk04z
   <!----!> mk05z
   <td>mk06z
```
      code mk07z
<!---!> mk08z
  ```
text mk09z
@@end
@@doc 02122 shown=mk01z,mk02z,mk05z,mk06z,mk08z,mk09z
<!----!> mk01z
 <p>
<!-- a --!> mk02z <!-- c
  <!---->

<!-- --> <!-- mk03z
   mk04z <!-- -->
      - nested mk05z
    a <!-- b --> mk06z <!-- c
 mk07z <!-- x -->
--!> mk08z
> quoted mk09z
@@end
@@doc 02698 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk09z
mk01z</div>
	## Heading mk02z
a <!-- b --> mk03z <!-- c
    a <!-- b --!> mk04z -->
</div>
	x <!-- y --!> mk05z
 mk06z <!--
</details>
> <!-- mk07z
	mk08z <!--
--> mk09z
<?php mk10z ?>
@@end
COMMENT_CUT_BANG_ROWS
}

# _cco_code_rows — the indented-code case's rows, chosen by the oracle's second selector from its two runs (the second's
# ids prefixed 'b'), each cut before and after the cut read indented code. Never edited by hand: regenerate them.
_cco_code_rows() {
  cat <<'COMMENT_CUT_CODE_ROWS'
@@doc 00049 shown=mk01z,mk02z,mk03z,mk04z,mk05z
<p>

    <!-- mk01z -->
- item mk02z
~~~
<!-->
mk03z <!--
  - nested mk04z
1. numbered mk05z
-->
   </div>
@@end
@@doc 00066 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
    <!-- mk01z -->
<div>mk02z</div>
<div>
 ```
<div>
mk03z -->
```
 <div>
  text mk04z
<td>mk05z
text mk06z
@@end
@@doc 00375 shown=mk01z

    <!-- mk01z -->
	<p>
```
@@end
@@doc 00731 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
	mk01z <!-- x -->
    <!-- mk02z -->
   ```
<!-->
<!-- mk03z -->
mk04z</div>
more text mk05z
> <!-- mk06z
<details>
- [ ] AC1 — mk07z
## Heading mk08z
    mk09z</div>
@@end
@@doc 00804 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
a <!-- b --> mk01z <!-- c
    <div>
	<!-->

    <?php mk02z ?>
	<!-- mk03z -->
	mk04z <!-- x -->
mk05z -->

- item mk06z
<?php mk07z ?>
@@end
@@doc 00894 shown=mk02z
<!-- mk01z
<!-->
    <!-- mk02z -->
@@end
@@doc 01305 shown=mk01z,mk02z,mk03z,mk04z
	<!-- mk01z -->
mk02z <!--
mk03z <!--
<!DOCTYPE html>
<!---->

mk04z</div>
@@end
@@doc 01338 shown=mk01z,mk02z,mk03z
    <!-- mk01z -->
- [ ] AC1 — mk02z
   </details>
</div>
<div>
- item mk03z
@@end
@@doc 01344 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z
</div>
--> mk01z

<!-- a --> mk02z
	<!-- mk03z -->
    a <!-- b --> mk04z <!-- c
<!-- a --> mk05z
```
 mk06z -->
## Heading mk07z
 <div>
  <div>mk08z</div>
@@end
@@doc 01473 shown=mk01z,mk02z,mk03z,mk04z,mk05z
    <!-- mk01z -->
    code mk02z
    <!-- --> <!-- mk03z
<div>
</details>
   <p>
   <p>
<div>
text mk04z
<!-- a --> mk05z
@@end
@@doc 01664 shown=mk01z,mk02z,mk03z,mk05z

	<!-- mk01z -->
    <!-- mk02z
</div>
- [ ] AC1 — mk03z
<!-- mk04z -->
<div>mk05z</div>
~~~
~~~
<!-->
<!-- mk06z -->
~~~
@@end
@@doc 02049 shown=mk01z,mk05z
    <!-- mk01z -->

<!-- --> <!-- mk02z
  - nested mk03z
</div>
    more text mk04z
<!DOCTYPE html>
	<!-- a --> mk05z
> <!-- mk06z
	* star mk07z
mk08z <!-- x -->
@@end
@@doc 02342 shown=mk01z,mk02z,mk03z
	<!-- mk01z -->
   text mk02z
> quoted mk03z
<!DOCTYPE html>
@@end
@@doc 02713 shown=mk01z,mk02z,mk03z
<!DOCTYPE html>
    <!-- mk01z -->
--> mk02z
	  - nested mk03z
> <!-- mk04z
 text mk05z
<!--
@@end
@@doc 02822 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk07z,mk08z,mk09z
    <!-- mk01z -->
<div>mk02z</div>
<!-->
mk03z -->
   mk04z <!-- x -->
- item mk05z
<!-- mk06z -->
<span>mk07z</span>
text mk08z
    <!-->
  - nested mk09z

@@end
@@doc 02892 shown=mk01z,mk02z,mk03z,mk04z,mk05z
<p>
<!---->

	<!-- mk01z -->
- [ ] AC1 — mk02z
* star mk03z
more text mk04z
mk05z <!-- -->
> <!-- mk06z
> <!-- mk07z
<!-- mk08z
<!--
@@end
@@doc 02903 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z,mk07z

    <!-- mk01z -->
text mk02z
</details>
    ```
> quoted mk03z
        code mk04z
> quoted mk05z
<span>mk06z</span>
 -->
<td>mk07z
@@end
@@doc b00550 shown=mk01z,mk02z,mk04z,mk05z
	mk01z <!-- x -->
x <!-- y --!> mk02z
<div>
  <!DOCTYPE html>
<details>
<!-- mk03z --!>

<span>mk04z</span>

	<!-- mk05z -->
@@end
@@doc b00711 shown=mk01z,mk02z,mk03z,mk04z,mk05z
> -->
<!----!> mk01z
a <!-- b --!> mk02z -->
     code mk03z
	<!-- mk04z -->
mk05z <!-- -->
@@end
@@doc b00811 shown=mk01z,mk02z,mk03z,mk04z
	text mk01z
    code mk02z
	<!-- mk03z -->

<!-->
mk04z --!>
<div>
@@end
@@doc b00986 shown=mk01z,mk02z,mk03z,mk07z,mk08z
--!> mk01z
 - item mk02z
<!---->
    <!-- mk03z -->
  > <!-- mk04z
<span>mk05z</span>
mk06z <!-- -->
mk07z <!--

* star mk08z
@@end
@@doc b01081 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
	<!-- mk01z -->
<div>
<!-->
<details>
mk02z --!>
  <!-->
- item mk03z
<span>mk04z</span>
* star mk05z
<!-- x --!> mk06z
<div>
 <!---->
@@end
@@doc b01934 shown=mk01z,mk02z,mk03z,mk04z
    code mk01z
	<!-- mk02z -->
a <!-- b --> mk03z <!-- c


- item mk04z
 <!---->
@@end
@@doc b02421 shown=mk01z,mk03z
    <!-- mk01z -->
 <!--!> mk02z
<details>

   <details>
	a <!-- b --> mk03z <!-- c
```
<td>mk04z
## Heading mk05z
mk06z <!-- -->
@@end
@@doc b02968 shown=mk01z,mk02z,mk03z
    <!-- mk01z -->
<!-- x --!> mk02z
- [ ] AC1 — mk03z
~~~
> <!-- mk04z
<!DOCTYPE html>
  mk05z -->
<!--
<!-- --> <!-- mk06z
~~~
<!----!> mk07z
@@end
COMMENT_CUT_CODE_ROWS
}

# _cco_block_rows — the fifth case's rows: 'h-' rows written by hand (their shown markers from markdown-it), 's<seed>'
# rows taken from the generator's runs; the record names how each was made.
_cco_block_rows() {
  cat <<'COMMENT_CUT_BLOCK_ROWS'
@@doc h-a-setext shown=mk01z,mk02z,mk03z
Para mk01z
-
    <!-- mk02z --> mk03z
@@end
@@doc h-a-setext-sp shown=mk01z,mk02z,mk03z
Para mk01z
-  
    <!-- mk02z --> mk03z
@@end
@@doc h-a-setext-item shown=mk01z,mk02z,mk03z
- a mk01z
  -
      <!-- mk02z --> mk03z
@@end
@@doc h-a-setext-quote shown=mk01z,mk02z,mk03z
> Para mk01z
> -
>     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-item shown=mk02z,mk03z
-     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-item-cont shown=mk02z,mk03z
-     code
      <!-- mk02z --> mk03z
@@end
@@doc h-b-code-item-para shown=mk01z,mk02z,mk03z
Para mk01z
-     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-ord shown=mk02z,mk03z
1.     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-ord-para shown=mk01z,mk02z,mk03z
Para mk01z
1.     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-nested shown=mk01z,mk02z,mk03z
- a mk01z
  -     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-quote shown=mk02z,mk03z
> -     <!-- mk02z --> mk03z
@@end
@@doc h-b-code-tab shown=mk02z,mk03z
-	    <!-- mk02z --> mk03z
@@end
@@doc h-c-comment-item shown=mk02z,mk03z
- <!-- a -->
      <!-- mk02z --> mk03z
@@end
@@doc h-c-pre-item shown=mk02z,mk03z
- <pre></pre>
      <!-- mk02z --> mk03z
@@end
@@doc h-c-pre-lines shown=mk02z,mk03z
- <pre>
  x
  </pre>
      <!-- mk02z --> mk03z
@@end
@@doc h-c-doctype-item shown=mk02z,mk03z
- <!DOCTYPE html>
      <!-- mk02z --> mk03z
@@end
@@doc h-c-comment-nested shown=mk02z,mk03z
- - <!-- a -->
        <!-- mk02z --> mk03z
@@end
@@doc h-c-comment-quote-item shown=mk02z,mk03z
> - <!-- a -->
>       <!-- mk02z --> mk03z
@@end
@@doc h-d-div-quote shown=mk02z,mk03z
> <div>
    <!-- mk02z --> mk03z
@@end
@@doc h-d-div-quote2 shown=mk02z,mk03z
> > <div>
>     <!-- mk02z --> mk03z
@@end
@@doc h-d-pre-quote shown=mk02z,mk03z
> <pre>
    <!-- mk02z --> mk03z
@@end
@@doc h-e-div-fence shown=mk02z,mk03z
<div>
```

```
<!-- mk02z --> mk03z
```
@@end
@@doc h-e-div-fence2 shown=mk02z,mk03z
<div>
~~~

<!-- mk01z --> a
~~~
<!-- mk02z --> mk03z
@@end
@@doc h-e-div-item shown=mk02z,mk03z
<div>
- x

    <!-- mk02z --> mk03z
@@end
@@doc h-e-pre-fence shown=mk02z,mk03z
<pre>
```
</pre>
<!-- mk01z --> a
```
    <!-- mk02z --> mk03z
@@end
@@doc h-f-empty-blank shown=mk01z,mk02z,mk03z
Para mk01z

*

    <!-- mk02z --> mk03z
@@end
@@doc h-f-item-empty-blank shown=mk01z,mk02z,mk03z
- a mk01z
*

    <!-- mk02z --> mk03z
@@end
@@doc h-f-empty-one shown=mk02z,mk03z
1.

    <!-- mk02z --> mk03z
@@end
@@doc h-f-empty-quote shown=mk02z,mk03z
> *
>
>     <!-- mk02z --> mk03z
@@end
@@doc h-f-empty-nested shown=mk02z,mk03z
- a

  *

      <!-- mk02z --> mk03z
@@end
@@doc h-f-empty-blank2 shown=mk02z,mk03z
*


    <!-- mk02z --> mk03z
@@end
@@doc h-f-two-empty shown=mk02z,mk03z
*
*

    <!-- mk02z --> mk03z
@@end
@@doc h-l-lazy-blank-6 shown=mk01z,mk02z,mk03z
- a mk01z
b

      <!-- mk02z --> mk03z
@@end
@@doc h-l-lazy-td-fence shown=mk01z,mk02z,mk03z
1. a mk01z
b
   <td>
```
<!-- mk02z --> mk03z
@@end
@@doc h-q-para-quote-code shown=mk01z,mk02z,mk03z
Para mk01z
>     <!-- mk02z --> mk03z
@@end
@@doc h-q-quote-quote shown=mk01z,mk02z,mk03z
> a mk01z
> >     <!-- mk02z --> mk03z
@@end
@@doc h-o-ord2-cont-blank shown=mk01z,mk02z,mk03z
Para mk01z
2. x

    <!-- mk02z --> mk03z
@@end
@@doc s777b-02196 shown=mk01z,mk02z,mk03z,mk04z,mk05z
   <!----!> mk01z
```
more text mk02z
</details>
-->
  a <!-- b --> mk03z <!-- c
```
<!-- mk04z
	<div>mk05z</div>
@@end
@@doc s777b-02971 shown=mk01z,mk03z,mk04z,mk05z,mk06z,mk07z,mk08z,mk09z
<td>mk01z
<!-- mk02z --!>
  <td>mk03z
more text mk04z
    code mk05z
> -->
1. numbered mk06z

	<!----!> mk07z
    <!-- mk08z --!>
1. numbered mk09z
@@end
@@doc s31337b-00066 shown=mk01z,mk03z,mk04z,mk05z,mk06z
-->
--!> mk01z
<div>
```

<?php mk02z ?>
<!---->
mk03z</div>
text mk04z
```
<!-- mk05z --!>
mk06z <!-- x -->
@@end
@@doc s20261222b-01289 shown=mk01z,mk02z,mk03z,mk04z,mk05z,mk06z
1. numbered mk01z
mk02z -->
   <td>mk03z
```
<p>
more text mk04z
<!--
  - nested mk05z
> quoted mk06z
@@end
@@doc s20261224-00300 shown=mk01z,mk04z,mk05z
<p>
    code mk01z
<div>
<!-- mk02z

  <!-- mk03z -->
~~~
<!-- a --> mk04z
<!-- mk05z -->
@@end
COMMENT_CUT_BLOCK_ROWS
}
