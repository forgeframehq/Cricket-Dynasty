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
	"USA": [1, ["Aaron", "Corey", "Nitish", "Saurabh", "Monank", "Steven"], ["Jahangir", "Patel", "Anderson", "Kenjige", "Gous", "Taylor"]],
	"UAE": [1, ["Muhammad", "Aayan", "Vriitya", "Basil", "Junaid", "Alishan"], ["Waseem", "Hameed", "Aravind", "Siddique", "Sharafu", "Zahoor"]],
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
]

const COLOURS = ["e63946", "1d4ed8", "f59e0b", "10b981", "7c3aed", "ec4899", "0ea5e9", "f97316", "84cc16", "14b8a6", "eab308", "6366f1",
	"dc2626", "059669", "a855f7", "facc15", "0284c7", "be123c", "16a34a", "ea580c"]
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
