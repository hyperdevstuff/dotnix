# Upgrade DMS's stock Tab bindings to the Mango 0.19 overview commands.
#
# DMS still ships Mango's older keymap, where SUPER+Tab cycles the focus stack.
# Mango 0.19 makes SUPER+Tab the workspace overview, so an existing
# dms/binds.conf keeps the stale binding until it is rewritten. Only the exact
# stock lines are replaced, and only once: a line the user changed in DMS
# settings no longer matches and is left alone.
BEGIN {
	upgrade["bind=SUPER,Tab,focusstack,next"] = "bind=SUPER,Tab,toggleworkspaceoverview,all"
	upgrade["bind=SUPER+SHIFT,Tab,focusstack,prev"] = "bind=SUPER+SHIFT,Tab,toggleworkspaceoverview,occupied"
}

($0 in upgrade) {
	print upgrade[$0]
	next
}

{
	print
}
