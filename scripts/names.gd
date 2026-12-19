extends RefCounted
# Name pools for generated players, franchises and leagues. Everything here is made up: no real franchise
# name is ever built (the nickname pool leaves out every word a real T20 side uses), and a short list of
# famous players' full names is refused when a generated name happens to match one.

const NATS = {
	# nation: [weight in the world player pool, first names, last names]
	"India": [26, ["Aarav", "Rohan", "Kunal", "Siddharth", "Aditya", "Varun", "Nikhil", "Pranav", "Rahul", "Arjun", "Karan", "Vivek", "Anirudh", "Tanmay", "Yash", "Harsh", "Dev", "Ishaan", "Manav", "Sameer", "Abhinav", "Chirag", "Dhruv", "Gautam", "Hemant", "Jatin", "Kartik", "Lakshay", "Mihir", "Naveen", "Omkar", "Parth", "Raghav", "Sahil", "Tushar", "Uday", "Vikrant", "Akash", "Ritesh", "Sanjay", "Mayank", "Shreyas", "Ajinkya", "Deepak", "Vinay", "Rajat", "Ankit", "Saurav", "Pradeep", "Arvind"],
		["Mehta", "Iyer", "Nair", "Reddy", "Kulkarni", "Desai", "Joshi", "Patil", "Rao", "Chauhan", "Bhatt", "Saxena", "Mishra", "Pandey", "Tiwari", "Verma", "Kapoor", "Malhotra", "Bose", "Banerjee", "Ghosh", "Menon", "Pillai", "Shetty", "Hegde", "Kamath", "Naidu", "Sethi", "Ahuja", "Bajwa", "Gill", "Sandhu", "Dhillon", "Grewal", "Rathore", "Shekhawat", "Thakur", "Chaudhary", "Yadav", "Pawar", "Jadhav", "Gaikwad", "Bhosale", "Kadam", "Mane", "Shinde", "Rane", "Sawant", "Agarwal", "Goyal", "Bansal", "Mittal", "Trivedi", "Dubey", "Shukla", "Awasthi", "Rawat", "Negi", "Bisht", "Kohli"]],
	"Pakistan": [8, ["Hamza", "Bilal", "Usman", "Fahad", "Zain", "Ali", "Hasan", "Saad", "Faisal", "Imran", "Junaid", "Kamran", "Waqas", "Asad", "Danish", "Ehsan", "Ahmed", "Talha", "Haris", "Arsalan", "Owais", "Rizwan", "Sohail", "Tariq", "Zeeshan"],
		["Qureshi", "Siddiqui", "Malik", "Chaudhry", "Butt", "Mirza", "Abbasi", "Hashmi", "Sheikh", "Durrani", "Khattak", "Afridi", "Niazi", "Rana", "Gondal", "Cheema", "Warraich", "Bhatti", "Lodhi", "Jatoi", "Memon", "Baloch", "Paracha", "Zaidi", "Rizvi"]],
	"Sri Lanka": [5, ["Kasun", "Dinesh", "Lahiru", "Chamara", "Nuwan", "Isuru", "Dasun", "Pathum", "Kavindu", "Sahan", "Tharindu", "Asitha", "Ramesh", "Chathura", "Supun"],
		["Perera", "Fernando", "Silva", "Jayasuriya", "Bandara", "Wickrama", "Dissanayake", "Rathnayake", "Gunasekara", "Herath", "Weerasinghe", "Liyanage", "Kumara", "Senanayake", "Ekanayake"]],
	"Bangladesh": [4, ["Tanvir", "Rakib", "Mahfuz", "Sabbir", "Nayeem", "Arif", "Jubair", "Rifat", "Sohan", "Imon", "Rashed", "Ashik"],
		["Hossain", "Rahman", "Islam", "Ahmed", "Chowdhury", "Sarkar", "Mia", "Uddin", "Haque", "Karim", "Alam", "Talukder"]],
	"Afghanistan": [3, ["Noor", "Farid", "Ihsan", "Karim", "Sharif", "Wafa", "Zubair", "Naveed", "Hashmat", "Azam"],
		["Ahmadzai", "Zadran", "Safi", "Stanikzai", "Sharifi", "Hotak", "Omarzai", "Wardak", "Popalzai", "Mangal"]],
	"Australia": [11, ["Jack", "Lachlan", "Mitchell", "Riley", "Tom", "Callum", "Hayden", "Brodie", "Jake", "Cooper", "Liam", "Nathan", "Sam", "Ben", "Zac", "Harry", "Josh", "Max", "Will", "Dylan", "Kurtis", "Blake", "Corey", "Fergus", "Angus"],
		["Walsh", "Hartley", "Brennan", "Kowalski", "McAllister", "Doyle", "Fitzgerald", "Hollis", "Prentice", "Garrity", "Thornton", "Whitlock", "Ellery", "Burgess", "Kearney", "Lockyer", "Mabbott", "Noakes", "Oakley", "Pendlebury", "Quinlan", "Rendell", "Sheehan", "Tolhurst", "Varley"]],
	"England": [10, ["Oliver", "George", "Harry", "Charlie", "Alfie", "Freddie", "Archie", "Theo", "Ollie", "Toby", "Jamie", "Ed", "Rory", "Dan", "Luke", "Matt", "Joe", "Sam", "Will", "Tom", "Henry", "Ben", "Rob", "Chris", "Danny"],
		["Ashworth", "Barlow", "Crowther", "Dunmore", "Elsworth", "Fairbrother", "Greenhalgh", "Hepworth", "Ingham", "Jessop", "Kershaw", "Lumb", "Marsden", "Northcott", "Ollerenshaw", "Pickering", "Ramsbottom", "Sutcliffe", "Tattersall", "Uttley", "Whitworth", "Yeadon", "Holroyd", "Brearley", "Cartwright"]],
	"New Zealand": [5, ["Finn", "Hamish", "Kane", "Blair", "Logan", "Jesse", "Cam", "Ryan", "Tane", "Mason", "Scott", "Kieran"],
		["Templeton", "McCaw", "Ruawai", "Henderson", "Lyall", "Paewai", "Drummond", "Keating", "Ngata", "Strang", "Whyte", "Bryce"]],
	"South Africa": [7, ["Sipho", "Thando", "Pieter", "Johan", "Wian", "Kagiso", "Lungi", "Andile", "Ruan", "Dewald", "Morne", "Sibusiso", "Gerhard", "Lizaad", "Bongani", "Tristan"],
		["van Wyk", "du Toit", "Botha", "Nkosi", "Mokoena", "Pretorius", "Venter", "Steyn", "Dlamini", "Coetzee", "Mabaso", "Fourie", "Nel", "Erasmus", "Khumalo", "Swart"]],
	"West Indies": [6, ["Shamar", "Akeem", "Kevon", "Jason", "Rovman", "Keacy", "Odean", "Romario", "Alzarri", "Shai", "Jermaine", "Devon", "Kemar", "Obed", "Tevin"],
		["Joseph", "Charles", "Greaves", "Thomas", "Cornwall", "Mayers", "Walcott", "Gooding", "Blackwood", "Phillip", "Bascombe", "Clarke", "Drakes", "Edwards", "Forde"]],
	"Zimbabwe": [2, ["Tendai", "Tinashe", "Blessing", "Wellington", "Ryan", "Sean", "Brandon", "Tafadzwa"],
		["Mutasa", "Chigumbura", "Nyathi", "Moyo", "Ncube", "Marumani", "Sibanda", "Chikwanha"]],
	"Ireland": [2, ["Paddy", "Conor", "Barry", "Cian", "Ronan", "Niall", "Fionn", "Declan"],
		["O'Brien", "Murtagh", "Doheny", "Callaghan", "McCarthy", "Brennan", "Gallagher", "Kinsella"]],
	"Nepal": [1, ["Sandeep", "Kushal", "Rohit", "Aasif", "Dipendra", "Sompal"], ["Thapa", "Gurung", "Rai", "Shrestha", "Magar", "Tamang"]],
	"Netherlands": [1, ["Bas", "Teun", "Max", "Sybrand", "Logan", "Fred"], ["de Groot", "van der Berg", "Visser", "Bakker", "Jansen", "Mulder"]],
	"Scotland": [1, ["Calum", "Ewan", "Hamish", "Fraser", "Gregor", "Struan"], ["McLeod", "Cameron", "Fraser", "Mackintosh", "Sinclair", "Munro"]],
	"USA": [1, ["Aaron", "Corey", "Nitish", "Saurabh", "Monank", "Steven", "Milind", "Harmeet", "Jaskaran", "Shayan", "Ali", "Rusty", "Andries", "Nosthush", "Smit", "Juanoy", "Elijah", "Marcus"], ["Jahangir", "Patel", "Anderson", "Kenjige", "Gous", "Taylor", "Kumar", "Singh", "Malhi", "Jaffar", "Theron", "Pradeep", "Mohammed", "Brooks", "Ramsay", "Dalal", "Carter", "Lewis"]],
	"UAE": [1, ["Muhammad", "Aayan", "Vriitya", "Basil", "Junaid", "Alishan", "Rohan", "Asif", "Dhruv", "Karthik", "Zuhaib", "Haider", "Rahul", "Simranjeet", "Ethan", "Hazrat"], ["Waseem", "Hameed", "Aravind", "Siddique", "Sharafu", "Zahoor", "Mustafa", "Khan", "Parashar", "Meiyappan", "Zubair", "Ali", "Chopra", "Kanwar", "D'Souza", "Bilal"]],
}

