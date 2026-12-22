using System.Text.Json;
using DBCD;
using TACTSharp;

namespace GameData;

// The installed client: its build (TACTSharp reads the local CASC storage) and its DB2 tables (DBCD, with
// WoWDBDefs' definitions downloaded per table and cached under tools/gamedata/cache), with the hotfixes the
// server sent the client applied (its DBCache.bin): rows the server added or changed after the build shipped.
sealed class Game
{
    public string Version { get; }
    public string? Hotfix { get; }
    readonly DBCD.IO.HotfixReader? hotfixes;
    public string Product { get; }
    readonly DBCD.DBCD dbcd;
    readonly BuildInstance build;
    readonly string wowDir;
    readonly Dictionary<string, uint> fdids;
    readonly Dictionary<string, IDBCDStorage> tables = new(StringComparer.OrdinalIgnoreCase);

    public Game(string wowDir, string product, string cacheDir, string? hotfix)
    {
        Hotfix = hotfix;
        this.wowDir = wowDir;
        if (hotfix != null) hotfixes = new DBCD.IO.HotfixReader(hotfix);
        Product = product;
        // TACTSharp (its CDN cache) and DBCD (DBDCache, EnumCache) keep their files under the working folder:
        // all of it goes in the tool's own cache.
        Directory.CreateDirectory(cacheDir);
        Directory.SetCurrentDirectory(cacheDir);
        build = new BuildInstance();
        build.LoadLocal(wowDir, product);
        build.Load();
        Version = VersionOf(wowDir, product);
        fdids = Manifest(cacheDir);
        dbcd = new DBCD.DBCD(new Storage(build, fdids), new DBCD.Providers.GithubDBDProvider(true), new DBCD.Providers.GithubEnumProvider(true));
    }

    public IDBCDStorage Table(string name)
    {
        if (!tables.TryGetValue(name, out var t))
        {
            t = dbcd.Load(name, Version, Locale.EnUS);
            if (hotfixes != null) t.ApplyingHotfixes(hotfixes);
            tables[name] = t;
        }
        return t;
    }

    // The table as another language's client has it (`locale` as in "deDE"), without hotfixes.
    public IDBCDStorage Table(string name, string locale)
    {
        var other = new BuildInstance();
        other.Settings.Locale = Enum.Parse<RootInstance.LocaleFlags>(locale);
        other.LoadLocal(wowDir, Product);
        other.Load();
        return new DBCD.DBCD(new Storage(other, fdids), new DBCD.Providers.GithubDBDProvider(true), new DBCD.Providers.GithubEnumProvider(true))
            .Load(name, Version, Enum.Parse<Locale>(locale, true));
    }

    public byte[] File(uint fdid) => build.OpenFileByFDID(fdid);

    public IEnumerable<DBCDRow> Rows(string table) => Table(table).Values;

    // The installed product's version, from .build.info (e.g. 1.60.1.71309).
    static string VersionOf(string wowDir, string product)
    {
        var lines = System.IO.File.ReadAllLines(Path.Combine(wowDir, ".build.info"));
        var head = lines[0].Split('|').Select(h => h.Split('!')[0]).ToList();
        int pi = head.IndexOf("Product"), vi = head.IndexOf("Version");
        foreach (var line in lines.Skip(1))
        {
            var f = line.Split('|');
            if (f.Length > Math.Max(pi, vi) && f[pi] == product) return f[vi];
        }
        throw new Exception($"product {product} is not in .build.info");
    }

    // The hotfix cache of the product's install folder (the `_name_` folder whose .flavor.info names the
    // product): <folder>/Cache/ADB/enUS/DBCache.bin, or null when the client has none yet.
    public static string? FindHotfix(string wowDir, string product)
    {
        foreach (var dir in Directory.GetDirectories(wowDir, "_*_"))
        {
            var flavor = Path.Combine(dir, ".flavor.info");
            var cache = Path.Combine(dir, "Cache", "ADB", "enUS", "DBCache.bin");
            if (System.IO.File.Exists(flavor) && System.IO.File.ReadAllLines(flavor).Any(l => l.Trim() == product) && System.IO.File.Exists(cache)) return cache;
        }
        return null;
    }

    // Table name -> DB2 FileDataID, from WoWDBDefs' manifest.json (downloaded once into the cache).
    static Dictionary<string, uint> Manifest(string cacheDir)
    {
        Directory.CreateDirectory(cacheDir);
        var path = Path.Combine(cacheDir, "manifest.json");
        if (!System.IO.File.Exists(path))
            System.IO.File.WriteAllText(path, new HttpClient().GetStringAsync("https://raw.githubusercontent.com/wowdev/WoWDBDefs/master/manifest.json").Result);
        var fdids = new Dictionary<string, uint>(StringComparer.OrdinalIgnoreCase);
        foreach (var e in JsonDocument.Parse(System.IO.File.ReadAllText(path)).RootElement.EnumerateArray())
            if (e.TryGetProperty("db2FileDataID", out var id) && id.ValueKind == JsonValueKind.Number)
                fdids[e.GetProperty("tableName").GetString()!] = id.GetUInt32();
        return fdids;
    }

    sealed class Storage(BuildInstance build, Dictionary<string, uint> fdids) : DBCD.Providers.IDBCProvider
    {
        public Stream StreamForTableName(string tableName, string _)
        {
            if (!fdids.TryGetValue(tableName, out var fdid)) throw new KeyNotFoundException($"{tableName} is not in WoWDBDefs' manifest");
            return new MemoryStream(build.OpenFileByFDID(fdid));
        }
    }
}

static class RowExt
{
    public static int Int(this DBCDRow r, string field) => Convert.ToInt32(r[field]);
    public static string Str(this DBCDRow r, string field) => r[field]?.ToString() ?? "";
}
