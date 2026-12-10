using System.Globalization;
using System.Text;
using DBCD;

namespace GameData;

// Extracts WoW Forever's class, specialization, rune, talent, cooldown, duration, dispel,
// and proc-triggered aura data into addon/AzerothRoute/UI/AuraGameData.lua.
static class Auras
{
    sealed record ClassSpec(string Class, string Spec);

    static readonly string[] ClassOrder =
    [
        "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
        "SHAMAN", "MAGE", "WARLOCK", "DRUID"
    ];

    static readonly Dictionary<string, string[]> ClassSpecs = new(StringComparer.Ordinal)
    {
        ["WARRIOR"] = ["arms", "fury", "protection"],
        ["PALADIN"] = ["holy", "protection", "retribution"],
        ["HUNTER"] = ["beastmastery", "marksmanship", "survival"],
        ["ROGUE"] = ["assassination", "combat", "subtlety"],
        ["PRIEST"] = ["discipline", "holy", "shadow"],
        ["SHAMAN"] = ["elemental", "enhancement", "restoration"],
        ["MAGE"] = ["arcane", "fire", "frost"],
        ["WARLOCK"] = ["affliction", "demonology", "destruction"],
        ["DRUID"] = ["balance", "feral", "restoration"],
    };

    // SkillLine.ID -> (classToken, specKey). Verified against SkillLine.db2 CategoryID == 7 on Forever.
    static readonly Dictionary<int, ClassSpec> SkillLineMap = new()
    {
        // WARRIOR
        [26] = new("WARRIOR", "arms"),
        [256] = new("WARRIOR", "fury"),
        [257] = new("WARRIOR", "protection"),
        // PALADIN
        [594] = new("PALADIN", "holy"),
        [267] = new("PALADIN", "protection"),
        [184] = new("PALADIN", "retribution"),
        // HUNTER
        [50] = new("HUNTER", "beastmastery"),
        [163] = new("HUNTER", "marksmanship"),
        [51] = new("HUNTER", "survival"),
        // ROGUE
        [253] = new("ROGUE", "assassination"),
        [38] = new("ROGUE", "combat"),
        [39] = new("ROGUE", "subtlety"),
        [40] = new("ROGUE", ""), // Poisons
        // PRIEST
        [613] = new("PRIEST", "discipline"),
        [56] = new("PRIEST", "holy"),
        [78] = new("PRIEST", "shadow"),
        // SHAMAN
        [375] = new("SHAMAN", "elemental"),
        [373] = new("SHAMAN", "enhancement"),
        [374] = new("SHAMAN", "restoration"),
        // MAGE
        [237] = new("MAGE", "arcane"),
        [8] = new("MAGE", "fire"),
        [6] = new("MAGE", "frost"),
        // WARLOCK
        [355] = new("WARLOCK", "affliction"),
        [354] = new("WARLOCK", "demonology"),
        [593] = new("WARLOCK", "destruction"),
        // DRUID
        [574] = new("DRUID", "balance"),
        [134] = new("DRUID", "feral"),
        [573] = new("DRUID", "restoration"),
    };

    // Extra Forever class/rune skill lines matched via single-class ClassMask bit (exclude SoD Engraving recipes).
    static readonly HashSet<int> ClassMaskSkillLines = [2885];