# full names of well-known real cricketers that a generated player must never carry
const BLOCK = ["Virat Kohli", "Rohit Sharma", "Rahul Dravid", "Sachin Tendulkar", "Ajinkya Rahane", "Shreyas Iyer", "Mayank Agarwal",
	"Karan Sharma", "Deepak Chahar", "Rahul Chahar", "Akash Deep", "Rajat Patidar", "Ishaan Kishan", "Harsh Patel", "Varun Chakravarthy",
	"Mohammad Rizwan", "Imran Khan", "Babar Azam", "Faisal Iqbal", "Hasan Ali", "Usman Khan", "Kamran Akmal", "Shoaib Malik", "Imran Tahir",
	"Kasun Rajitha", "Dinesh Chandimal", "Dasun Shanaka", "Pathum Nissanka", "Kusal Perera", "Nuwan Pradeep", "Lahiru Kumara", "Isuru Udana",
	"Mitchell Starc", "Mitchell Marsh", "Nathan Lyon", "Josh Hazlewood", "Jake Fraser", "Cooper Connolly", "Ben Stokes", "Joe Root", "Harry Brook",
	"Sam Curran", "Tom Curran", "Ollie Pope", "Kane Williamson", "Finn Allen", "Jason Holder", "Shai Hope", "Rovman Powell", "Alzarri Joseph",
	"Shamar Joseph", "Akeem Jordan", "Kevon Cooper", "Lungi Ngidi", "Kagiso Rabada", "Andile Phehlukwayo", "Wian Mulder", "Morne Morkel",
	"Noor Ahmad", "Hashmat Shahidi", "Azam Khan", "Naveed Zadran", "Sandeep Lamichhane", "Kushal Bhurtel", "Rohit Paudel", "Monank Patel",
	"Saurabh Netravalkar", "Steven Taylor", "Aaron Jones", "Corey Anderson", "Paddy Gibson", "Barry McCarthy", "Bas de Leede", "Max O'Dowd",
	"Muhammad Waseem", "Basil Hameed", "Tendai Chatara", "Sean Williams", "Ryan Burl", "Brandon Mavuta", "Blessing Muzarabani", "Tinashe Kamunhukamwe",
	"Arjun Tendulkar", "Rahul Tewatia", "Abhinav Manohar", "Shubman Gill", "Prithvi Shaw", "Yash Dayal", "Sai Sudharsan", "Rinku Singh", "Arshdeep Singh"]

# franchise nicknames: none is used by a real T20 side
const NICKS = ["Monsoons", "Comets", "Mavericks", "Typhoons", "Rangers", "Voyagers", "Kites", "Tempest", "Meteors", "Pioneers", "Sentinels",
	"Mustangs", "Corsairs", "Harriers", "Eclipse", "Blazers", "Navigators", "Monarchs", "Nomads", "Barracudas", "Condors", "Jaguars", "Ospreys",
	"Herons", "Mantas", "Stallions", "Lanterns", "Cyclones", "Firebirds", "Marauders", "Seahawks", "Wildcats", "Glaciers", "Volcanoes", "Shockwave",
	"Racers", "Albatross", "Spitfires", "Torrents", "Quakes", "Sabres", "Archers", "Hornets", "Ironclads", "Breakers", "Rockets", "Orbit", "Tigersharks"]

