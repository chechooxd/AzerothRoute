using System.Text;
using System.Text.RegularExpressions;

namespace GameData;

// The addon's profession data against the installed build -> addon/AzerothRoute/Core/GameCrafts.lua (and its fork
// copy, tools/fork/files/Core/GameCrafts.lua). Lists every difference it finds:
//   a guide craft goal (AzerothRoute_Guides/Guides.lua) whose reagents, yellow or grey rank differ from the
//   game's (SpellReagents, SkillLineAbility's TrivialSkillLineRankLow/High);
//   a Codex recipe (AzerothRoute_Codex/Recipes*.lua) whose required skill or rank differs from the game's
//   (ItemSparse RequiredSkill/RequiredSkillRank), or that the client's item table does not hold.
// Only the safe ones go into GameCrafts.lua, which the addon applies at load: the reagents (Guides.lua's
// Own.packedGoals) and the recipe ranks (Codex.lua's decodeItem). A yellow or grey rank picks which recipe a
// guide uses for a stretch of skill: those are reported, for a person to decide.
static class Professions
{
    sealed record Reagent(int Item, string Name, int Count);

    static readonly Regex Str = new("\"((?:[^\"\\\\]|\\\\.)*)\"");
    static readonly Regex GuideReagent = new("item = (\\d+), itemName = \"((?:[^\"\\\\]|\\\\.)*)\", count = (\\d+)");

