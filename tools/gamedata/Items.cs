using System.Text;
using System.Text.RegularExpressions;

namespace GameData;

// The addon's item stats against the installed build -> addon/AzerothRoute_ItemDB/Game.lua (and its fork copy,
// tools/fork/files/ItemDB/Game.lua), which the data addon registers over Items.lua (Classic Era) and Forever.lua
// (ForeverLevelingBiS).
//
// The client keeps an item's level, required level, quality, slot, class, subclass and weapon speed as values
// (ItemSparse, Item), but not its stats: those come from formulas over the item's level and quality.
//   primary stat = round(StatPercentEditor / 10000 * RandPropPoints[ilvl].Good|Superior|Epic[slot group])
//   armor        = round(ItemArmorQuality[ilvl][quality] * ItemArmorTotal[ilvl][material] * ArmorLocation[slot][material]);
//                  a shield's is ItemArmorShield[ilvl][quality]
//   damage       = ItemDamage<table>[ilvl][quality] * speed, spread by DmgVariance
// Which slot group and which damage table a kind of item uses is fitted on the items whose level and quality the
// addon and the game already agree on: a kind whose fit is not clear (under 70% of its items, or too few) is left
// as the addon has it, and so are the stats no formula here gives (ratings, spell power, resistances). A weapon
// the item flags mark as a caster's (0x100 in the last of ItemSparse's Flags, in this layout) is a kind of its
// own. Items the addon does not hold are not added: the gear advice reads the client's own stats for them.
static class Items
{
    sealed record GItem(int Id, string Name, int Inv, int Ilvl, int Req, int Q, int Class, int Sub, int Delay, double Var,
        List<int> StatType, List<int> Pct, bool Caster);

    sealed class Entry
    {
        public int Inv, Ilvl, Req, Q, Class, Sub;
        public List<(string K, int V)> Tokens = new();

        public static Entry Parse(string s)
        {
            var f = s.Split(' ');
            var e = new Entry { Inv = int.Parse(f[0]), Ilvl = int.Parse(f[1]), Req = int.Parse(f[2]), Q = int.Parse(f[3]), Class = int.Parse(f[4]), Sub = int.Parse(f[5]) };
            foreach (Match m in Regex.Matches(string.Join(" ", f.Skip(6)), "([a-z]+)(-?\\d+)"))
                e.Tokens.Add((m.Groups[1].Value, int.Parse(m.Groups[2].Value)));
            return e;
        }

        public int? Get(string k) => Tokens.Any(t => t.K == k) ? Tokens.First(t => t.K == k).V : null;
        public void Remove(string k) => Tokens.RemoveAll(t => t.K == k);

        // Same place as Items.lua's entries: primary stats, armor, the other stats, damage, class mask, unique.
        public void Set(string k, int v)
        {
            var i = Tokens.FindIndex(t => t.K == k);
            if (i >= 0) { Tokens[i] = (k, v); return; }
            var at = Tokens.FindIndex(t => Rank(t.K) > Rank(k));
            Tokens.Insert(at < 0 ? Tokens.Count : at, (k, v));
        }

        static double Rank(string k) => Array.IndexOf(Primary, k) is var p and >= 0 ? p / 10.0
            : k switch { "armor" => 1, "dmin" => 3, "dmax" => 4, "speed" => 5, "cls" => 6, "uniq" => 7, _ => 2 };

        public override string ToString() =>
            $"{Inv} {Ilvl} {Req} {Q} {Class} {Sub}" + string.Concat(Tokens.Select(t => $" {t.K}{t.V}"));

        public Entry Clone() => new() { Inv = Inv, Ilvl = Ilvl, Req = Req, Q = Q, Class = Class, Sub = Sub, Tokens = new(Tokens) };
    }

    static readonly string[] Primary = { "str", "agi", "sta", "int", "spi" };
    static readonly Dictionary<int, string> StatToken = new() { [4] = "str", [3] = "agi", [7] = "sta", [5] = "int", [6] = "spi" };
    static readonly string[] DamageTables = { "ItemDamageOneHand", "ItemDamageTwoHand", "ItemDamageRanged", "ItemDamageThrown",
        "ItemDamageWand", "ItemDamageOneHandCaster", "ItemDamageTwoHandCaster" };
    const int Weapon = 2, Armor = 4, Shield = 6, Robe = 20, Chest = 5, Back = 16, CasterWeapon = 0x100;

