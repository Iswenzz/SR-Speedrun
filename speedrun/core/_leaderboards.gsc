#include sr\sys\_events;
#include sr\utils\_common;

main()
{
	level.leaderboards = [];
	level.leaderboard_modes = [];
	level.leaderboard_max_page = 7;
	level.leaderboard_max_entries = 40;
	level.leaderboard_xps = xpTable();
	level.leaderboard_epics = [];

	addMode("190");
	addMode("210");
	addMode("Q3");
	addMode("Q3CPM");
	addMode("Q3CPMW");
	addMode("CS");
	addMode("Portal");

	event("map", ::load);
	event("connected", ::onConnect);
}

onConnect()
{
	level loading("leaderboards");

	wait 0.5;

	if (self isBot())
	{
		self setLoading("wr", false);
		self botLeaderboardEntries();
		self speedrun\huds\_speedrun::updateRecords();
		return;
	}

	// Default
	for (i = 0; isDefined(self) && i < level.leaderboard_max_page; i++)
	{
		self setClientDvars(fmt("normal_%d", i), "", fmt("secret_%d", i), "");
		wait 0.05;
	}
	if (!isDefined(self) || !mapHasLeaderboards())
		return;

	// Registred
	names = getArrayKeys(level.leaderboards);
	for (i = 0; i < names.size; i++)
	{
		leaderboard = level.leaderboards[names[i]];
		self setClientDvar(leaderboard.id, IfUndef(leaderboard.name, ""));
	}

	// Stats
	if (self sr\sys\_admins::isAuth())
	{
		self getPlayerEntriesCount();
		self getPlayerWorldRecordCount();
	}
	else
		self unlinkedLeaderboardEntries();

	if (!isDefined(self))
		return;

	self setLoading("wr", false);
	self speedrun\huds\_speedrun::updateRecords();
	self updateMenuInfo();
}

botLeaderboardEntries()
{
	self.lbEntries = 0;
	self.pers["wrs"] = 0;
	self.pers["epics"] = 0;
}

unlinkedLeaderboardEntries()
{
	self botLeaderboardEntries();
	self setStat(2001, 0);
	self setStat(2002, 0);
	self setClientDvar("sr_leaderboard_wr_count", "0 ^5(0)");
}

updateMenuInfo()
{
	wr = getWorldRecord(self.sr_mode, self.sr_way);
	pb = self speedrun\core\_pbs::getPersonalBest(self.sr_mode, self.sr_way);

	self setClientDvars(
		"sr_leaderboard_pb", fmt("^3%s", Ternary(IsNullOrEmpty(pb), "-", pb)),
		"sr_leaderboard_wr", fmt("^2%s", Ternary(IsNullOrEmpty(wr), "-", wr))
	);
}

getPlayerWorldRecordCount()
{
	critical_enter("mysql");

	// Correlated MIN uses the (map, mode, way, tas, time) index instead of a window over the whole table.
	// The mode list leaves out the retired Legacy modes still in the table.
	request = SQL_Prepare("SELECT COUNT(*), COUNT(e.id) FROM leaderboards l "
		+ "LEFT JOIN epics e ON e.map = l.map AND e.mode = l.mode AND e.way = l.way "
		+ "WHERE l.player = ? AND l.tas = 0 AND l.mode IN ('190', '210', 'Q3', 'Q3CPM', 'Q3CPMW', 'CS', 'Portal') "
		+ "AND l.time = (SELECT MIN(m.time) FROM leaderboards m WHERE m.map = l.map AND m.mode = l.mode AND m.way = l.way AND m.tas = 0)");
	SQL_BindParam(request, self.id, level.MYSQL_TYPE_STRING);
	SQL_Execute(request);
	AsyncWait(request);
	counts = IfUndef(SQL_FetchRow(request), []);
	SQL_Free(request);

	critical_release("mysql");

	if (!isDefined(self))
		return;

	self.pers["wrs"] = IfUndef(counts[0], 0);
	self.pers["epics"] = IfUndef(counts[1], 0);
	self setStat(2001, self.pers["wrs"]);
	self setClientDvar("sr_leaderboard_wr_count", fmt("%d ^5(%d)", self.pers["wrs"], self.pers["epics"]));
}

