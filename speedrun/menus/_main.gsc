#include sr\sys\_events;
#include sr\utils\_common;

main()
{
	precache();

	menu("-1", 			"dog", 			::menu_Dog);
	menu("-1", 			"back", 		::menu_Back);
	menu("-1", 			"tu", 			::menu_TAS);
	menu("quickstuff", 	"3rdperson", 	::menu_3rdPerson);
	menu("quickstuff", 	"suicide", 		::menu_Suicide);
	menu("quickstuff", 	"laser", 		::menu_Laser);
	menu("main_mp", 	"allies", 		::menu_Team);
	menu("main_mp", 	"axis", 		::menu_Team);
	menu("main_mp", 	"autoassign", 	::menu_Team);
	menu("main_mp", 	"spectator", 	::menu_Spectator);

	menu_multiple("sr_modes",  "mode",	::menu_Modes);

	menu_callback("quickcommands",	 	maps\mp\gametypes\_quickmessages::quickcommands);
	menu_callback("quickstatements", 	maps\mp\gametypes\_quickmessages::quickstatements);
	menu_callback("quickresponses",  	maps\mp\gametypes\_quickmessages::quickresponses);

	game["menu_main"] = "main_mp";
}

precache()
{
	precacheMenu("main/main_mp");
	precacheMenu("main/sr_about");
	precacheMenu("main/sr_inventory");
	precacheMenu("main/sr_leaderboard");
	precacheMenu("main/sr_modes");
	precacheMenu("main/sr_shop");
	precacheMenu("main/sr_votemap");
	precacheMenu("commands/wm_quickmessage");
	precacheMenu("commands/quickcommands");
	precacheMenu("commands/quickresponses");
	precacheMenu("commands/quickstatements");
	precacheMenu("commands/quickstuff");
	precacheMenu("options/sr_settings");
	precacheMenu("controls/controls_multi");
	precacheMenu("popups/exit");
	precacheMenu("misc/clientcmd");
	precacheMenu("misc/endofgame");
	precacheMenu("misc/scoreboard");
	precacheMenu("misc/muteplayer");

	precacheMenu("about_page_1");
}

menu_Modes(arg)
{
	self closeMenu();
	self closeInGameMenu();

	mode = arg[1];
	self setStat(1700, int(mode));
	self suicide();

	if (self canSpawn())
		self eventSpawn();
}

// The times of the player and the records of the map, for each mode in the order of its stat.
sendModes()
{
	modes = strTok("190 210 Q3 Q3CPM Q3CPMW CS Portal", " ");
	for (i = 0; i < modes.size; i++)
	{
		pb = self speedrun\core\_pbs::getPersonalBest(modes[i], self.sr_way);
		wr = speedrun\core\_leaderboards::getWorldRecord(modes[i], self.sr_way);
		self sr\menus\_shop::queueDvar("sr_mode_pb_" + (i + 1), Ternary(IsNullOrEmpty(pb), "-", pb));
		self sr\menus\_shop::queueDvar("sr_mode_wr_" + (i + 1), Ternary(IsNullOrEmpty(wr), "-", wr));
	}
	self sr\menus\_shop::sendQueue();
}

menu_Dog(arg)
{
	self.pers["isDog"] = !self.pers["isDog"];
}

menu_Back(arg)
{
	self closeMenu();
	self closeInGameMenu();
}

menu_TAS(arg)
{
	if (sr\sys\_admins::isTAS())
		return;
	if (!self sr\sys\_admins::isAuth())
		return self sr\sys\_admins::printLinkRequired();

	self cheat();
	self.cheating = true;
	if (sr\sys\_admins::tas(self.id, true))
		self reconnect();
}

menu_3rdPerson(arg)
{
	state = !self getStat(988);
	self iPrintln("Third Person Camera " + Ternary(state, "^2Enabled", "^1Disabled"));
	self setClientDvar("cg_thirdperson", state);
	self setStat(988, state);
}

menu_Suicide(arg)
{
	if (self isAxis() || self sr\core\_minigames::isInQueue("mkw"))
	{
		self iPrintLn("^1Suicide disabled");
		return;
	}
	self suicide();
}

menu_Laser(arg)
{
	state = !self getStat(977);
	self iPrintln("Laser " + Ternary(state, "^2Enabled", "^1Disabled"));
	self setClientDvar("cg_laserForceOn", state);
	self setStat(977, state);
}

menu_Team(arg)
{
	self closeMenu();
	self closeInGameMenu();

	if (game["state"] == "end")
		return;

	if (self.pers["team"] == "axis")
	{
		self iPrintLn("^1Suicide disabled");
		return;
	}
	self sr\core\_teams::setTeam("allies");

	if (self.settings["player_help_menus"])
	{
		self sendModes();
		self openMenu("sr_modes");
	}
	else if (self canSpawn())
		self eventSpawn();
}

menu_Spectator(arg)
{
	self closeMenu();
	self closeInGameMenu();

	if (game["state"] == "end")
		return;

	if(self isAxis())
	{
		self iPrintln("^1Nice try.");
		return;
	}
	self sr\core\_teams::setSpectator();
}