    public static int Write(Game game, string repo)
    {
        var dir = Path.Combine(repo, "addon", "AzerothRoute_ItemDB");
        var addon = new Dictionary<int, string>();
        foreach (var file in new[] { "Items.lua", "Forever.lua" })
            foreach (var (id, s) in Registered(Path.Combine(dir, file))) addon[id] = s;
        var invs = addon.Values.Select(s => int.Parse(s.Split(' ')[0])).ToHashSet();

        var itemRows = game.Rows("Item").ToDictionary(r => r.Int("ID"));
        var items = new Dictionary<int, GItem>();
        foreach (var r in game.Rows("ItemSparse"))
        {
            if (!itemRows.TryGetValue(r.Int("ID"), out var it)) continue;
            items[r.Int("ID")] = new GItem(r.Int("ID"), r.Str("Display_lang"), r.Int("InventoryType"), r.Int("ItemLevel"), r.Int("RequiredLevel"),
                r.Int("OverallQualityID"), it.Int("ClassID"), it.Int("SubclassID"), r.Int("ItemDelay"), Convert.ToDouble(r["DmgVariance"]),
                Ints(r["StatModifier_bonusStat"]), Ints(r["StatPercentEditor"]), Ints(r["Flags"]) is { Count: > 0 } fl && (fl[^1] & CasterWeapon) != 0);
        }

        var budget = new Dictionary<int, Dictionary<int, List<int>>>();
        foreach (var r in game.Rows("RandPropPoints"))
            budget[r.Int("ID")] = new() { [2] = Ints(r["Good"]), [3] = Ints(r["Superior"]), [4] = Ints(r["Epic"]) };
        var armorQuality = game.Rows("ItemArmorQuality").ToDictionary(r => r.Int("ID"), r => Doubles(r["Qualitymod"]));
        var armorTotal = game.Rows("ItemArmorTotal").ToDictionary(r => r.Int("ItemLevel"),
            r => new[] { 0, Convert.ToDouble(r["Cloth"]), Convert.ToDouble(r["Leather"]), Convert.ToDouble(r["Mail"]), Convert.ToDouble(r["Plate"]) });
        var armorLocation = game.Rows("ArmorLocation").ToDictionary(r => r.Int("ID"),
            r => new[] { 0, Convert.ToDouble(r["Clothmodifier"]), Convert.ToDouble(r["Leathermodifier"]), Convert.ToDouble(r["Chainmodifier"]), Convert.ToDouble(r["Platemodifier"]) });
        var shield = game.Rows("ItemArmorShield").ToDictionary(r => r.Int("ItemLevel"), r => Ints(r["Quality"]));
        var damage = DamageTables.ToDictionary(t => t, t => game.Rows(t).ToDictionary(r => r.Int("ItemLevel"), r => Doubles(r["Quality"])));

        Dictionary<string, int>? Stats(GItem g, int group)
        {
            if (!budget.TryGetValue(g.Ilvl, out var b) || !b.TryGetValue(Math.Min(g.Q, 4), out var points) || group >= points.Count) return null;
            var st = new Dictionary<string, int>();
            for (int i = 0; i < g.StatType.Count && i < g.Pct.Count; i++)
                if (StatToken.TryGetValue(g.StatType[i], out var k) && g.Pct[i] > 0)
                    st[k] = st.GetValueOrDefault(k) + (int)Math.Floor(g.Pct[i] * points[group] / 10000.0 + 0.5);
            return st;
        }
        bool HasPrimary(GItem g) => g.StatType.Where((t, i) => StatToken.ContainsKey(t) && i < g.Pct.Count && g.Pct[i] > 0).Any();
        int? ArmorOf(GItem g)
        {
            if (g.Class != Armor || g.Q > 6) return null;
            if (g.Sub == Shield) return shield.TryGetValue(g.Ilvl, out var s) && g.Q < s.Count ? s[g.Q] : null;
            int mat = g.Inv == Back ? 1 : g.Sub;
            if (mat < 1 || mat > 4 || !armorQuality.TryGetValue(g.Ilvl, out var q) || !armorTotal.TryGetValue(g.Ilvl, out var tot)
                || !armorLocation.TryGetValue(g.Inv == Robe ? Chest : g.Inv, out var loc) || g.Q >= q.Count) return null;
            return (int)Math.Floor(q[g.Q] * tot[mat] * loc[mat] + 0.5);
        }
        (int Min, int Max)? DamageOf(GItem g, string table)
        {
            if (g.Delay <= 0 || !damage[table].TryGetValue(g.Ilvl, out var dps) || g.Q >= dps.Count) return null;
            var avg = dps[g.Q] * g.Delay / 1000.0;
            return ((int)Math.Floor(avg * (1 - g.Var / 2)), (int)Math.Floor(avg * (1 + g.Var / 2) + 0.5));
        }

        // Fit: the items whose level and quality both sides agree on.
        var agreed = addon.Where(a => items.TryGetValue(a.Key, out var g) && Entry.Parse(a.Value) is var e && e.Ilvl == g.Ilvl && e.Q == g.Q)
            .Select(a => (G: items[a.Key], E: Entry.Parse(a.Value))).ToList();
        // A kind's best fit: 70% of at least ten items, and better than any other choice (two choices that give the same
        // values for an item both count it).
        static bool Clear(int best, int second, int n) => n >= 10 && best >= 0.7 * n && best > second;

        var statGroup = new Dictionary<int, int>();
        foreach (var kind in agreed.Where(x => HasPrimary(x.G)).GroupBy(x => x.G.Inv))
        {
            var hits = Enumerable.Range(0, 5).Select(grp => kind.Count(x => Stats(x.G, grp) is { } st
                && Primary.All(k => st.GetValueOrDefault(k) == (x.E.Get(k) ?? 0)))).ToList();
            var order = hits.Select((h, i) => (h, i)).OrderByDescending(p => p.h).ToList();
            var verdict = Clear(order[0].h, order[1].h, kind.Count());
            if (verdict) statGroup[kind.Key] = order[0].i;
            Console.WriteLine($"stats, slot {kind.Key}: group {order[0].i + 1} fits {order[0].h}/{kind.Count()}" + (verdict ? "" : " - left as the addon has it"));
        }

        var armorKinds = new HashSet<(int, int)>();
        foreach (var kind in agreed.Where(x => x.E.Get("armor") != null && ArmorOf(x.G) != null).GroupBy(x => (x.G.Inv, x.G.Sub)))
        {
            int hits = kind.Count(x => ArmorOf(x.G) == x.E.Get("armor")), n = kind.Count();
            var verdict = Clear(hits, -1, n);
            if (verdict) armorKinds.Add(kind.Key);
            if (!verdict || hits < n) Console.WriteLine($"armor, slot {kind.Key.Inv} subclass {kind.Key.Sub}: fits {hits}/{n}" + (verdict ? "" : " - left as the addon has it"));
        }

        // Two tables that give the same damage at these levels (a caster's and the plain one) both fit: the first listed wins.
        var weaponTable = new Dictionary<(int, bool), string>();
        foreach (var kind in agreed.Where(x => x.G.Class == Weapon && x.E.Get("dmin") != null && x.E.Get("speed") == x.G.Delay).GroupBy(x => (x.G.Sub, x.G.Caster)))
        {
            var hits = DamageTables.Select(t => (T: t, H: kind.Count(x => DamageOf(x.G, t) is { } d && d.Min == x.E.Get("dmin") && d.Max == x.E.Get("dmax"))))
                .OrderByDescending(p => p.H).ToList();
            var verdict = Clear(hits[0].H, -1, kind.Count());
            if (verdict) weaponTable[kind.Key] = hits[0].T;
            Console.WriteLine($"damage, weapon subclass {kind.Key.Sub}{(kind.Key.Caster ? " (caster)" : "")}: {hits[0].T} fits {hits[0].H}/{kind.Count()}" + (verdict ? "" : " - left as the addon has it"));
        }

        // The entries as the game has them, where they differ.
        var output = new SortedDictionary<int, string>();
        int header = 0, stats = 0, armor = 0, weapons = 0;
        foreach (var g in items.Values)
        {
            if ((g.Class != Weapon && g.Class != Armor) || !invs.Contains(g.Inv)) continue;
            if (!addon.TryGetValue(g.Id, out var s)) continue;
            var had = Entry.Parse(s);
            var e = had.Clone();
            (e.Inv, e.Ilvl, e.Req, e.Q, e.Class, e.Sub) = (g.Inv, g.Ilvl, g.Req, g.Q, g.Class, g.Sub);
            if (statGroup.TryGetValue(g.Inv, out var grp) && Stats(g, grp) is { } st)
                foreach (var k in Primary) { if (st.GetValueOrDefault(k) != 0) e.Set(k, st[k]); else e.Remove(k); }
            if (armorKinds.Contains((g.Inv, g.Sub)) && ArmorOf(g) is { } a) { if (a > 0) e.Set("armor", a); else e.Remove("armor"); }
            if (g.Class == Weapon && weaponTable.TryGetValue((g.Sub, g.Caster), out var table) && DamageOf(g, table) is { } d)
            { e.Set("dmin", d.Min); e.Set("dmax", d.Max); e.Set("speed", g.Delay); }

            var text = e.ToString();
            if (text == s) continue;
            output[g.Id] = text;
            if ((had.Inv, had.Ilvl, had.Req, had.Q, had.Class, had.Sub) != (e.Inv, e.Ilvl, e.Req, e.Q, e.Class, e.Sub)) header++;
            if (Primary.Any(k => had.Get(k) != e.Get(k))) stats++;
            if (had.Get("armor") != e.Get("armor")) armor++;
            if (had.Get("dmin") != e.Get("dmin") || had.Get("dmax") != e.Get("dmax") || had.Get("speed") != e.Get("speed")) weapons++;
        }

        var lua = new StringBuilder();
        lua.Append("-- Generated by tools/gamedata (`dotnet run --project tools/gamedata -- items`) from the installed WoW Forever\n");
        lua.Append($"-- client's item tables ({game.Product} {game.Version}{(game.Hotfix != null ? ", with the server's hotfixes" : "")}). Do not edit: run the tool again after a game update.\n");
        lua.Append("-- The items whose level, quality, slot, primary stats, armor or weapon damage the game has otherwise than\n");
        lua.Append("-- Items.lua and Forever.lua, as the game has them (same entry format); the stats no formula here gives\n");
        lua.Append("-- (ratings, spell power, resistances) stay theirs.\n\n");
        lua.Append("local DB = AzerothRoute and AzerothRoute.ItemDB\nif not (DB and DB.Register) then return end\n\nDB.Register(nil, {\n");
        foreach (var (id, text) in output) lua.Append($"[{id}]=\"{text}\",\n");
        lua.Append("})\n");

        Console.WriteLine($"addon items {addon.Count}, game items {items.Count}: {output.Count} entries written");
        Console.WriteLine($"  level/quality/slot {header}, primary stats {stats}, armor {armor}, weapon damage {weapons}");
        var data = lua.ToString().Replace("\n", "\r\n");
        foreach (var path in new[] { Path.Combine(dir, "Game.lua"), Path.Combine(repo, "tools", "fork", "files", "ItemDB", "Game.lua") })
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path)!);
            File.WriteAllText(path, data, new UTF8Encoding(false));
            Console.WriteLine("wrote " + Path.GetRelativePath(repo, path));
        }
        return 0;
    }

    // The entries of a data file's item table: the lines `[id]="..."` of its first DB.Register call.
    static IEnumerable<(int, string)> Registered(string file)
    {
        bool inside = false;
        foreach (var line in File.ReadLines(file))
        {
            if (!inside) { inside = line.StartsWith("DB.Register("); continue; }
            if (line.StartsWith("})")) yield break;
            var m = Regex.Match(line, "^\\[(\\d+)\\]=\"([^\"]*)\"");
            if (m.Success) yield return (int.Parse(m.Groups[1].Value), m.Groups[2].Value);
        }
    }

    static List<int> Ints(object? v) => v is Array a ? a.Cast<object>().Select(Convert.ToInt32).ToList() : new List<int>();
    static List<double> Doubles(object? v) => v is Array a ? a.Cast<object>().Select(Convert.ToDouble).ToList() : new List<double>();
}