# the four leagues at launch (data, so the set is easy to change): name, short name, host country, tier (1 small, 2 mid,
# 3 big), purse in dollars, overseas players allowed in a playing eleven, cities, home-crowd size range, kit palette hints
const LEAGUES = [
	{"name": "Grand T20 League", "short": "GTL", "country": "India", "tier": 3, "purse": 14000000, "overseas_xi": 4, "overseas_squad": 8,
		"cities": ["Mumbai", "Delhi", "Chennai", "Kolkata", "Bengaluru", "Hyderabad", "Jaipur", "Lucknow", "Ahmedabad", "Pune", "Indore", "Kochi"]},
	{"name": "Southern Cross Smash", "short": "SCS", "country": "Australia", "tier": 2, "purse": 8000000, "overseas_xi": 3, "overseas_squad": 5,
		"cities": ["Sydney", "Melbourne", "Brisbane", "Perth", "Adelaide", "Hobart", "Canberra", "Gold Coast", "Geelong", "Darwin"]},
	{"name": "Northern Lights T20", "short": "NLT", "country": "England", "tier": 2, "purse": 7000000, "overseas_xi": 3, "overseas_squad": 5,
		"cities": ["Manchester", "London", "Birmingham", "Leeds", "Bristol", "Nottingham", "Southampton", "Cardiff", "Newcastle", "Liverpool"]},
	{"name": "Island Carnival T20", "short": "ICT", "country": "West Indies", "tier": 1, "purse": 3500000, "overseas_xi": 4, "overseas_squad": 6,
		"cities": ["Kingston", "Bridgetown", "Port of Spain", "Georgetown", "St John's", "Castries", "Basseterre", "Roseau", "Montego Bay", "San Fernando"]},
	{"name": "Indus T20 League", "short": "ITL", "country": "Pakistan", "tier": 2, "purse": 4500000, "overseas_xi": 4, "overseas_squad": 8,
		"cities": ["Lahore", "Karachi", "Islamabad", "Peshawar", "Multan", "Quetta", "Hyderabad", "Rawalpindi"]},
	{"name": "Desert Lights T20", "short": "DLT", "country": "UAE", "tier": 2, "purse": 3000000, "overseas_xi": 7, "overseas_squad": 15,
		"cities": ["Dubai", "Abu Dhabi", "Sharjah", "Ajman", "Al Ain", "Ras Al Khaimah"]},
	{"name": "Rainbow Coast T20", "short": "RCT", "country": "South Africa", "tier": 2, "purse": 3500000, "overseas_xi": 4, "overseas_squad": 7,
		"cities": ["Cape Town", "Johannesburg", "Durban", "Pretoria", "Paarl", "Gqeberha"]},
	{"name": "Padma T20 League", "short": "PTL", "country": "Bangladesh", "tier": 1, "purse": 2000000, "overseas_xi": 4, "overseas_squad": 8,
		"cities": ["Dhaka", "Chattogram", "Sylhet", "Rajshahi", "Rangpur", "Khulna"]},
	{"name": "Liberty T20", "short": "LBT", "country": "USA", "tier": 2, "purse": 4000000, "overseas_xi": 6, "overseas_squad": 9,
		"cities": ["New York", "Los Angeles", "Dallas", "San Francisco", "Seattle", "Washington"]},
	{"name": "Serendib T20 League", "short": "SER", "country": "Sri Lanka", "tier": 1, "purse": 1500000, "overseas_xi": 4, "overseas_squad": 6,
		"cities": ["Colombo", "Kandy", "Galle", "Jaffna", "Dambulla", "Hambantota"]},
	{"name": "Southern Alps Slam", "short": "SAS", "country": "New Zealand", "tier": 1, "purse": 1200000, "overseas_xi": 2, "overseas_squad": 2,
		"cities": ["Auckland", "Christchurch", "Napier", "Hamilton", "Dunedin", "Wellington"]},
]

const COLOURS = ["e63946", "1d4ed8", "f59e0b", "10b981", "7c3aed", "ec4899", "0ea5e9", "f97316", "84cc16", "14b8a6", "eab308", "6366f1",
	"dc2626", "059669", "a855f7", "facc15", "0284c7", "be123c", "16a34a", "ea580c"]
# Home grounds: made-up names that sound like real ones (keyed by franchise key; classics too)
const STADIUMS = {
	"BLR": "Garden City Stadium", "AHF": "Sabarmati Cricket Stadium", "HYS": "Deccan Plateau Stadium", "JPM": "Pink City Stadium",
	"MOW": "Five Rivers Stadium", "DLE": "Yamuna Cricket Ground", "KLT": "Hooghly Gardens", "MBT": "Marine Drive Stadium",
	"CSL": "Marina Cricket Ground", "LKN": "Gomti Nagar Stadium",
	"PRI": "Swan River Oval", "HBC": "Derwent Oval", "SYD": "Harbour Cricket Ground", "MCO": "Yarra Park Stadium",
	"BRB": "Brisbane Riverside Oval", "WSS": "Western Sydney Showground", "ADH": "Torrens Oval", "MOL": "Docklands Dome",
	"MST": "Old Mill Ground", "LTR": "Kennington Gardens", "NTJ": "Trentside", "STV": "Solent Bowl", "LDS": "Headingley Road",
	"BHF": "Edgbrook Park", "CDF": "Taff Gardens", "LSP": "St John's Wood Ground",
	"POS": "Savannah Oval", "SJF": "Coolidge Park", "GTA": "Demerara National Stadium", "KGL": "Blue Mountain Park",
	"CTP": "Rodney Bay Stadium", "BGP": "Bridgetown Oval", "BSS": "Warner Bay Park", "RSR": "Windsor Ground",
	"DCH": "Charminar Oval", "KTK": "Backwaters Stadium", "PWI": "Sahyadri Stadium", "RPS": "Sahyadri Stadium",
	"GLI": "Saurashtra Ground", "VBR": "Southbank Oval", "QBU": "Gabba Hill Ground", "WWA": "WACA Road Ground",
	"OVI": "Vauxhall Ground", "NSC": "Kirkstall Lane", "MOR": "Irwell Park", "JTW": "Sabina Gardens", "RST": "Queen's Savannah",
	"AHB": "Stanford Park", "SLZ": "Pigeon Island Ground",
	"LHQ": "Gaddafi Road Stadium", "PSZ": "Arbab Niaz Ground", "ISU": "Margalla Cricket Ground", "HYK": "Niaz Park", "KRK": "Clifton National Stadium",
	"MLS": "Multan Fort Stadium", "QTG": "Bugti Hills Ground", "RWP": "Rawal Lake Ground",
	"DSV": "Desert Dunes Stadium", "EMT": "Corniche Oval", "DXC": "Dubai Sports City Ground", "GGT": "Sharjah Old Ground", "ADC": "Zayed Gardens", "SHR": "Sharjah Central Ground",
	"ECS": "St George's Bay Park", "CTT": "Newlands Road Ground", "PRL": "Boland Vineyards Park", "JOB": "Wanderers Hill", "PTA": "Centurion Fields", "DUR": "Kingsmead Bay",
	"RJW": "Padma Riverside Stadium", "CTG": "Port City Stadium", "RGR": "Rangpur Divisional Ground", "DHK": "Mirpur National Stadium", "SYT": "Tea Hills Stadium",
	"WAS": "Potomac Park", "NYT": "Long Island Grounds", "TXL": "Grand Prairie Park", "SFG": "Bay Fields Oval", "LAC": "Pacific Coast Park", "SEA": "Puget Sound Oval",
	"JFL": "Northern Peninsula Ground", "GLG": "Fort Ramparts Ground", "KDY": "Hill Capital Stadium", "CBK": "Premadasa Road Stadium", "DMB": "Rock Fortress Stadium",
	"NBV": "Seddon Park Road", "CNK": "Hagley Gardens", "AKA": "Eden Terrace", "WLF": "Basin Harbour Ground", "CTS": "McLean Fields", "OTV": "University Oval Road",
}