// No endon("disconnect"): it would end the thread between the query and the release of the database.
refreshWorldRecordCount()
{
	if (self isBot() || !self sr\sys\_admins::isAuth())
		return;

	self getPlayerWorldRecordCount();
	if (isDefined(self))
		self speedrun\huds\_speedrun::updateRecords();
}

getPlayerEntriesCount()
{
	critical_enter("mysql");

	request = SQL_Prepare("SELECT COUNT(*) FROM leaderboards WHERE player = ?");
	SQL_BindParam(request, self.id, level.MYSQL_TYPE_STRING);
	SQL_Execute(request);
	AsyncWait(request);
	count = IfUndef(SQL_FetchRow(request), []);
	SQL_Free(request);

	critical_release("mysql");

	if (!isDefined(self))
		return;

	self.lbEntries = IfUndef(count[0], 0);
	self setStat(2002, self.lbEntries);
}

load()
{
	waitMapLoad(3);

	if (!mapHasLeaderboards())
		addWay("normal_0", "Normal Way");

	modes = getArrayKeys(level.leaderboard_modes);
	ways = getArrayKeys(level.leaderboard_ways);

	// Initialize
	for (i = 0; i < modes.size; i++)
	{
		for (j = 0; j < ways.size; j++)
		{
			for (tas = 0; tas < 2; tas++)
			{
				mode = level.leaderboard_modes[modes[i]];
				way = level.leaderboard_ways[ways[j]];
				index = getLeaderboardIndex(mode.id, way.id, tas);

				level.leaderboards[index] = spawnStruct();
				level.leaderboards[index].entries = [];
				level.leaderboards[index].id = way.id;
				level.leaderboards[index].name = way.name;
			}
		}
	}
	critical_enter("mysql");

	// Rows arrive sorted so each leaderboard is built in order, earliest date wins ties.
	request = SQL_Prepare("SELECT mode, way, time, name, player, run, tas FROM leaderboards WHERE map = ? ORDER BY time, date");
	SQL_BindParam(request, level.map, level.MYSQL_TYPE_STRING);
	SQL_Execute(request);
	AsyncWait(request);

	rows = SQL_FetchRowsDict(request);
	SQL_Free(request);
	critical_release("mysql");

	for (i = 0; i < rows.size; i++)
	{
		entry = [];
		entry["map"] = level.map;
		entry["mode"] = rows[i]["mode"];
		entry["way"] = rows[i]["way"];
		entry["time"] = originToTime(rows[i]["time"]);
		entry["name"] = getSubStr(rows[i]["name"], 0, 15);
		entry["player"] = rows[i]["player"];
		entry["run"] = rows[i]["run"];
		entry["tas"] = rows[i]["tas"];
		rows[i] = [];

		index = getLeaderboardIndex(entry["mode"], entry["way"], entry["tas"]);

		if (!isDefined(level.leaderboards[index]))
		{
			level.leaderboards[index] = spawnStruct();
			level.leaderboards[index].entries = [];
			level.leaderboards[index].id = entry["way"];
		}
		entryIndex = level.leaderboards[index].entries.size;
		level.leaderboards[index].entries[entryIndex] = entry;
	}
	rows = undefined;

	loadEpics();

	level setLoading("leaderboards", false);
	level thread demos();

	players = getAllPlayers();
	for (i = 0; i < players.size; i++)
		players[i] thread speedrun\huds\_speedrun::updateRecords();
}

loadEpics()
{
	critical_enter("mysql");

	request = SQL_Prepare("SELECT mode, way FROM epics WHERE map = ?");
	SQL_BindParam(request, level.map, level.MYSQL_TYPE_STRING);
	SQL_Execute(request);
	AsyncWait(request);

	rows = SQL_FetchRowsDict(request);
	SQL_Free(request);
	critical_release("mysql");

	level.leaderboard_epics = [];
	for (i = 0; i < rows.size; i++)
		setEpic(rows[i]["mode"], rows[i]["way"], true);
}

setEpic(mode, way, epic)
{
	index = fmt("%s_%s", mode, way);
	if (epic)
		level.leaderboard_epics[index] = fmt("%s %s", mode, way);
	else
		level.leaderboard_epics[index] = undefined;
}

