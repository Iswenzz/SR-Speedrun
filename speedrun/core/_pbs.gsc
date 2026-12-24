#include sr\sys\_events;
#include sr\utils\_common;

main()
{
    event("connect", ::onConnect);
}

onConnect()
{
    self.pbs = [];

    if (self isBot() || !self sr\sys\_admins::isAuth())
	{
		self setLoading("pbs", false);
		self speedrun\huds\_speedrun::updateRecords();
		return;
	}
	critical_enter("mysql");

	request = SQL_Prepare("SELECT mode, way, time FROM pbs WHERE map = ? AND player = ?");
    SQL_BindParam(request, level.map, level.MYSQL_TYPE_STRING);
    SQL_BindParam(request, self.id, level.MYSQL_TYPE_STRING);
    SQL_Execute(request);
	AsyncWait(request);
	rows = SQL_FetchRowsDict(request);
	SQL_Free(request);

	critical_release("mysql");

    if (!isDefined(self))
		return;

	for (i = 0; i < rows.size; i++)
	{
		row = rows[i];
		mode = row["mode"];
		way = row["way"];

		if (!isDefined(self.pbs[mode]))
			self.pbs[mode] = [];
		self.pbs[mode][way] = originToTime(row["time"]);
	}
	self setLoading("pbs", false);
	self speedrun\huds\_speedrun::updateRecords();
}

isValidEntry(entry)
{
    mode = entry["mode"];
    way = entry["way"];

    if (entry["time"].origin <= 0)
        return false;
    if (!isDefined(self.pbs[mode]))
        return true;
    if (!isDefined(self.pbs[mode][way]))
        return true;
    return entry["time"].origin < self.pbs[mode][way].origin;
}

saveEntry(entry)
{
	// The pbs table has no tas column, a TAS run would overwrite the legit PB.
	if (IfUndef(entry["tas"], 0) || !isValidEntry(entry))
		return;

    mode = entry["mode"];
    way = entry["way"];

    if (!isDefined(self.pbs[mode]))
        self.pbs[mode] = [];
    self.pbs[mode][way] = entry["time"];

	self thread speedrun\core\_leaderboards::updateMenuInfo();

	critical_enter("mysql");

	// The account may be TAS since this player joined. Not in the INSERT: with a SELECT it locks the table for everyone.
	request = SQL_Prepare("SELECT tas FROM players WHERE player = ?");
	SQL_BindParam(request, entry["player"], level.MYSQL_TYPE_STRING);
	SQL_Execute(request);
	AsyncWait(request);
	account = SQL_FetchRowDict(request);
	SQL_Free(request);

	if (isDefined(account) && account["tas"])
	{
		critical_release("mysql");
		return;
	}

	// Like the leaderboards: one row through the unique key, replaced by a better time only.
	request = SQL_Prepare("INSERT INTO pbs (map, time, name, mode, way, player, run, date) VALUES (?, ?, ?, ?, ?, ?, ?, NOW()) "
		+ "ON DUPLICATE KEY UPDATE name = IF(VALUES(time) < time, VALUES(name), name), run = IF(VALUES(time) < time, VALUES(run), run), "
		+ "date = IF(VALUES(time) < time, VALUES(date), date), time = LEAST(VALUES(time), time)");
	SQL_BindParam(request, entry["map"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["time"].origin, level.MYSQL_TYPE_LONG);
	SQL_BindParam(request, entry["name"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["mode"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["way"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["player"], level.MYSQL_TYPE_STRING);
	SQL_BindParam(request, entry["run"], level.MYSQL_TYPE_STRING);
	AsyncStore(request);
	SQL_Free(request);

	critical_release("mysql");
}

getPersonalBest(mode, way)
{
    if (!isDefined(self.pbs[mode]))
        return "";
    if (!isDefined(self.pbs[mode][way]))
        return "";
	return speedrun\core\_run::formatTime(self.pbs[mode][way]);
}
