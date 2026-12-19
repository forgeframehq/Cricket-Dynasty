extends RefCounted
# First-visit tips: each screen explains itself once. Settings → "Show the tips again" clears the list.

const TIPS = {
	"home": ["Welcome, coach", [
		"Continue (top right) moves the calendar on to the next thing that needs you: the auction, a match day or a message.",
		"The owner sets goals three weeks before the season starts. Meet them and confidence rises. Miss them and it falls; at zero you are sacked.",
		"The menus on the left hold your squad, plans, staff, scouting, the ground and the finances.",
		"Every league, franchise and player in Cricket Boss 2027 is made up."]],
	"auction": ["The auction", [
		"Players come up one at a time. Bid, pass, or let the AI bid for you until the next lot.",
		"Watch the purse, the squad limits and the overseas count on the right. You need at least 18 players.",
		"If another franchise leads on one of your own academy graduates, you can use your one match card to take him at that price.",
		"Players nobody buys come back cheaper on day two."]],
	"retain": ["Before the auction", [
		"In a normal year your contracts carry on. Release players here to free up purse for the auction.",
		"Every third season is a mega auction: you keep at most four players at fixed prices and everyone else goes back into the pool."]],
	"squad": ["Your squad", [
		"XI: pick the eleven and the batting order. Reserves cover injuries and rotation.",
		"Batting and Bowling: set plans for each phase. They are used whenever a match is simmed and as the starting point in a live match.",
		"Medical shows who is injured, tired or away on international duty."]],
	"match": ["Match day", [
		"Read the pitch report before the toss: some grounds turn, some seam, and dew makes bowling second harder at night.",
		"At every over break you choose the bowler, the field and each batter's approach. They stay until you change them.",
		"Next over plays one over. To over X skips ahead, and play stops by itself on a wicket, a review or a new phase."]],
	"player": ["Player ratings", [
		"Ratings run from 1 to 20 in four groups. 15 and above is shown in green.",
		"For players you don't know well you see a range. Your head scout and watching them play narrow it."]],
	"staff": ["Staff and scouting", [
		"Coaches make players improve faster in their area, the physio cuts injuries and the head scout sharpens what you know about young players' potential.",
		"Staff are paid from a separate budget that the owner sets each season; it grows with your reputation.",
		"Send your scout to a region on the Scouting tab."]],
	"owner": ["The owner", [
		"Each owner has a personality: win-now, money-minded or youth-focused. Their goals follow from it.",
		"The confidence meter moves with results and goals. If it reaches zero, you are out and other franchises may call."]],
}


static func has(sname: String) -> bool:
	return TIPS.has(sname)