isEpic(mode, way)
{
	return isDefined(level.leaderboard_epics[fmt("%s_%s", mode, way)]);
}

demos()
{
	modes = getArrayKeys(level.leaderboard_modes);
	ways = getArrayKeys(level.leaderboard_ways);

	for (i = 0; i < modes.size; i++)
	{
		for (j = 0; j < ways.size; j++)
		{
			mode = level.leaderboard_modes[modes[i]];
			way = level.leaderboard_ways[ways[j]];
			index = getLeaderboardIndex(mode.id, way.id);

			if (!isDefined(level.leaderboards[index]))
				continue;
			if (!level.leaderboards[index].entries.size)
				continue;

			entryIndex = 0;
			entries = level.leaderboards[index].entries;
			entry = entries[entryIndex];
			registred = speedrun\core\_demo::addSpeedrunDemo(entry);

			while (!registred)
			{
				entryIndex++;
				if (entryIndex > 10 || entryIndex >= entries.size)
					break;

				entry = level.leaderboards[index].entries[entryIndex];
				registred = speedrun\core\_demo::addSpeedrunDemo(entry);
			}
			if (registred)
				level.demos[index] = entry;

			wait 0.05;
		}
	}
}

makeEntry()
{
	entry = [];
	entry["map"] = level.map;
	entry["name"] = self.shortName;
	entry["player"] = self.id;
	entry["run"] = self.run;
	entry["way"] = self.sr_way;
	entry["mode"] = self.sr_mode;
	entry["time"] = self.time;
	entry["tas"] = self.admin_tas;
	return entry;
}

isValidEntry(entry)
{
	// A map that ends where it starts
	if (entry["time"].origin <= 0)
		return false;

	leaderboard = getLeaderboard(entry["mode"], entry["way"], entry["tas"]);
	if (!isDefined(leaderboard))
		return false;

	placement = getEntryPlacement(entry, leaderboard.entries);

	if (placement > level.leaderboard_max_entries)
		return false;

	previousEntry = self getPlayerEntry(leaderboard.entries);
	if (!isDefined(previousEntry))
		return true;

	return entry["time"].origin < previousEntry["time"].origin;
}

mapHasLeaderboards()
{
	return isDefined(level.leaderboard_ways) && isDefined(level.leaderboard_modes);
}

isTie(entry, entries)
{
	if (!isDefined(entries[0]))
		return false;
	return entry["time"].origin == entries[0]["time"].origin;
}

