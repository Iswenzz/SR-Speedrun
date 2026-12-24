#include sr\sys\_events;
#include sr\sys\_file;
#include sr\utils\_common;

main()
{
	level.spawn = [];
	level.colliders = [];
	level.tempEntity = spawn("script_model", (0, 0, 0));
	level.files["rotation"] = PATH_Mod("data/match/rotation.txt");
	level.files["maps"] = PATH_Mod("data/match/maps.txt");
	level.rotation = sr\core\_map::getRotation(false);
	level.randomizedMaps = [];

	thread sr\core\_map::randomizeMaps(10);

	event("map", ::placeSpawns);
	event("map", ::deleteUnsupportedWeapons);
}

placeSpawns()
{
	level.spawn["allies"] = getEntArray("mp_jumper_spawn", "classname");
	level.spawn["axis"] = getEntArray("mp_activator_spawn", "classname");

	if (getEntArray("mp_global_intermission", "classname").size == 0)
	{
		level.spawn["spectator"] = spawn("script_origin", (0, 0, 0));
		level.spawn["spectator"].angles = (0, 0, 0);
	}
	else
		level.spawn["spectator"] = getEntArray("mp_global_intermission", "classname")[0];

	if (!level.spawn["allies"].size)
		level.spawn["allies"] = getEntArray("mp_dm_spawn", "classname");
	if (!level.spawn["axis"].size)
		level.spawn["axis"] = getEntArray("mp_tdm_spawn", "classname");

	for (i = 0; i < level.spawn["allies"].size; i++)
		level.spawn["allies"][i] placeSpawnPoint();
	for (i = 0; i < level.spawn["axis"].size; i++)
		level.spawn["axis"][i] placeSpawnPoint();

	x = 0;
	y = 0;
	z = 0;

	angles = (0, 180, 0);

	for (i = 0; i < level.spawn["allies"].size; i++)
	{
		x += level.spawn["allies"][i].origin[0];
		y += level.spawn["allies"][i].origin[1];
	}
	if (level.spawn["allies"].size)
	{
		x /= level.spawn["allies"].size;
		y /= level.spawn["allies"].size;
		z = level.spawn["allies"][0].origin[2];

		angles = level.spawn["allies"][0].angles;
	}
	if (!isDefined(level.spawn["player"]))
	{
		level.spawn["player"] = spawn("script_origin", (x, y, z));
		level.spawn["player"].angles = angles;
		level.spawn["player"] placeSpawnPoint();
	}
}

end(map)
{
	if (game["state"] == "end")
		return;

	game["state"] = "end";
	level notify("intermission");
	level notify("game over");
	level notify("game_ended");

	// Sequence
	endMusic();
	endSpectate();
	displayMapScores();

	if (IsNullOrEmpty(map))
		map = voteNextMap();

	credits();
	intermission();

	// Next map
	setDvar("sv_maprotationcurrent", fmt("gametype %s map %s", getDvar("g_gametype"), map));
	levelExit(false);
}

endMusic()
{
	aliases = getArrayKeys(level.music_sequence);
	thread sr\core\_music::playSequence(aliases[randomInt(aliases.size)]);
}

endSpectate()
{
	setDvar("g_deadChat", 1);

	players = getAllPlayers();
	for (i = 0; i < players.size; i++)
	{
		players[i] closeMenu();
		players[i] closeInGameMenu();
		players[i] freezeControls(true);
		players[i] cleanUp();
		players[i] suicide();
	}
	wait .05;

	players = getAllPlayers();
	for (i = 0; i < players.size; i++)
	{
		players[i] sr\core\_teams::setSpectator();
		players[i] allowSpectateTeam("allies", true);
		players[i] allowSpectateTeam("axis", true);
		players[i] allowSpectateTeam("freelook", false);
		players[i] allowSpectateTeam("none", true);
	}
}

displayMapScores()
{
	wait 1;

	if (!level.dvar["map_scores"])
		return;
}

voteNextMap()
{
	// randomizeMaps leaves the list empty when the rotation has fewer maps than it picks.
	maps = level.randomizedMaps;
	if (!maps.size)
		maps = level.rotation;
	if (!maps.size)
		maps[0] = level.map;

	autoPick = maps[randomInt(maps.size)];

	selection = maps;
	selection[selection.size] = "replay";

	if (level.dvar["map_vote"])
	{
		result = sr\core\_poll::poll("Next map", selection);

		if (isDefined(result))
		{
			level sr\huds\_notifications::show(fmt("^5Next map: ^7%s", result.label));

			if (result.label == "replay")
			{
				wait 4;
				levelRestart(true);
			}
			return result.label;
		}
		return autoPick;
	}
	wait 18;
	return autoPick;
}

credits()
{
	sr\huds\_credits::start();
}

intermission()
{
	players = getAllPlayers();
	for (i = 0; i < players.size; i++)
		players[i].sessionstate = "intermission";
	wait 10;
}

deleteUnsupportedWeapons()
{
	weapons = strTok("airstrike_mp,ak74u_acog_mp,ak74u_reflex_mp,ak74u_silencer_mp,artillery_mp,cobra_20mm_mp,cobra_FFAR_mp,dog_mp,fortnite_mp,knife_mp,m16_gl_mp,saw_mp,tomahawk_mp", ",");

	for (i = 0; i < weapons.size; i++)
	{
		ents = getEntArray("weapon_" + weapons[i], "classname");
		if (!isDefined(ents) || !ents.size)
			continue;

		for (j = 0; j < ents.size; j++)
			ents[j] delete();
	}
}