static func code(place: String, nick: String, taken: Dictionary) -> String:
	# a TV-style three-letter code from the place (KOL, PUN, MUM); a second side from the same place adds its nickname
	var w = place.replace("&", "").replace("  ", " ").strip_edges()
	var parts = w.split(" ", false)
	var c = (parts[0].substr(0, 3) if parts.size() == 1 or parts[0].length() >= 3 else parts[0][0] + parts[1].substr(0, 2)).to_upper()
	if parts.size() > 1 and parts[0] in ["St", "Saint", "Rising"]:
		c = (parts[0][0] + parts[1].substr(0, 2)).to_upper()
	if taken.has(c):
		c = (w.substr(0, 2) + nick[0]).to_upper()
	return c


const GROUNDS = ["Park", "Oval", "Stadium", "Arena", "Ground", "Bowl"]


static func person(nat: String, r: RandomNumberGenerator) -> Array:
	var d = NATS.get(nat, NATS["England"])
	for i in 20:
		var fn = d[1][r.randi() % d[1].size()]
		var ln = d[2][r.randi() % d[2].size()]
		if not ("%s %s" % [fn, ln]) in BLOCK:
			return [fn, ln]
	return ["Sam", "Hollis"]


static func pick_nat(r: RandomNumberGenerator, exclude := "") -> String:
	var tot = 0
	for k in NATS:
		if k != exclude:
			tot += NATS[k][0]
	var x = r.randi() % tot
	for k in NATS:
		if k == exclude:
			continue
		x -= NATS[k][0]
		if x < 0:
			return k
	return "England"