    static readonly (string Class, string Spec, int[] SpellIDs)[] ForeverProcSeeds =
    [
        ("WARLOCK", "affliction", [17941]), // Shadow Trance (Nightfall)
        ("WARLOCK", "demonology", [440873]), // Decimation
        ("MAGE", "arcane", [12536, 400589, 400573]), // Clearcasting, Missile Barrage, Arcane Blast debuff
        ("MAGE", "frost", [400670, 400669]), // Fingers of Frost
        ("MAGE", "fire", [400625, 1312934]), // Heating Up, Wake of Fire
        ("DRUID", "balance", [16870, 16886, 408255]), // Clearcasting, Nature's Grace, Eclipse
        ("SHAMAN", "elemental", [16246]), // Clearcasting
        ("SHAMAN", "enhancement", [16257, 408505]), // Flurry, Maelstrom Weapon
        ("HUNTER", "beastmastery", [6150]), // Quick Shots
        ("HUNTER", "marksmanship", [415407]), // Rapid Killing
        ("WARRIOR", "fury", [12880]), // Enrage
        ("WARRIOR", "arms", [1289681]), // Bloodthrill
        ("PRIEST", "holy", [1284536]), // Holy Purpose
        ("PALADIN", "holy", [437063]), // Infusion of Light
        ("PALADIN", "", [1311701, 1311703, 1311704, 1311705, 1328198, 1328206]), // Echo of Fury/Command/Righteousness/Justice/Light/Wisdom
        ("ROGUE", "assassination", [14143]), // Remorseless
        ("MAGE", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]), // Revelation
        ("WARLOCK", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]),
        ("PRIEST", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]),
        ("DRUID", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]),
        ("SHAMAN", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]),
        ("PALADIN", "", [1248808, 1323377, 1323392, 1323400, 1323410, 1323418, 1323419]),
    ];

    static readonly Dictionary<int, string> ClassByBit = new()
    {
        [1 << 0] = "WARRIOR",
        [1 << 1] = "PALADIN",
        [1 << 2] = "HUNTER",
        [1 << 3] = "ROGUE",
        [1 << 4] = "PRIEST",
        [1 << 6] = "SHAMAN",
        [1 << 7] = "MAGE",
        [1 << 8] = "WARLOCK",
        [1 << 10] = "DRUID",
    };

    static readonly Dictionary<int, string> TreeToClass = new()
    {
        [1117] = "WARRIOR",
        [1100] = "PALADIN",
        [1091] = "HUNTER",
        [1111] = "ROGUE",
        [1114] = "PRIEST",
        [1082] = "SHAMAN",
        [1112] = "MAGE",
        [1116] = "WARLOCK",
        [1089] = "DRUID",
    };

    static readonly HashSet<int> AuraEffects = [6, 27, 35, 65, 119, 128, 129, 143, 174];
    static readonly HashSet<int> HarmfulAuras = [3, 5, 7, 12, 25, 26, 27, 33, 66, 67, 87, 89, 134, 135];
    static readonly HashSet<int> EnemyTargets = [6, 15, 16, 22, 24, 25, 28, 36, 53, 56, 77, 87];
    static readonly HashSet<int> HelpfulAuras = [8, 4, 13, 14, 15, 16, 17, 18, 22, 29, 31, 32, 34, 36, 42, 43, 49, 51, 69, 73, 79, 84, 85, 99, 108, 138, 142, 192, 193, 226];
    static readonly HashSet<int> SelfOrFriendlyTargets = [1, 5, 7, 21, 30, 31, 35, 37, 41, 45, 57, 64];

    sealed class SpellMeta
    {
        public string Name = "";
        public int Icon;
        public int DurationMs;
        public bool InfiniteDuration;
        public int CooldownMs;
        public int MaxStacks;
        public string Dispel = "";
        public bool Passive;
        public bool HasAura;
        public bool HasHarmfulAura;
        public bool HasHelpfulAura;
        public bool HasEnemyTarget;
        public bool HasFriendlyTarget;
        public bool HasProcTrigger;
        public List<int> TriggeredSpells = [];
    }

    sealed class ClassSpellEntry
    {
        public int SpellID;
        public string Class = "";
        public string Spec = "";
        public bool Talent;
        public bool Proc;
    }

    public static int Write(Game game, string repo)
    {
        var spellNames = LoadSpellNames(game);
        var durations = LoadDurations(game);
        var dispelNames = LoadDispelNames(game);
        var metas = LoadSpellMeta(game, spellNames, durations, dispelNames);

        var collected = new Dictionary<(string Class, int SpellID), ClassSpellEntry>();
        CollectFromSkillLines(game, metas, collected);
        CollectFromTalents(game, metas, collected);
        CollectForeverProcs(metas, collected);
        ExpandTriggeredProcs(metas, collected);

        var outPath = Path.Combine(repo, "addon", "AzerothRoute", "UI", "AuraGameData.lua");
        Directory.CreateDirectory(Path.GetDirectoryName(outPath)!);
        WriteLua(outPath, game.Version, metas, collected);

        Console.WriteLine($"Wrote {outPath} ({collected.Count} class-spell entries across {ClassOrder.Length} classes, build {game.Version})");
        foreach (var cls in ClassOrder)
        {
            int count = collected.Keys.Count(k => k.Class == cls);
            int procs = collected.Values.Count(e => e.Class == cls && e.Proc);
            int talents = collected.Values.Count(e => e.Class == cls && e.Talent);
            Console.WriteLine($"  {cls,-8}: {count,4} spells ({talents,3} talent, {procs,3} proc)");
        }
        return 0;
    }

    static Dictionary<int, string> LoadSpellNames(Game game)
    {
        var map = new Dictionary<int, string>();
        foreach (var r in game.Rows("SpellName"))
        {
            string name = r.Str("Name_lang").Trim();
            if (name.Length > 0) map[r.Int("ID")] = name;
        }
        return map;
    }

    static Dictionary<int, int> LoadDurations(Game game)
    {
        var map = new Dictionary<int, int>();
        foreach (var r in game.Rows("SpellDuration"))
            map[r.Int("ID")] = r.Int("Duration");
        return map;
    }

    static Dictionary<int, string> LoadDispelNames(Game game)
    {
        var map = new Dictionary<int, string>();
        foreach (var r in game.Rows("SpellDispelType"))
        {
            string s = r.Str("InternalName");
            if (s.Length == 0) s = r.Str("Name_lang");
            if (s.Length > 0 && !s.Equals("None", StringComparison.OrdinalIgnoreCase))
                map[r.Int("ID")] = s;
        }
        return map;
    }

    static SpellMeta GetOrCreate(Dictionary<int, SpellMeta> metas, int spellID, Dictionary<int, string> names)
    {
        if (!metas.TryGetValue(spellID, out var m))
        {
            m = new SpellMeta();
            if (names.TryGetValue(spellID, out var n)) m.Name = n;
            metas[spellID] = m;
        }
        return m;
    }

    static Dictionary<int, SpellMeta> LoadSpellMeta(
        Game game,
        Dictionary<int, string> names,
        Dictionary<int, int> durations,
        Dictionary<int, string> dispels)
    {
        var metas = new Dictionary<int, SpellMeta>();

        var miscDiffSeen = new Dictionary<int, int>();
        foreach (var r in game.Rows("SpellMisc"))
        {
            int sid = r.Int("SpellID");
            int diff = r.Int("DifficultyID");
            if (miscDiffSeen.TryGetValue(sid, out int prevDiff) && prevDiff == 0 && diff != 0)
                continue;
            miscDiffSeen[sid] = diff;

            var m = GetOrCreate(metas, sid, names);
            m.Icon = r.Int("SpellIconFileDataID");
            int durIdx = r.Int("DurationIndex");
            if (durIdx > 0 && durations.TryGetValue(durIdx, out int durMs))
            {
                if (durMs < 0) m.InfiniteDuration = true;
                else m.DurationMs = durMs;
            }
            m.Passive = (FirstAttr(r, "Attributes") & 0x40L) != 0;
        }

        var cdDiffSeen = new Dictionary<int, int>();
        foreach (var r in game.Rows("SpellCooldowns"))
        {
            int sid = r.Int("SpellID");
            int diff = r.Int("DifficultyID");
            if (cdDiffSeen.TryGetValue(sid, out int prevDiff) && prevDiff == 0 && diff != 0)
                continue;
            cdDiffSeen[sid] = diff;

            int rec = Math.Max(r.Int("RecoveryTime"), r.Int("CategoryRecoveryTime"));
            if (rec > 0)
                GetOrCreate(metas, sid, names).CooldownMs = rec;
        }

        foreach (var r in game.Rows("SpellAuraOptions"))
        {
            if (r.Int("DifficultyID") != 0) continue;
            int stacks = r.Int("CumulativeAura");
            if (stacks > 1)
                GetOrCreate(metas, r.Int("SpellID"), names).MaxStacks = stacks;
        }

        foreach (var r in game.Rows("SpellCategories"))
        {
            if (r.Int("DifficultyID") != 0) continue;
            int disp = r.Int("DispelType");
            if (disp > 0 && dispels.TryGetValue(disp, out var dname))
                GetOrCreate(metas, r.Int("SpellID"), names).Dispel = dname;
        }

        foreach (var r in game.Rows("SpellEffect"))
        {
            if (r.Int("DifficultyID") != 0) continue;
            int sid = r.Int("SpellID");
            var m = GetOrCreate(metas, sid, names);
            int eff = r.Int("Effect");
            int aura = r.Int("EffectAura");
            if (AuraEffects.Contains(eff))
                m.HasAura = true;
            if (HarmfulAuras.Contains(aura))
                m.HasHarmfulAura = true;
            if (HelpfulAuras.Contains(aura))
                m.HasHelpfulAura = true;
            if (aura == 42)
                m.HasProcTrigger = true;
            foreach (int tgt in IntArray(r, "ImplicitTarget"))
            {
                if (EnemyTargets.Contains(tgt)) m.HasEnemyTarget = true;
                if (SelfOrFriendlyTargets.Contains(tgt)) m.HasFriendlyTarget = true;
            }
            int trig = r.Int("EffectTriggerSpell");
            if (trig > 0 && trig != sid && !m.TriggeredSpells.Contains(trig))
                m.TriggeredSpells.Add(trig);
        }

        return metas;
    }

    static void AddEntry(
        Dictionary<(string, int), ClassSpellEntry> collected,
        Dictionary<int, SpellMeta> metas,
        string cls, int spellID, string spec, bool talent, bool proc)
    {
        if (spellID <= 0 || !metas.TryGetValue(spellID, out var m)) return;
        if (string.IsNullOrWhiteSpace(m.Name) || IsJunkName(m.Name)) return;

        var key = (cls, spellID);
        if (!collected.TryGetValue(key, out var e))
        {
            e = new ClassSpellEntry { Class = cls, SpellID = spellID };
            collected[key] = e;
        }
        if (string.IsNullOrEmpty(e.Spec) && !string.IsNullOrEmpty(spec)) e.Spec = spec;
        if (talent) e.Talent = true;
        if (proc) e.Proc = true;
    }

    static void CollectFromSkillLines(
        Game game,
        Dictionary<int, SpellMeta> metas,
        Dictionary<(string, int), ClassSpellEntry> collected)
    {
        foreach (var r in game.Rows("SkillLineAbility"))
        {
            int sl = r.Int("SkillLine");
            int spellID = r.Int("Spell");
            int classMask = r.Int("ClassMask");

            if (SkillLineMap.TryGetValue(sl, out var cs))
            {
                AddEntry(collected, metas, cs.Class, spellID, cs.Spec, false, false);
            }
            else if (ClassMaskSkillLines.Contains(sl) && ClassByBit.TryGetValue(classMask, out var cls))
            {
                AddEntry(collected, metas, cls, spellID, "", false, false);
            }
        }
    }

    static void CollectFromTalents(
        Game game,
        Dictionary<int, SpellMeta> metas,
        Dictionary<(string, int), ClassSpellEntry> collected)
    {
        var treeOrders = new Dictionary<int, int>(); // SkillLineID -> spec column index 1..3
        var nodeToGroup = new Dictionary<int, int>();
        var groupToSpec = new Dictionary<(int Tree, int Group), int>();

        foreach (var r in game.Rows("TraitNodeGroupDisplayInfo"))
        {
            int tree = r.Int("TraitTreeID");
            if (!TreeToClass.ContainsKey(tree)) continue;
            int grp = r.Int("TraitNodeGroupID");
            int order = r.Int("OrderIndex");
            if (order is >= 0 and <= 2)
                groupToSpec[(tree, grp)] = order + 1;
        }
        foreach (var r in game.Rows("TraitNodeGroupXTraitNode"))
            nodeToGroup[r.Int("TraitNodeID")] = r.Int("TraitNodeGroupID");

        var nodeToEntries = new Dictionary<int, List<int>>();
        foreach (var r in game.Rows("TraitNodeXTraitNodeEntry"))
        {
            int nid = r.Int("TraitNodeID");
            if (!nodeToEntries.TryGetValue(nid, out var list))
            {
                list = [];
                nodeToEntries[nid] = list;
            }
            list.Add(r.Int("TraitNodeEntryID"));
        }

        var entryToDef = new Dictionary<int, int>();
        foreach (var r in game.Rows("TraitNodeEntry"))
            entryToDef[r.Int("ID")] = r.Int("TraitDefinitionID");

        var defTable = game.Table("TraitDefinition");
        bool hasVis = defTable.AvailableColumns.Contains("VisibleSpellID");
        bool hasOvr = defTable.AvailableColumns.Contains("OverridesSpellID");
        var defSpells = new Dictionary<int, int[]>();
        foreach (var r in defTable.Values)
        {
            int sp = r.Int("SpellID");
            int vis = hasVis ? r.Int("VisibleSpellID") : 0;
            int ovr = hasOvr ? r.Int("OverridesSpellID") : 0;
            defSpells[r.Int("ID")] = [sp, vis, ovr];
        }

        foreach (var r in game.Rows("TraitNode"))
        {
            int tree = r.Int("TraitTreeID");
            if (!TreeToClass.TryGetValue(tree, out var cls)) continue;
            int nid = r.Int("ID");
            string spec = "";
            if (nodeToGroup.TryGetValue(nid, out int grp) &&
                groupToSpec.TryGetValue((tree, grp), out int specCol) &&
                ClassSpecs.TryGetValue(cls, out var specs) &&
                specCol >= 1 && specCol <= specs.Length)
            {
                spec = specs[specCol - 1];
            }

            if (!nodeToEntries.TryGetValue(nid, out var entries)) continue;
            foreach (int eid in entries)
            {
                if (!entryToDef.TryGetValue(eid, out int defId) || !defSpells.TryGetValue(defId, out var ids))
                    continue;
                foreach (int sid in ids)
                {
                    if (sid > 0)
                        AddEntry(collected, metas, cls, sid, spec, true, false);
                }
            }
        }
    }

    static void CollectForeverProcs(
        Dictionary<int, SpellMeta> metas,
        Dictionary<(string, int), ClassSpellEntry> collected)
    {
        foreach (var (cls, spec, ids) in ForeverProcSeeds)
        {
            foreach (int sid in ids)
                AddEntry(collected, metas, cls, sid, spec, false, true);
        }

        // Pair passive talent entries with non-passive buff/debuff siblings sharing exact name + icon (or custom ID).
        var byName = new Dictionary<string, List<(int ID, SpellMeta Meta)>>(StringComparer.OrdinalIgnoreCase);
        foreach (var (sid, m) in metas)
        {
            if (m.Passive || m.Icon <= 0 || string.IsNullOrWhiteSpace(m.Name) || IsJunkName(m.Name))
                continue;
            if (m.DurationMs <= 0 && m.MaxStacks <= 1) continue;
            if (!byName.TryGetValue(m.Name, out var list))
            {
                list = [];
                byName[m.Name] = list;
            }
            list.Add((sid, m));
        }

        var snapshot = collected.Values.Where(e => e.Talent && metas.TryGetValue(e.SpellID, out var pm) && pm.Passive).ToList();
        foreach (var src in snapshot)
        {
            var pm = metas[src.SpellID];
            if (!byName.TryGetValue(pm.Name, out var siblings)) continue;
            foreach (var (sid, sm) in siblings)
            {
                if (sm.Icon != pm.Icon && sid < 400000) continue;
                AddEntry(collected, metas, src.Class, sid, src.Spec, false, !sm.HasEnemyTarget);
            }
        }
    }

    static void ExpandTriggeredProcs(
        Dictionary<int, SpellMeta> metas,
        Dictionary<(string, int), ClassSpellEntry> collected)
    {
        var queue = new Queue<(ClassSpellEntry Entry, int Depth)>();
        foreach (var e in collected.Values)
            queue.Enqueue((e, 0));

        while (queue.Count > 0)
        {
            var (src, depth) = queue.Dequeue();
            if (depth >= 2 || !metas.TryGetValue(src.SpellID, out var m))
                continue;

            foreach (int trigID in m.TriggeredSpells)
            {
                if (!metas.TryGetValue(trigID, out var tm)) continue;
                if (string.IsNullOrWhiteSpace(tm.Name) || IsJunkName(tm.Name)) continue;

                bool isAura = tm.HasAura || tm.DurationMs > 0 || tm.MaxStacks > 1;
                if (!isAura) continue;

                // Treat buff/proc effects triggered from passive talents or proc auras as procs
                bool markProc = !tm.Passive && (m.Passive || m.HasProcTrigger || src.Talent) && !tm.HasEnemyTarget;
                var key = (src.Class, trigID);
                bool existed = collected.ContainsKey(key);
                AddEntry(collected, metas, src.Class, trigID, src.Spec, false, markProc);
                if (!existed && collected.TryGetValue(key, out var added))
                    queue.Enqueue((added, depth + 1));
            }
        }
    }

    static string ClassifyCategory(ClassSpellEntry e, SpellMeta m)
    {
        if (e.Proc && !m.Passive) return "proc";
        if (m.HasAura || m.DurationMs > 0 || m.InfiniteDuration || m.MaxStacks > 1)
        {
            if (m.HasEnemyTarget || (m.HasHarmfulAura && !m.HasHelpfulAura))
                return "debuff";
            if (!m.Passive || m.HasHelpfulAura || m.HasFriendlyTarget || m.MaxStacks > 1)
                return "buff";
        }
        if (m.CooldownMs > 0 && !m.Passive) return "cd";
        return m.Passive ? "passive" : "ability";
    }

    static void WriteLua(
        string path,
        string build,
        Dictionary<int, SpellMeta> metas,
        Dictionary<(string, int), ClassSpellEntry> collected)
    {
        var sb = new StringBuilder();
        sb.AppendLine("-- Generated by tools/gamedata (`dotnet run --project tools/gamedata -- auras`) from the installed WoW Forever");
        sb.AppendLine($"-- client's spell & class tables ({build}). Do not edit: run the tool again after a game update.");
        sb.AppendLine();
        sb.AppendLine("local _, ns = ...");
        sb.AppendLine();
        sb.AppendLine("local D = {");
        sb.AppendLine($"\tbuild = \"{LuaStr(build)}\",");
        sb.AppendLine("\tspecs = {");
        foreach (var cls in ClassOrder)
        {
            var specs = string.Join(", ", ClassSpecs[cls].Select(s => $"\"{s}\""));
            sb.AppendLine($"\t\t{cls} = {{ {specs} }},");
        }
        sb.AppendLine("\t},");

        // Flat spell metadata (deduplicated by SpellID; primary class kept when multiple share a rune/effect)
        var uniqueByID = new SortedDictionary<int, (ClassSpellEntry Entry, SpellMeta Meta)>();
        foreach (var e in collected.Values.OrderBy(x => Array.IndexOf(ClassOrder, x.Class)).ThenBy(x => x.SpellID))
        {
            if (!uniqueByID.ContainsKey(e.SpellID) && metas.TryGetValue(e.SpellID, out var m))
                uniqueByID[e.SpellID] = (e, m);
        }

        sb.AppendLine("\t-- [spellID] = { class, name, icon, cat, durSec, cdSec, stacks, dispel, spec, flags }");
        sb.AppendLine("\t-- flags: 1=passive, 2=talent, 4=proc");
        sb.AppendLine("\tspells = {");
        foreach (var (sid, pair) in uniqueByID)
        {
            var (e, m) = pair;
            string cat = ClassifyCategory(e, m);
            int flags = (m.Passive ? 1 : 0) | (e.Talent ? 2 : 0) | (e.Proc ? 4 : 0);
            string durStr = m.DurationMs > 0 ? FormatNum(m.DurationMs / 1000.0) : (m.InfiniteDuration ? "-1" : "0");
            string cdStr = m.CooldownMs > 0 ? FormatNum(m.CooldownMs / 1000.0) : "0";
            sb.AppendLine($"\t\t[{sid}] = {{ \"{e.Class}\", \"{LuaStr(m.Name)}\", {m.Icon}, \"{cat}\", {durStr}, {cdStr}, {m.MaxStacks}, \"{LuaStr(m.Dispel)}\", \"{e.Spec}\", {flags} }},");
        }
        sb.AppendLine("\t},");

        // Multi-rank grouped catalog per class for instant AuraSpellIndex search & rank expansion
        sb.AppendLine("\t-- Grouped ranks per class: { name, cat, icon, primaryID, ranks, spec, flags }");
        sb.AppendLine("\tbyClass = {");
        foreach (var cls in ClassOrder)
        {
            sb.AppendLine($"\t\t{cls} = {{");
            var classEntries = collected.Values
                .Where(e => e.Class == cls && metas.ContainsKey(e.SpellID))
                .GroupBy(e => metas[e.SpellID].Name, StringComparer.OrdinalIgnoreCase)
                .OrderBy(g => g.Key, StringComparer.OrdinalIgnoreCase);

            foreach (var grp in classEntries)
            {
                var ordered = grp.OrderBy(e => e.SpellID).ToList();
                var rep = ordered[^1];
                var m = metas[rep.SpellID];
                // Prefer non-passive active spell or highest icon spell if mixed passive/active share name
                var activeRep = ordered.LastOrDefault(e => !metas[e.SpellID].Passive);
                if (activeRep != null)
                {
                    rep = activeRep;
                    m = metas[rep.SpellID];
                }
                string cat = ClassifyCategory(rep, m);
                int flags = (ordered.All(x => metas[x.SpellID].Passive) ? 1 : 0)
                    | (ordered.Any(x => x.Talent) ? 2 : 0)
                    | (ordered.Any(x => x.Proc) ? 4 : 0);
                string spec = ordered.Select(x => x.Spec).FirstOrDefault(s => !string.IsNullOrEmpty(s)) ?? "";
                var rankList = ordered.Any(x => !metas[x.SpellID].Passive)
                    ? ordered.Where(x => !metas[x.SpellID].Passive).ToList()
                    : ordered;
                string ranks = string.Join(", ", rankList.Select(x => x.SpellID));
                sb.AppendLine($"\t\t\t{{ name = \"{LuaStr(m.Name)}\", cat = \"{cat}\", icon = {m.Icon}, primaryID = {rep.SpellID}, ranks = {{ {ranks} }}, spec = \"{spec}\", flags = {flags} }},");
            }
            sb.AppendLine("\t\t},");
        }
        sb.AppendLine("\t},");
        sb.AppendLine("}");
        sb.AppendLine();
        sb.AppendLine("ns.AuraGameData = D");
        File.WriteAllText(path, sb.ToString(), new UTF8Encoding(false));
    }

    static bool IsJunkName(string name)
    {
        return name.Contains("[PH]", StringComparison.OrdinalIgnoreCase)
            || name.Contains("[DND]", StringComparison.OrdinalIgnoreCase)
            || name.Contains("[NYI]", StringComparison.OrdinalIgnoreCase)
            || name.StartsWith("Engrave ", StringComparison.OrdinalIgnoreCase)
            || name.StartsWith("ZZOLD", StringComparison.OrdinalIgnoreCase)
            || name.StartsWith("OLD ", StringComparison.OrdinalIgnoreCase);
    }

    static long FirstAttr(DBCDRow row, string col)
    {
        var v = row[col];
        if (v is Array a && a.Length > 0) return Convert.ToInt64(a.GetValue(0));
        return v == null ? 0 : Convert.ToInt64(v);
    }

    static IEnumerable<int> IntArray(DBCDRow row, string col)
    {
        var v = row[col];
        if (v is Array a)
        {
            foreach (var item in a) yield return Convert.ToInt32(item);
        }
        else if (v != null)
        {
            yield return Convert.ToInt32(v);
        }
    }

    static string FormatNum(double v) => v.ToString("0.##", CultureInfo.InvariantCulture);

    static string LuaStr(string s) => s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\r", "").Replace("\n", " ");
}
