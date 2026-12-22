using System.Text;
using GameData;

// AzerothRoute's game-data tool: reads the installed WoW Forever client and writes the addon's data.
//   dotnet run --project tools/gamedata -- dump <Table> [<file.csv>]   a table as CSV (to look at)
//   dotnet run --project tools/gamedata -- file <folder> <FileDataID>...   raw game files, as <folder>/<FileDataID>
//   dotnet run --project tools/gamedata -- talents                     Talents/GameTree.lua
//   dotnet run --project tools/gamedata -- items                       AzerothRoute_ItemDB/Game.lua: items as the
//                                                                       game has them, over the Era table and its overlay
//   dotnet run --project tools/gamedata -- professions                 lists where the addon's profession data and the game
//                                                                       differ; Core/GameCrafts.lua fixes the safe ones
//   dotnet run --project tools/gamedata -- auras                       UI/AuraGameData.lua: class/spec spells, ranks,
//                                                                       cooldowns, durations, and proc auras
//   dotnet run --project tools/gamedata -- floors                      Dungeons/Floors.lua: dungeon floor plans from the
//                                                                       minimap's own pictures
// Options: --wow <install folder> (default C:\Program Files (x86)\World of Warcraft), --product <tact product> (wowf),
// --hotfix <DBCache.bin> | none (default: the product's own, <install>/_<flavor>_/Cache/ADB/enUS/DBCache.bin).

var opts = new Dictionary<string, string> { ["wow"] = @"C:\Program Files (x86)\World of Warcraft", ["product"] = "wowf" };
var rest = new List<string>();
for (int i = 0; i < args.Length; i++)
{
    if (args[i].StartsWith("--") && i + 1 < args.Length) opts[args[i][2..]] = args[++i];
    else rest.Add(args[i]);
}
var repo = Repo.Root();
if (rest.Count == 0) { Console.WriteLine("usage: dump <Table> [file.csv] | file <folder> <FileDataID>... | talents | professions | items | auras | floors"); return 1; }

var hotfix = opts.GetValueOrDefault("hotfix") is { } h ? (h == "none" ? null : h) : Game.FindHotfix(opts["wow"], opts["product"]);
var game = new Game(opts["wow"], opts["product"], Path.Combine(repo, "tools", "gamedata", "cache"), hotfix);
Console.WriteLine($"{opts["product"]} {game.Version}" + (hotfix != null ? $", hotfixes {hotfix}" : ", no hotfixes"));
switch (rest[0])
{
    case "dump":
        var table = game.Table(rest[1]);
        var cols = table.AvailableColumns;
        var sb = new StringBuilder(string.Join(",", cols)).Append('\n');
        foreach (var row in table.Values)
            sb.Append(string.Join(",", cols.Select(c => Csv(row[c])))).Append('\n');
        if (rest.Count > 2) File.WriteAllText(rest[2], sb.ToString()); else Console.Write(sb);
        return 0;
    case "file":
        Directory.CreateDirectory(rest[1]);
        foreach (var id in rest.Skip(2))
        {
            try { File.WriteAllBytes(Path.Combine(rest[1], id), game.File(uint.Parse(id))); }
            catch (Exception e) { Console.WriteLine($"{id}: {e.Message}"); }
        }
        return 0;
    case "talents":
        return Talents.Write(game, repo);
    case "professions":
        return Professions.Write(game, repo);
    case "items":
        return Items.Write(game, repo);
    case "auras":
        return Auras.Write(game, repo);
    case "floors":
        return Floors.Write(game, repo);
    default:
        Console.WriteLine("unknown command " + rest[0]);
        return 1;
}

static string Csv(object? v)
{
    // One line per row: a line break inside a text field becomes a space.
    var s = (v is Array a ? string.Join(" ", a.Cast<object>()) : v?.ToString() ?? "").Replace("\r", " ").Replace("\n", " ");
    return s.Contains(',') || s.Contains('"') || s.Contains('\n') ? "\"" + s.Replace("\"", "\"\"") + "\"" : s;
}

static class Repo
{
    public static string Root()
    {
        var d = new DirectoryInfo(AppContext.BaseDirectory);
        while (d != null && !Directory.Exists(Path.Combine(d.FullName, "addon", "AzerothRoute"))) d = d.Parent;
        return d?.FullName ?? Directory.GetCurrentDirectory();
    }
}