# The franchises of each league, fixed (Sudhi, 2026-12-18): the real side's place word ("place", else the city) + a strong
# word close in feel to its real nickname, never the real name. city = home ground's city. str = starting squad strength (0-100), pre = prestige (fans, income, owner hopes, pull on players),
# founded = first season. Order is the starting power order. Names are a draft until Sudhi approves them.
const FRANCHISES = {
	"GTL": [
		{"key": "BLR", "city": "Bengaluru", "place": "Bengaluru", "nick": "Royals", "c1": "c8102e", "c2": "1a1a1a", "str": 95, "pre": 90, "founded": 2008},
		{"key": "AHF", "city": "Ahmedabad", "place": "Gujarat", "nick": "Gladiators", "c1": "1b2a4a", "c2": "c9a227", "str": 91, "pre": 80, "founded": 2022},
		{"key": "HYS", "city": "Hyderabad", "place": "Hyderabad", "nick": "Suns", "c1": "f26522", "c2": "1a1a1a", "str": 88, "pre": 83, "founded": 2008},
		{"key": "JPM", "city": "Jaipur", "place": "Rajasthan", "nick": "Maharajas", "c1": "e6007e", "c2": "1d3f8f", "str": 86, "pre": 82, "founded": 2008},
		{"key": "MOW", "city": "Mohali", "place": "Punjab", "nick": "Warriors", "c1": "d71920", "c2": "b0b7bf", "str": 85, "pre": 72, "founded": 2008},
		{"key": "DLE", "city": "Delhi", "place": "Delhi", "nick": "Emperors", "c1": "17449b", "c2": "d71920", "str": 80, "pre": 74, "founded": 2008},
		{"key": "KLT", "city": "Kolkata", "place": "Kolkata", "nick": "Crusaders", "c1": "3a225d", "c2": "d4a84b", "str": 78, "pre": 94, "founded": 2008},
		{"key": "MBT", "city": "Mumbai", "place": "Mumbai", "nick": "Tridents", "c1": "004ba0", "c2": "d1ab3e", "str": 76, "pre": 99, "founded": 2008},
		{"key": "CSL", "city": "Chennai", "place": "Chennai", "nick": "Super Lions", "c1": "f9cd05", "c2": "1d4ed8", "str": 74, "pre": 99, "founded": 2008},
		{"key": "LKN", "city": "Lucknow", "place": "Lucknow", "nick": "Super Titans", "c1": "0f8b8d", "c2": "f97316", "str": 70, "pre": 65, "founded": 2022},
	],
	"SCS": [
		{"key": "PRI", "city": "Perth", "nick": "Scorpions", "c1": "f97316", "c2": "1a1a1a", "str": 90, "pre": 92, "founded": 2011},
		{"key": "HBC", "city": "Hobart", "nick": "Cyclones", "c1": "6d28d9", "c2": "f5f5f5", "str": 88, "pre": 72, "founded": 2011},
		{"key": "SYD", "city": "Sydney", "nick": "Sailors", "c1": "d6247a", "c2": "ffffff", "str": 85, "pre": 88, "founded": 2011},
		{"key": "MCO", "city": "Melbourne", "nick": "Stellars", "c1": "15803d", "c2": "1a1a1a", "str": 80, "pre": 80, "founded": 2011},
		{"key": "BRB", "city": "Brisbane", "nick": "Blaze", "c1": "0ea5e9", "c2": "f59e0b", "str": 79, "pre": 80, "founded": 2011},
		{"key": "WSS", "city": "Sydney", "nick": "Thunderbolts", "c1": "84cc16", "c2": "1a1a1a", "str": 76, "pre": 75, "founded": 2011},
		{"key": "ADH", "city": "Adelaide", "nick": "Stingers", "c1": "1d4ed8", "c2": "e6e6e6", "str": 76, "pre": 76, "founded": 2011},
		{"key": "MOL", "city": "Melbourne", "nick": "Outlaws", "c1": "c8272d", "c2": "1a1a1a", "str": 74, "pre": 72, "founded": 2011},
	],
	"NLT": [
		{"key": "MST", "city": "Manchester", "nick": "Super Titans", "c1": "0f8b8d", "c2": "f97316", "str": 92, "pre": 80, "founded": 2021},
		{"key": "LTR", "city": "London", "nick": "Tridents", "c1": "004ba0", "c2": "d1ab3e", "str": 90, "pre": 86, "founded": 2021},
		{"key": "NTJ", "city": "Nottingham", "place": "Trent", "nick": "Jets", "c1": "f59e0b", "c2": "0f172a", "str": 86, "pre": 76, "founded": 2021},
		{"key": "STV", "city": "Southampton", "place": "Southern", "nick": "Valiants", "c1": "16a34a", "c2": "0f172a", "str": 84, "pre": 78, "founded": 2021},
		{"key": "LDS", "city": "Leeds", "nick": "Suns", "c1": "f26522", "c2": "1a1a1a", "str": 84, "pre": 74, "founded": 2021},
		{"key": "BHF", "city": "Birmingham", "nick": "Firebirds", "c1": "ea580c", "c2": "7f1d1d", "str": 80, "pre": 72, "founded": 2021},
		{"key": "CDF", "city": "Cardiff", "place": "Welsh", "nick": "Flames", "c1": "b91c1c", "c2": "15803d", "str": 80, "pre": 66, "founded": 2021},
		{"key": "LSP", "city": "London", "nick": "Spectres", "c1": "1e3a8a", "c2": "c9a227", "str": 78, "pre": 80, "founded": 2021},
	],
	"ICT": [
		{"key": "POS", "city": "Port of Spain", "place": "Trinbago", "nick": "Crusaders", "c1": "3a225d", "c2": "c8272d", "str": 90, "pre": 96, "founded": 2013},
		{"key": "SJF", "city": "St John's", "place": "Antigua & Barbuda", "nick": "Hawks", "c1": "7c3aed", "c2": "f59e0b", "str": 88, "pre": 70, "founded": 2024},
		{"key": "GTA", "city": "Georgetown", "place": "Guyana", "nick": "Amazon Raiders", "c1": "15803d", "c2": "f59e0b", "str": 88, "pre": 86, "founded": 2013},
		{"key": "KGL", "city": "Kingston", "place": "Jamaica", "nick": "Crownsmen", "c1": "111827", "c2": "facc15", "str": 82, "pre": 80, "founded": 2013},
		{"key": "CTP", "city": "Gros Islet", "place": "Saint Lucia", "nick": "Monarchs", "c1": "0ea5e9", "c2": "f5d000", "str": 82, "pre": 72, "founded": 2013},
		{"key": "BGP", "city": "Bridgetown", "place": "Barbados", "nick": "Tritons", "c1": "db2777", "c2": "1e3a8a", "str": 80, "pre": 82, "founded": 2013},
		{"key": "BSS", "city": "Basseterre", "place": "St Kitts & Nevis", "nick": "Defenders", "c1": "b91c1c", "c2": "0f172a", "str": 74, "pre": 70, "founded": 2015},
		{"key": "RSR", "city": "Roseau", "place": "Dominica", "nick": "Rangers", "c1": "0d9488", "c2": "fbbf24", "str": 64, "pre": 55, "founded": 2027},
	],
	"ITL": [
		{"key": "LHQ", "city": "Lahore", "nick": "Dervishes", "c1": "16a34a", "c2": "dc2626", "str": 88, "pre": 90, "founded": 2016},
		{"key": "PSZ", "city": "Peshawar", "nick": "Jawans", "c1": "facc15", "c2": "111827", "str": 88, "pre": 86, "founded": 2016},
		{"key": "ISU", "city": "Islamabad", "nick": "Union", "c1": "e11d48", "c2": "111827", "str": 84, "pre": 92, "founded": 2016},
		{"key": "HYK", "city": "Hyderabad", "nick": "Knights", "c1": "0ea5e9", "c2": "0f172a", "str": 82, "pre": 60, "founded": 2026},
		{"key": "KRK", "city": "Karachi", "nick": "Monarchs", "c1": "1d4ed8", "c2": "ef4444", "str": 78, "pre": 80, "founded": 2016},
		{"key": "MLS", "city": "Multan", "nick": "Nawabs", "c1": "0f766e", "c2": "f59e0b", "str": 76, "pre": 78, "founded": 2018},
		{"key": "QTG", "city": "Quetta", "nick": "Centurions", "c1": "7c3aed", "c2": "facc15", "str": 74, "pre": 76, "founded": 2016},
		{"key": "RWP", "city": "Rawalpindi", "nick": "Raiders", "c1": "ea580c", "c2": "1e293b", "str": 72, "pre": 55, "founded": 2026},
	],
	"DLT": [
		{"key": "DSV", "city": "Dubai", "place": "Desert", "nick": "Cobras", "c1": "dc2626", "c2": "111827", "str": 88, "pre": 82, "founded": 2023},
		{"key": "EMT", "city": "Abu Dhabi", "place": "Emirates", "nick": "Tridents", "c1": "1d4ed8", "c2": "c9a227", "str": 88, "pre": 84, "founded": 2023},
		{"key": "DXC", "city": "Dubai", "nick": "Emperors", "c1": "1e3a8a", "c2": "ef4444", "str": 84, "pre": 78, "founded": 2023},
		{"key": "GGT", "city": "Sharjah", "place": "Gulf", "nick": "Titans", "c1": "f97316", "c2": "0f172a", "str": 80, "pre": 78, "founded": 2023},
		{"key": "ADC", "city": "Abu Dhabi", "nick": "Crusaders", "c1": "3a225d", "c2": "c8a34a", "str": 78, "pre": 72, "founded": 2023},
		{"key": "SHR", "city": "Sharjah", "nick": "Raiders", "c1": "be123c", "c2": "fbbf24", "str": 76, "pre": 66, "founded": 2023},
	],
	"RCT": [
		{"key": "ECS", "city": "Gqeberha", "place": "Eastern Cape", "nick": "Suns", "c1": "f26522", "c2": "111827", "str": 88, "pre": 95, "founded": 2023},
		{"key": "CTT", "city": "Cape Town", "nick": "Tridents", "c1": "1d4ed8", "c2": "c9a227", "str": 86, "pre": 85, "founded": 2023},
		{"key": "PRL", "city": "Paarl", "nick": "Maharajas", "c1": "db2777", "c2": "1e3a8a", "str": 84, "pre": 78, "founded": 2023},
		{"key": "JOB", "city": "Johannesburg", "place": "Joburg", "nick": "Super Lions", "c1": "facc15", "c2": "1e3a8a", "str": 84, "pre": 82, "founded": 2023},
		{"key": "PTA", "city": "Pretoria", "nick": "Emperors", "c1": "1e40af", "c2": "dc2626", "str": 82, "pre": 78, "founded": 2023},
		{"key": "DUR", "city": "Durban", "nick": "Super Titans", "c1": "0e7490", "c2": "f59e0b", "str": 80, "pre": 74, "founded": 2023},
	],
	"PTL": [
		{"key": "RJW", "city": "Rajshahi", "nick": "Braves", "c1": "1e3a8a", "c2": "f59e0b", "str": 86, "pre": 74, "founded": 2012},
		{"key": "CTG", "city": "Chattogram", "nick": "Crowns", "c1": "0f766e", "c2": "facc15", "str": 84, "pre": 76, "founded": 2012},
		{"key": "RGR", "city": "Rangpur", "nick": "Horsemen", "c1": "dc2626", "c2": "0f172a", "str": 84, "pre": 80, "founded": 2012},
		{"key": "DHK", "city": "Dhaka", "nick": "Emperors", "c1": "1d4ed8", "c2": "ef4444", "str": 80, "pre": 84, "founded": 2012},
		{"key": "SYT", "city": "Sylhet", "nick": "Giants", "c1": "7c3aed", "c2": "f97316", "str": 76, "pre": 70, "founded": 2012},
	],
	"LBT": [
		{"key": "WAS", "city": "Washington", "nick": "Liberty", "c1": "dc2626", "c2": "1e3a8a", "str": 86, "pre": 80, "founded": 2023},
		{"key": "NYT", "city": "New York", "nick": "Tridents", "c1": "1d4ed8", "c2": "c9a227", "str": 86, "pre": 88, "founded": 2023},
		{"key": "TXL", "city": "Dallas", "place": "Texas", "nick": "Super Lions", "c1": "facc15", "c2": "1e3a8a", "str": 84, "pre": 80, "founded": 2023},
		{"key": "SFG", "city": "San Francisco", "nick": "Griffins", "c1": "7c3aed", "c2": "f59e0b", "str": 84, "pre": 74, "founded": 2023},
		{"key": "LAC", "city": "Los Angeles", "nick": "Crusaders", "c1": "3a225d", "c2": "c8a34a", "str": 82, "pre": 76, "founded": 2023},
		{"key": "SEA", "city": "Seattle", "nick": "Tide", "c1": "0d9488", "c2": "0f172a", "str": 76, "pre": 72, "founded": 2023},
	],
	"SER": [
		{"key": "JFL", "city": "Jaffna", "nick": "Lions", "c1": "7c3aed", "c2": "facc15", "str": 86, "pre": 95, "founded": 2020},
		{"key": "GLG", "city": "Galle", "nick": "Cavaliers", "c1": "0ea5e9", "c2": "111827", "str": 84, "pre": 78, "founded": 2020},
		{"key": "KDY", "city": "Kandy", "nick": "Tuskers", "c1": "be123c", "c2": "fbbf24", "str": 80, "pre": 76, "founded": 2020},
		{"key": "CBK", "city": "Colombo", "nick": "Kings", "c1": "1d4ed8", "c2": "f59e0b", "str": 80, "pre": 74, "founded": 2020},
		{"key": "DMB", "city": "Dambulla", "nick": "Thunders", "c1": "ea580c", "c2": "0f172a", "str": 78, "pre": 70, "founded": 2020},
	],
	"SAS": [
		{"key": "NBV", "city": "Hamilton", "place": "Northern", "nick": "Valour", "c1": "111827", "c2": "facc15", "str": 86, "pre": 86, "founded": 1990},
		{"key": "CNK", "city": "Christchurch", "place": "Canterbury", "nick": "Crowns", "c1": "dc2626", "c2": "111827", "str": 84, "pre": 84, "founded": 1990},
		{"key": "AKA", "city": "Auckland", "nick": "Admirals", "c1": "1d4ed8", "c2": "f59e0b", "str": 82, "pre": 84, "founded": 1990},
		{"key": "WLF", "city": "Wellington", "nick": "Embers", "c1": "f97316", "c2": "111827", "str": 80, "pre": 82, "founded": 1990},
		{"key": "CTS", "city": "Napier", "place": "Central", "nick": "Antlers", "c1": "16a34a", "c2": "facc15", "str": 80, "pre": 80, "founded": 1990},
		{"key": "OTV", "city": "Dunedin", "place": "Otago", "nick": "Sparks", "c1": "ea580c", "c2": "1e3a8a", "str": 76, "pre": 74, "founded": 1990},
	],
}

