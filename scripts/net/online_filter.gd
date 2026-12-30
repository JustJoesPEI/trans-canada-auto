class_name OnlineFilter
extends RefCounted
## What other players type (names and chat), kept fit to read: slurs are
## starred out for everyone, always, and can't be in a name; swearing can't
## be in a name either, and is starred out in chat for players who've asked
## (OnlineSettings.hide_swearing, on to start). Spelled-round versions
## (sh1t, a$$) are caught by reading digits and symbols as the letters they
## stand in for.
##
## A short list on purpose: the server's log of chat (journalctl -u
## tca-server) and its ban list (docs/online.md) are for the rest.

## Never shown, never in a name. Stems: "fag" catches "faggot".
const SLURS := ["nigger", "nigga", "faggot", "fag", "retard", "tranny", "chink", "spic", "kike", "wetback", "paki", "dyke", "gook", "coon"]
## Not in a name; starred in chat for those who'd rather.
const SWEARS := ["fuck", "shit", "cunt", "bitch", "asshole", "bastard", "dick", "cock", "pussy", "whore", "slut", "twat", "wank", "prick", "piss", "bollocks", "arse", "damn", "hitler", "nazi", "rape", "porn", "penis", "vagina", "sex"]

## Caught even run into other letters, in a name.
const STRONG := ["fuck", "shit", "cunt", "nigg", "fagg", "retard", "tranny", "kike", "hitler", "nazi"]

const _LEET := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s", "!": "i", "|": "i", "+": "t"}


## Letters only, digits and symbols read as the letters they stand in for.
static func plain(text: String) -> String:
	var out := ""
	for ch in text.to_lower():
		if _LEET.has(ch):
			out += _LEET[ch]
		elif ch >= "a" and ch <= "z":
			out += ch
	return out


## True if a name is fit for a name tag: no slurs or swearing, in a word
## of it or (the worst) run together or spelled round. ("Dickson" and
## "Grapefruit" are fine; "xXfuckXx" isn't.)
static func name_ok(n: String) -> bool:
	if mask(n, SLURS + SWEARS) != n:
		return false
	var p := plain(n)
	for w: String in STRONG:
		if p.contains(w):
			return false
	return true


## A line of chat with every word that is or holds one of `words` starred.
static func mask(text: String, words: Array) -> String:
	var parts := text.split(" ")
	for i in parts.size():
		var p := plain(parts[i])
		if p.length() < 3:
			continue
		for w: String in words:
			# A short one only as the whole word (or its plural: "cocks",
			# not "Hitchcock", "spicy" or "Arsenal"), a long one anywhere in
			# the word, the worst anywhere at all.
			if (w.length() <= 4 and (p == w or p == w + "s")) or (w.length() > 4 and p.contains(w)) or (STRONG.has(w) and p.contains(w)):
				parts[i] = _star(parts[i])
				break
	return " ".join(parts)


## The word's letters starred, its punctuation kept ("fuck," -> "****,").
static func _star(word: String) -> String:
	var out := ""
	var letters := word.length()
	while letters > 0 and ".,;:?)\"'".contains(word[letters - 1]):
		letters -= 1
	for i in word.length():
		out += "*" if i < letters else word[i]
	return out


## What everyone sees of a line of chat (the server's pass: slurs gone).
static func for_everyone(text: String) -> String:
	return mask(text, SLURS)


## What this player sees, with swearing starred if they've asked.
static func for_me(text: String, hide_swearing: bool) -> String:
	return mask(text, SWEARS) if hide_swearing else text