saveEntry(entry)
{
	if (!mapHasLeaderboards() || !isValidEntry(entry))
		return;

	index = getLeaderboardIndex(entry["mode"], entry["way"], entry["tas"]);
	entries = level.leaderboards[index].entries;
	self addEntry(entry, index);

	placement = getEntryPlacement(entry, entries);
	self givePlacementXP(entry, entries, placement);

	if (placement <= 3)
		self thread sr\core\_demo::recordSave();
	record = placement == 1 && !self isTie(entry, entries) && !self sr\sys\_admins::isTAS();
	if (record)
		self thread worldRecord(entry, entries[0]);

	critical_enter("mysql");

	// One row per board through the unique key, TAS apart: only a better time replaces it, whichever server saves last.
	// The account may be TAS since this player joined: marked on another server.
	request = SQL_Prepare("INSERT INTO leaderboards (map, time, name, mode, way, player, run, tas, date) "
		+ "VALUES (?, ?, ?, ?, ?, ?, ?, IFNULL((SELECT p.tas FROM players p WHERE p.player = ?), ?), NOW()) "
		+ "ON DUPLICATE KEY UPDATE name = IF(VALUES(time) < time, VALUES(name), name), run = IF(VALUES(time) < time, VALUES(run), run), "
		+ "date = IF(VALUES(time) < time, VALUES(date), date), time = LEAST(VALUES(time), time)");
	SQL_BindParam(request, entry["map"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["time"].origin, level.MYSQL_TYPE_LONG);
	SQL_BindParam(request, entry["name"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["mode"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["way"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["player"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["run"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["player"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["tas"], level.MYSQL_TYPE_LONG);
	saved = AsyncStore(request);
	SQL_Free(request);

	// The boards of this server are as old as the map: another one may have stored a better time since.
	if (saved && record)
	{
		request = SQL_Prepare("SELECT player, run FROM leaderboards WHERE map = ? AND mode = ? AND way = ? AND tas = 0 ORDER BY time, date, id LIMIT 1");
		SQL_BindParam(request, entry["map"], level.MYSQL_TYPE_STRING);
		SQL_BindParam(request, entry["mode"], level.MYSQL_TYPE_STRING);
		SQL_BindParam(request, entry["way"], level.MYSQL_TYPE_STRING);
		SQL_Execute(request);
		AsyncWait(request);
		first = SQL_FetchRowDict(request);
		record = isDefined(first) && first["player"] == entry["player"] && first["run"] == ToString(entry["run"]);
		SQL_Free(request);
	}
	critical_release("mysql");

	if (saved && record)
		giveRecordCoins(entry, entries[0]);
	if (saved)
		return;
	comPrintLn("Leaderboard entry not saved: %s %s %s %s %d", entry["map"], entry["player"], entry["mode"], entry["way"], entry["time"].origin);
	if (isDefined(self))
		self iPrintLnBold("^1Database error, your time was not saved!");
}

addMode(mode)
{
	level.leaderboard_modes[mode] = spawnStruct();
	level.leaderboard_modes[mode].id = mode;
}

addWay(way, name)
{
	if (!isDefined(level.leaderboard_ways))
		level.leaderboard_ways = [];
	level.leaderboard_ways[way] = spawnStruct();
	level.leaderboard_ways[way].id = way;
	level.leaderboard_ways[way].name = name;
}

// Entries are kept sorted, a tie goes after the existing times.
addEntry(entry, index)
{
	array = [];
	entries = level.leaderboards[index].entries;
	inserted = false;

	for (i = 0; i < entries.size; i++)
	{
		if (entries[i]["player"] == entry["player"])
			continue;
		if (!inserted && entry["time"].origin < entries[i]["time"].origin)
		{
			array[array.size] = entry;
			inserted = true;
		}
		array[array.size] = entries[i];
	}
	if (!inserted)
		array[array.size] = entry;

	level.leaderboards[index].entries = array;
}

xpTable()
{
	xp = [];
	multiplier = 1;
	threshold = 100;

	for (i = 1; i <= level.leaderboard_max_entries; i++)
	{
		if (!(i % 10))
			multiplier += threshold / (level.leaderboard_max_entries / 10);
		xp[xp.size] = float(i * multiplier);
	}
	return Reverse(xp);
}

getLeaderboard(mode, way, tas)
{
	tas = IfUndef(tas, 0);
	if (!isDefined(level.leaderboards) || !level.leaderboards.size)
		return undefined;
	return level.leaderboards[getLeaderboardIndex(mode, way, tas)];
}

getLeaderboardIndex(mode, way, tas)
{
	tas = IfUndef(tas, 0);
	tas = Ternary(tas, "_TAS", "");
	return fmt("times%s_%s_%s", tas, mode, way);
}

getLeaderboardName(mode, way)
{
	leaderboard = getLeaderboard(mode, way);
	if (isDefined(leaderboard))
		return leaderboard.name;
	return "Normal Way";
}

getEntryPlacement(entry, entries)
{
	i = 1;
	for (; i <= entries.size; i++)
	{
		if (entry["time"].origin <= entries[i - 1]["time"].origin)
			return i;
	}
	return i;
}

getPlayerEntry(entries)
{
	for (i = 0; i < entries.size; i++)
	{
		if (entries[i]["player"] == self.id)
			return entries[i];
	}
	return undefined;
}

givePlacementXP(entry, entries, placement)
{
	if (isDefined(level.leaderboard_xp_disabled) || placement == 0)
		return;

	multiplier = Ternary(self sr\sys\_admins::isVIP(), 3, 1);
	filled = entries.size / level.leaderboard_max_entries;
	xp = level.leaderboard_xps[placement - 1] * filled * multiplier;

	self thread sr\core\_rank::giveRankXP("", xp);
}

getWorldRecord(mode, way)
{
	leaderboard = getLeaderboard(mode, way);
	if (!isDefined(leaderboard))
		return "";

	entries = leaderboard.entries;
	if (!entries.size)
		return "";

	return speedrun\core\_run::formatTime(entries[0]["time"]);
}

// The previous record is the one this run beat, undefined on a board's first run.
worldRecord(entry, previous)
{
	way = getLeaderboardName(entry["mode"], entry["way"]);
	index = getLeaderboardIndex(entry["mode"], entry["way"], entry["tas"]);

	if (isEpic(entry["mode"], entry["way"]))
	{
		title = "^5>> ^7EPIC WORLD RECORD ^5<<";
		message = fmt("^7By ^5%s ^7on ^5%s ^7%s", self.shortName, entry["mode"], way);
		iPrintLnBold(title);
		iPrintLnBold(message);
		comPrintLn(title + " " + message);
		thread discordRecord(entry, previous, way);
	}
	else
	{
		message = fmt("^5New ^2WR ^7on ^6%s ^2%s ^7By ^5%s", entry["mode"], way, self.shortName);
		iPrintLnBold(message);
		comPrintLn(message);
	}

	players = getAllPlayers();
	for (i = 0; i < players.size; i++)
	{
		players[i] thread effects();
		players[i] thread updateMenuInfo();
	}

	wait 1;
	if (speedrun\core\_demo::addSpeedrunDemo(entry))
		level.demos[index] = entry;
}

// The full reward is for a time that beats someone else: a first run or a better own time is worth less.
giveRecordCoins(entry, previous)
{
	beaten = isDefined(previous) && previous["player"] != entry["player"];
	coins = Ternary(beaten, 300, 100);
	reason = "World Record";
	if (isEpic(entry["mode"], entry["way"]))
	{
		coins = Ternary(beaten, 1500, 500);
		reason = "Epic World Record";
	}
	// The player may have left while the run was saved
	if (isDefined(self))
		self thread sr\core\_inventory::giveCoins(coins, reason);
	else
		thread sr\core\_inventory::storeAmount(entry["player"], "coins", coins);
}

discordRecord(entry, previous, way)
{
	holder = fmt("[%s](https://sr-speedrun.com/players/%s)", discordName(entry["name"]), entry["player"]);
	board = fmt("https://sr-speedrun.com/leaderboards/%s?mode=%s&way=%s", entry["map"], entry["mode"], entry["way"]);
	time = "**" + speedrun\core\_run::formatTime(entry["time"]) + "**";

	text = fmt("**%s** sets the first record on this epic leaderboard", holder);
	before = "None";
	if (isDefined(previous))
	{
		gap = gapTime(previous["time"].origin - entry["time"].origin);
		before = fmt("%s by %s", speedrun\core\_run::formatTime(previous["time"]), discordName(previous["name"]));
		if (previous["player"] == entry["player"])
			text = fmt("**%s** improves their own epic world record by **%s**", holder, gap);
		else
			text = fmt("**%s** takes the epic world record from **%s** by **%s**", holder, discordName(previous["name"]), gap);
	}

	server = escapeJson(removeColorFromString(getDvar("sv_hostname")));
	json = fmt(sr\sys\_discord::template("record"), 2282478, entry["map"], board, text, time, before,
		fmt("%s, %s", entry["mode"], escapeJson(way)), server, level.discord["icon"]);

	sr\sys\_discord::send("feed", json);
}

discordName(name)
{
	name = removeColorFromString(name);
	output = "";
	for (i = 0; i < name.size; i++)
	{
		if (isSubStr("*_~`|[]()\\", name[i]))
			output += "\\";
		output += name[i];
	}
	return escapeJson(output);
}

gapTime(ms)
{
	if (ms >= 60000)
		return speedrun\core\_run::formatTime(originToTime(ms));
	rest = (ms % 1000) + "";
	while (rest.size < 3)
		rest = "0" + rest;
	return fmt("%d.%ss", int(ms / 1000), rest);
}

effects()
{
	self endon("disconnect");
	self endon("death");

	self playLocalSound("wr_sound");

	for (i = 0; i < 25; i++)
	{
		playFX(level.gfx["wr_event"], self.origin);
		wait 0.5;
	}
}