# Past finals before the game starts, as [year, winner key, runner-up key]. "A|B": the first of these in the league
# (a revived classic side takes its own past back from the side that replaced it).
# GTL follows the real league's roll of honour (Sudhi, 2026-12-18: Mumbai and Chennai five titles each, Bengaluru
# champions in 2025 and 2026, Ahmedabad and Lucknow joined in 2022). Other leagues: recent seasons only.
const PAST_FINALS = {
	"GTL": [[2008, "JPM", "CSL"], [2009, "DCH|HYS", "BLR"], [2010, "CSL", "MBT"], [2011, "CSL", "BLR"], [2012, "KLT", "CSL"],
		[2013, "MBT", "CSL"], [2014, "KLT", "MOW"], [2015, "MBT", "CSL"], [2016, "HYS", "BLR"], [2017, "MBT", "RPS"],
		[2018, "CSL", "HYS"], [2019, "MBT", "CSL"], [2020, "MBT", "DLE"], [2021, "CSL", "KLT"], [2022, "AHF", "JPM"],
		[2023, "CSL", "AHF"], [2024, "KLT", "HYS"], [2025, "BLR", "MOW"], [2026, "BLR", "AHF"]],
	# Big Bash: year = the season's final (Jan); Hundred and CPL: the summer of that year
	"SCS": [[2012, "SYD", "PRI"], [2013, "BRB", "PRI"], [2014, "PRI", "HBC"], [2015, "PRI", "SYD"], [2016, "WSS", "MCO"],
		[2017, "PRI", "SYD"], [2018, "ADH", "HBC"], [2019, "MOL", "MCO"], [2020, "SYD", "MCO"], [2021, "SYD", "PRI"],
		[2022, "PRI", "SYD"], [2023, "PRI", "BRB"], [2024, "BRB", "SYD"], [2025, "HBC", "WSS"], [2026, "PRI", "SYD"]],
	"NLT": [[2021, "STV", "BHF"], [2022, "NTJ", "MOR|MST"], [2023, "OVI|LTR", "MOR|MST"], [2024, "OVI|LTR", "STV"], [2025, "OVI|LTR", "NTJ"], [2026, "MST", "NTJ"]],
	"ICT": [[2013, "JTW|KGL", "GTA"], [2014, "BGP", "GTA"], [2015, "RST|POS", "BGP"], [2016, "JTW|KGL", "GTA"], [2017, "POS", "BSS"],
		[2018, "POS", "GTA"], [2019, "BGP", "GTA"], [2020, "POS", "SLZ|CTP"], [2021, "BSS", "CTP"], [2022, "JTW|KGL", "BGP"],
		[2023, "GTA", "POS"], [2024, "CTP", "GTA"], [2025, "POS", "GTA"], [2026, "SJF", "KGL"]],
	# new leagues (researched 2026): Indus = PSL, Desert = ILT20, Rainbow = SA20, Padma = BPL, Liberty = MLC,
	# Serendib = LPL, Southern Alps = Super Smash. Summer leagues: year of the final
	"ITL": [[2016, "ISU", "QTG"], [2017, "PSZ", "QTG"], [2018, "ISU", "PSZ"], [2019, "QTG", "PSZ"], [2020, "KRK", "LHQ"],
		[2021, "MLS", "PSZ"], [2022, "LHQ", "MLS"], [2023, "LHQ", "MLS"], [2024, "ISU", "MLS"], [2025, "LHQ", "QTG"], [2026, "PSZ", "HYK"]],
	"DLT": [[2023, "GGT", "DSV"], [2024, "EMT", "DXC"], [2025, "DXC", "DSV"], [2026, "DSV", "EMT"]],
	"RCT": [[2023, "ECS", "PTA"], [2024, "ECS", "DUR"], [2025, "CTT", "ECS"], [2026, "ECS", "PTA"]],
	"PTL": [[2017, "RGR", "DHK"], [2026, "RJW", "CTG"]],
	"LBT": [[2023, "NYT", "SEA"], [2024, "WAS", "SFG"], [2025, "NYT", "WAS"], [2026, "LAC", "WAS"]],
	"SER": [[2020, "JFL", "GLG"], [2021, "JFL", "GLG"], [2022, "JFL", "CBK"], [2023, "KDY", "DMB"], [2024, "JFL", "CBK"], [2026, "GLG", "JFL"]],
	"SAS": [[2022, "NBV", "WLF"], [2023, "NBV", "AKA"], [2026, "NBV", "CNK"]],
}

