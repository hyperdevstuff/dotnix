# Remove the legacy "Dotnix Mango keybinding port" block from DMS's binds.conf.
#
# Older revisions appended that block on every Home Manager activation. DMS now
# owns the file, so the block is removed once and Dotnix extras come from the
# separately sourced dotnix-binds.conf instead.
#
# ARGIND 1 is the rendered dotfiles/mango/binds.conf (current Dotnix extras).
# ARGIND 2 is the live DMS binds.conf.
#
# Block lines that the current port still owns are dropped; the new port file
# provides them. A block line for a key the port no longer owns is kept at the
# end when the live DMS file does not already bind that key, so a binding like
# SUPER,t keeps working instead of disappearing. Anything DMS appended after
# the block is preserved.
function key(line, parts, mods, n, i, id) {
	if (line !~ /^bind[lrspcn]*=/) return ""
	split(tolower(line), parts, ",")
	sub(/^bind[lrspcn]*=/, "", parts[1])
	split(parts[1], mods, "+")
	n = asort(mods)
	for (i = 1; i <= n; i++) id = id mods[i] "+"
	return id "," parts[2]
}

ARGIND == 1 {
	id = key($0)
	if (id != "") port[id] = 1
	next
}

ARGIND == 2 {
	if ($0 == "# Dotnix Mango keybinding port") {
		in_block = 1
		next
	}
	if (in_block) {
		id = key($0)
		if (id != "") {
			if (!(id in block_seen)) {
				block_seen[id] = 1
				block_order[++block_count] = id
				block_line[id] = $0
			}
			next
		}
		# A blank line is part of the generated block; a comment means DMS
		# content appended after it has started.
		if ($0 == "") next
		in_block = 0
	}
	id = key($0)
	if (id != "") present[id] = 1
	print
}

END {
	for (i = 1; i <= block_count; i++) {
		id = block_order[i]
		if ((id in port) || (id in present)) continue
		print block_line[id]
		present[id] = 1
	}
}
