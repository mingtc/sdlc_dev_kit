# KIT-CLASS: KIT — the ONE reader of a scripts/config.sh glob array (CODE_GLOBS, TEST_GLOBS). See process/EXTRACTION.md.
#
# Sourced by every program that reads one of these arrays (derive them: grep -l glob-array.sh
# across scripts/), so none can read the same array a different way.
#
# kit_glob_array <ARRAY> <config.sh>
#   Reads `ARRAY=(` … `)` as text, never sourcing the file, and echoes one line per item. An entry is read as the
#   shell reads it: single quotes, double quotes or none, one or several on a line, a trailing comment dropped. One
#   difference: an unquoted glob is never expanded, it is the pattern itself.
#     E|<entry>   a real entry;
#     N|<entry>   an entry whose own line ends in a `# DECLARED NONE` comment — the project's "none, on
#                 purpose" for that one glob. It is not an `E` line, so no enforcing reader takes it;
#     U|<line>    a line this reader cannot give the shell's value for (an expansion, a brace list, a string left open,
#                 an indexed entry, a `#` joined to a closing quote, an assignment in another shape or after another command). None of its entries is echoed, and a line on stderr says so;
#     D           a whole-line `# DECLARED EMPTY` comment sits inside the parens — the project's
#                 "none, on purpose", which is a declaration and leaves the seam unenforced. An array
#                 whose every entry is an `N` line is declared empty the same way, and yields `D` too.
#   A file with more than one `ARRAY=(` block (two revisions of the seam read together) yields the
#   items of each in turn. Echoes nothing if the array is absent.
# LC_ALL=C: a line is read one byte at a time, and BSD awk dies when half a character meets a regex.
kit_glob_array() {
  LC_ALL=C awk -v arr="$1" -v sq="'" '
        function unread(l) {
          sub(/^[[:space:]]*/, "", l); print "U|" l; nu++
          print "scripts/config.sh " arr ": this line is not read, so nothing on that line is enforced: " l "\n  Next: write each entry as a plain quoted glob, for example " sq "src/*" sq " (no expansion, no brace list, one string on one line, a space before a # comment)." | "cat 1>&2"
        }
        function endword() { if (inw && w != "") item[++n] = w; w = ""; inw = 0 }
        # read_line(<text>, <the whole line>) — the entries on one line; returns 1 when an unquoted `)` closes the array, with what follows it in tail.
        function read_line(s, whole,   i, c, q, bad, closed, cm, none) {
          n = 0; w = ""; inw = 0; q = ""; bad = 0; closed = 0; cm = ""; tail = ""
          for (i = 1; i <= length(s); i++) {
            c = substr(s, i, 1)
            if (q == sq) { if (c == sq) q = ""; else w = w c; continue }
            if (c == "$" || c == "`") { bad = 1; continue }
            if (c == "\\") {
              if (q == "" || index("\\\"$`", substr(s, i + 1, 1))) c = substr(s, ++i, 1)
              if (c == "") bad = 1
              w = w c; inw = 1; continue
            }
            if (q != "") { if (c == q) q = ""; else w = w c; continue }
            if (c == sq || c == "\"") { q = c; inw = 1; continue }
            if (c == "#" && inw && index("\"" sq, substr(s, i - 1, 1))) bad = 1   # joined to the closing quote: the shell takes it into the entry, a reader for a comment
            if (c ~ /[[:space:]]/) { endword(); continue }
            if (c == "#" && !inw) { cm = substr(s, i); break }
            if (c == ")") { closed = 1; tail = substr(s, i + 1); break }
            if (c == "=" && w ~ /^\[[^]]*\][+]?$/) bad = 1
            if (index("{(;&|<>", c)) bad = 1
            w = w c; inw = 1
          }
          endword()
          if (bad || q != "") { unread(whole); return closed }
          if (n == 0 && cm ~ /^#[[:space:]]*DECLARED EMPTY([^A-Za-z0-9_]|$)/) print "D"
          none = (cm ~ /#[[:space:]]*DECLARED NONE([^A-Za-z0-9_]|$)/)
          for (i = 1; i <= n; i++) { if (none) { print "N|" item[i]; nn++ } else { print "E|" item[i]; ne++ } }
          return closed
        }
        BEGIN { open_re = "^[[:space:]]*" arr "[+]?=[(]"
                other_re = "(^|[^A-Za-z0-9_])" arr "([[][^]]*[]])?[+]?=" }
        # stray(<text>) — an assignment of the array anywhere else on a line, a comment left out.
        function stray(t) { sub(/(^|[[:space:]])#.*$/, "", t); if (t ~ other_re) unread($0) }
        in_arr && /^\)/ { in_arr = 0; stray(substr($0, 2)); next }
        in_arr { if (read_line($0, $0)) { in_arr = 0; stray(tail) } next }
        match($0, open_re) { in_arr = !read_line(substr($0, RSTART + RLENGTH), $0); if (!in_arr) stray(tail); next }
        { stray($0) }
        END { if (nn > 0 && ne == 0 && nu == 0) print "D" }
  ' "$2"
}