# Classic franchises (Sudhi, 2026-12-18): sides that no longer play, in the same naming style. At the start of a
# career any franchise can be swapped for one of these: the new side keeps its real past, starts weak with a full
# purse, and the swapped-out side's stars go back to the auction pool. "was" is the real side it mirrors.
const CLASSICS = {
	"GTL": [
		{"key": "DCH", "city": "Hyderabad", "place": "Deccan", "nick": "Stallions", "c1": "0b2d5c", "c2": "c0c7d0", "str": 66, "pre": 70, "founded": 2008, "was": "Deccan Chargers, 2008-12, champions 2009"},
		{"key": "KTK", "city": "Kochi", "place": "Kerala", "nick": "Tuskmen", "c1": "f97316", "c2": "6d28d9", "str": 62, "pre": 58, "founded": 2011, "was": "Kochi Tuskers Kerala, 2011"},
		{"key": "PWI", "city": "Pune", "place": "Pune", "nick": "Warlords", "c1": "0ea5e9", "c2": "111827", "str": 63, "pre": 60, "founded": 2011, "was": "Pune Warriors India, 2011-13"},
		{"key": "RPS", "city": "Pune", "place": "Rising Pune", "nick": "Super Titans", "c1": "7c3aed", "c2": "e11d48", "str": 66, "pre": 64, "founded": 2016, "was": "Rising Pune Supergiant, 2016-17, finalists 2017"},
		{"key": "GLI", "city": "Rajkot", "place": "Gujarat", "nick": "Prides", "c1": "f59e0b", "c2": "dc2626", "str": 64, "pre": 60, "founded": 2016, "was": "Gujarat Lions, 2016-17"},
	],
	"SCS": [
		{"key": "VBR", "city": "Melbourne", "place": "Victoria", "nick": "Outriders", "c1": "1e3a8a", "c2": "f5f5f5", "str": 66, "pre": 66, "founded": 2005, "was": "Victorian Bushrangers, state T20 side before the Big Bash League"},
		{"key": "QBU", "city": "Brisbane", "place": "Queensland", "nick": "Buffaloes", "c1": "7f1d1d", "c2": "facc15", "str": 64, "pre": 62, "founded": 2005, "was": "Queensland Bulls, state T20 side before the Big Bash League"},
		{"key": "WWA", "city": "Perth", "place": "Western", "nick": "Raiders", "c1": "f59e0b", "c2": "0f172a", "str": 64, "pre": 62, "founded": 2005, "was": "Western Warriors, state T20 side before the Big Bash League"},
	],
	"NLT": [
		{"key": "OVI", "city": "London", "place": "Oval", "nick": "Immortals", "c1": "0f172a", "c2": "e11d48", "str": 68, "pre": 76, "founded": 2021, "was": "Oval Invincibles, 2021-25 (now MI London), champions 2023-25"},
		{"key": "NSC", "city": "Leeds", "place": "Northern", "nick": "Thunderbolts", "c1": "eab308", "c2": "1e3a8a", "str": 64, "pre": 62, "founded": 2021, "was": "Northern Superchargers, 2021-25 (now Sunrisers Leeds)"},
		{"key": "MOR", "city": "Manchester", "place": "Manchester", "nick": "Pioneers", "c1": "7c2d12", "c2": "fbbf24", "str": 64, "pre": 64, "founded": 2021, "was": "Manchester Originals, 2021-25 (now Super Giants)"},
	],
	"ICT": [
		{"key": "JTW", "city": "Kingston", "place": "Jamaica", "nick": "Lionhearts", "c1": "15803d", "c2": "facc15", "str": 64, "pre": 76, "founded": 2013, "was": "Jamaica Tallawahs, 2013-25, champions 2013, 2016, 2022"},
		{"key": "RST", "city": "Port of Spain", "place": "Trinidad & Tobago", "nick": "Red Iron", "c1": "b91c1c", "c2": "111827", "str": 62, "pre": 66, "founded": 2013, "was": "Trinidad & Tobago Red Steel, 2013-15, champions 2015"},
		{"key": "AHB", "city": "St John's", "place": "Antigua", "nick": "Leatherbacks", "c1": "0d9488", "c2": "f5f5f5", "str": 58, "pre": 50, "founded": 2013, "was": "Antigua Hawksbills, 2013-14"},
		{"key": "SLZ", "city": "Gros Islet", "place": "St Lucia", "nick": "Zingers", "c1": "f97316", "c2": "0ea5e9", "str": 60, "pre": 56, "founded": 2013, "was": "St Lucia Zouks, 2013-16 and 2019-20, finalists 2020"},
	],
}