    public static int Write(Game game, string repo)
    {
        var trivial = new Dictionary<int, (int Yellow, int Grey)>();
        foreach (var r in game.Rows("SkillLineAbility").OrderBy(r => r.Int("ID")))
            trivial.TryAdd(r.Int("Spell"), (r.Int("TrivialSkillLineRankLow"), r.Int("TrivialSkillLineRankHigh")));
        var items = new Dictionary<int, (string Name, int Skill, int Rank)>();
        foreach (var r in game.Rows("ItemSparse"))
            items[r.Int("ID")] = (r.Str("Display_lang"), r.Int("RequiredSkill"), r.Int("RequiredSkillRank"));
        var reagents = new Dictionary<int, List<Reagent>>();
        foreach (var r in game.Rows("SpellReagents").OrderBy(r => r.Int("ID")))
        {
            if (reagents.ContainsKey(r.Int("SpellID"))) continue;
            var ids = Ints(r["Reagent"]);
            var counts = Ints(r["ReagentCount"]);
            reagents[r.Int("SpellID")] = ids.Select((id, i) => (id, i)).Where(x => x.id > 0)
                .Select(x => new Reagent(x.id, items.TryGetValue(x.id, out var it) ? it.Name : "", x.i < counts.Count ? counts[x.i] : 1)).ToList();
        }

        // Guide craft goals: one goal per line in the compiled pack.
        var fixReagents = new SortedDictionary<int, List<Reagent>>();
        int crafts = 0, ranks = 0;
        var guides = Path.Combine(repo, "addon", "AzerothRoute_Guides", "Guides.lua");
        foreach (var line in File.ReadLines(guides).Where(l => l.Contains("t = \"craft\"")))
        {
            crafts++;
            int spell = Num(line, "spell") ?? 0;
            var name = Regex.Match(line, "spellName = \"((?:[^\"\\\\]|\\\\.)*)\"").Groups[1].Value;
            if (trivial.TryGetValue(spell, out var t))
            {
                int? yellow = Num(line, "yellow"), grey = Num(line, "grey");
                if ((yellow != null && yellow != t.Yellow) || (grey != null && grey != t.Grey))
                {
                    ranks++;
                    Console.WriteLine($"guide craft {spell} {name}: yellow {yellow} grey {grey}, the game {t.Yellow} {t.Grey} (to decide)");
                }
            }
            else Console.WriteLine($"guide craft {spell} {name}: the game has no profession ability for it");
            var at = line.IndexOf("reagents = ", StringComparison.Ordinal);
            var have = at < 0 ? new List<Reagent>() : GuideReagent.Matches(line[at..])
                .Select(m => new Reagent(int.Parse(m.Groups[1].Value), m.Groups[2].Value, int.Parse(m.Groups[3].Value))).ToList();
            if (!reagents.TryGetValue(spell, out var want) || want.Count == 0)
            {
                Console.WriteLine($"guide craft {spell} {name}: the game has no reagents for it");
                continue;
            }
            if (Same(have, want) || fixReagents.ContainsKey(spell)) continue;
            fixReagents[spell] = want;
            Console.WriteLine($"guide craft {spell} {name}: reagents {Show(have)}, the game {Show(want)} (fixed)");
        }

        // Codex recipes: C.Register("recipe", names, records); a record is "id\tq;reqLevel;spell;rep;repSt;reqSkill;reqSkillRank;...".
        var fixRecipes = new SortedDictionary<int, (int Skill, int Rank, string Name)>();
        int recipes = 0, absent = 0;
        foreach (var file in Directory.GetFiles(Path.Combine(repo, "addon", "AzerothRoute_Codex"), "Recipes*.lua").OrderBy(f => f))
            foreach (var line in File.ReadLines(file).Where(l => l.StartsWith("C.Register(\"recipe\"")))
            {
                var strings = Str.Matches(line);
                if (strings.Count < 3) continue;
                foreach (var rec in Unescape(strings[2].Groups[1].Value).Split('\n'))
                {
                    var tab = rec.IndexOf('\t');
                    if (tab < 0 || !int.TryParse(rec[..tab], out var id)) continue;
                    recipes++;
                    var f = rec[(tab + 1)..].Split(';');
                    int skill = f.Length > 5 && int.TryParse(f[5], out var s) ? s : 0;
                    int rank = f.Length > 6 && int.TryParse(f[6], out var k) ? k : 0;
                    if (!items.TryGetValue(id, out var it)) { absent++; continue; }
                    if (it.Skill <= 0 || (it.Skill == skill && it.Rank == rank)) continue;
                    fixRecipes[id] = (it.Skill, it.Rank, it.Name);
                    Console.WriteLine($"codex recipe {id} {it.Name}: skill {skill} rank {rank}, the game {it.Skill} {it.Rank} (fixed)");
                }
            }

        var lua = new StringBuilder();
        lua.Append("-- Generated by tools/gamedata (`dotnet run --project tools/gamedata -- professions`) from the installed WoW Forever\n");
        lua.Append($"-- client's profession tables ({game.Product} {game.Version}). Do not edit: run the tool again after a game update.\n");
        lua.Append("-- Where the addon's data and the game disagree, the game's: a Codex recipe's required skill and rank\n");
        lua.Append("-- (Lookup/Codex.lua, decodeItem) and a guide craft goal's reagents (Core/Guides.lua, Own.packedGoals).\n\n");
        lua.Append("local ADDON, ns = ...\n\nns.GameCrafts = {\n");
        lua.Append($"\tbuild = \"{game.Version}\",\n\t-- recipe item = {{ skill line, rank }}\n\trecipes = {{\n");
        foreach (var (id, r) in fixRecipes) lua.Append($"\t\t[{id}] = {{ {r.Skill}, {r.Rank} }}, -- {r.Name}\n");
        lua.Append("\t},\n\t-- craft spell = { { item, itemName, count }, ... }\n\treagents = {\n");
        foreach (var (spell, list) in fixReagents)
            lua.Append($"\t\t[{spell}] = {{ {string.Join(", ", list.Select(r => $"{{ item = {r.Item}, itemName = \"{Escape(r.Name)}\", count = {r.Count} }}"))} }},\n");
        lua.Append("\t},\n}\n");

        Console.WriteLine($"guide crafts {crafts}: {fixReagents.Count} reagent lists fixed, {ranks} yellow/grey ranks to decide");
        Console.WriteLine($"codex recipes {recipes}: {fixRecipes.Count} skill ranks fixed, {absent} not in the client's item table");
        var text = lua.ToString().Replace("\n", "\r\n");
        foreach (var path in new[] {
            Path.Combine(repo, "addon", "AzerothRoute", "Core", "GameCrafts.lua"),
            Path.Combine(repo, "tools", "fork", "files", "Core", "GameCrafts.lua") })
        {
            File.WriteAllText(path, text, new UTF8Encoding(false));
            Console.WriteLine("wrote " + Path.GetRelativePath(repo, path));
        }
        return 0;
    }

    static List<int> Ints(object? v) => v is Array a ? a.Cast<object>().Select(Convert.ToInt32).ToList() : new List<int>();

    static int? Num(string line, string key)
    {
        var m = Regex.Match(line, $"\\b{key} = (\\d+)");
        return m.Success ? int.Parse(m.Groups[1].Value) : null;
    }

    static bool Same(List<Reagent> a, List<Reagent> b) =>
        a.Count == b.Count && a.OrderBy(r => r.Item).Zip(b.OrderBy(r => r.Item)).All(p => p.First.Item == p.Second.Item && p.First.Count == p.Second.Count);

    static string Show(List<Reagent> list) => list.Count == 0 ? "none" : string.Join(", ", list.Select(r => $"{r.Item} x{r.Count}"));

    static string Unescape(string s) => Regex.Replace(s, "\\\\(.)", m => m.Groups[1].Value switch { "n" => "\n", "t" => "\t", var c => c });

    static string Escape(string s) => s.Replace("\\", "\\\\").Replace("\"", "\\\"");
}