# every nation a head coach can come from (Sudhi, 2026-12-19: any nationality, cricket nations as quick picks)
const COUNTRIES = ["Afghanistan", "Albania", "Algeria", "American Samoa", "Andorra", "Angola", "Anguilla", "Antarctica", "Antigua and Barbuda", "Argentina", "Armenia", "Aruba", "Australia", "Austria", "Azerbaijan", "Bahamas", "Bahrain", "Bangladesh", "Barbados", "Belarus", "Belgium", "Belize", "Benin", "Bermuda", "Bhutan", "Bolivia", "Bosnia and Herzegovina", "Botswana", "Bouvet Island", "Brazil", "British Indian Ocean Territory", "British Virgin Islands", "Brunei", "Bulgaria", "Burkina Faso", "Burundi", "Cambodia", "Cameroon", "Canada", "Cape Verde", "Cayman Islands", "Central African Republic", "Chad", "Chile", "China", "Christmas Island", "Colombia", "Comoros", "Congo", "Cook Islands", "Costa Rica", "Croatia", "Cuba", "Curaçao", "Cyprus", "Czech Republic", "Côte d'Ivoire", "DR Congo", "Denmark", "Djibouti", "Dominica", "Dominican Republic", "Ecuador", "Egypt", "El Salvador", "England", "Equatorial Guinea", "Eritrea", "Estonia", "Eswatini", "Ethiopia", "Faroe Islands", "Fiji", "Finland", "France", "French Guiana", "French Polynesia", "French Southern Territories", "Gabon", "Gambia", "Georgia", "Germany", "Ghana", "Gibraltar", "Greece", "Greenland", "Grenada", "Guadeloupe", "Guam", "Guatemala", "Guernsey", "Guinea", "Guinea-Bissau", "Guyana", "Haiti", "Heard Island and McDonald Islands", "Honduras", "Hong Kong", "Hungary", "Iceland", "India", "Indonesia", "Iran", "Iraq", "Ireland", "Isle of Man", "Israel", "Italy", "Jamaica", "Japan", "Jersey", "Jordan", "Kazakhstan", "Kenya", "Kiribati", "Kuwait", "Kyrgyzstan", "Laos", "Latvia", "Lebanon", "Lesotho", "Liberia", "Libya", "Liechtenstein", "Lithuania", "Luxembourg", "Macao", "Madagascar", "Malawi", "Malaysia", "Maldives", "Mali", "Malta", "Marshall Islands", "Martinique", "Mauritania", "Mauritius", "Mayotte", "Mexico", "Micronesia", "Moldova", "Monaco", "Mongolia", "Montenegro", "Montserrat", "Morocco", "Mozambique", "Myanmar", "Namibia", "Nauru", "Nepal", "Netherlands", "New Caledonia", "New Zealand", "Nicaragua", "Niger", "Nigeria", "Niue", "Norfolk Island", "North Korea", "North Macedonia", "Northern Ireland", "Northern Mariana Islands", "Norway", "Oman", "Pakistan", "Palau", "Palestine", "Panama", "Papua New Guinea", "Paraguay", "Peru", "Philippines", "Pitcairn", "Poland", "Portugal", "Puerto Rico", "Qatar", "Romania", "Russia", "Rwanda", "Réunion", "Saint Barthélemy", "Saint Pierre and Miquelon", "Samoa", "San Marino", "Sao Tome and Principe", "Saudi Arabia", "Scotland", "Senegal", "Serbia", "Seychelles", "Sierra Leone", "Singapore", "Slovakia", "Slovenia", "Solomon Islands", "Somalia", "South Africa", "South Georgia and the South Sandwich Islands", "South Korea", "South Sudan", "Spain", "Sri Lanka", "St. Kitts and Nevis", "St. Lucia", "St. Vincent and the Grenadines", "Sudan", "Suriname", "Svalbard and Jan Mayen", "Sweden", "Switzerland", "Syria", "Taiwan", "Tajikistan", "Tanzania", "Thailand", "Timor-Leste", "Togo", "Tokelau", "Tonga", "Trinidad and Tobago", "Tunisia", "Turkey", "Turkmenistan", "Turks and Caicos Islands", "Tuvalu", "UAE", "US Virgin Islands", "USA", "Uganda", "Ukraine", "United States Minor Outlying Islands", "Uruguay", "Uzbekistan", "Vanuatu", "Vatican City", "Venezuela", "Vietnam", "Wales", "Wallis and Futuna", "West Indies", "Western Sahara", "Yemen", "Zambia", "Zimbabwe", "Åland Islands"]
