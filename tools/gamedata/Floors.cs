using DBCD;
using System.Globalization;
using System.Text;

namespace GameData;

// Floor plans of dungeons -> addon/AzerothRoute/Dungeons/Floors.lua. The client has no map of a dungeon, but it has
// the pictures its minimap shows indoors: one per room (group) of the dungeon's building (WMO), two pixels a yard
// from the room's lower corner, cut in blocks of 128 yards. This writes where each one goes, north up; the addon
// draws them by FileDataID, so it ships no art.
//
// A dungeon under the open sky has the minimap pictures of its terrain instead, one per map tile, cut to the part that
// is the dungeon; its stretches are the areas painted on that ground.
//
// The building's placement is in the map's WDT (one building, no terrain) or its _obj0 tiles. Its turn is rounded
// to a quarter, which textures can take; `slant` keeps the rest for what comes in world coordinates.
static class Floors
{
    const double Centre = 51200.0 / 3; // world 0 in a placement's coordinates

    // Where a boss stands (world coordinates; spots checked against the room they fall in): spawn points as recorded by
    // AzerothCore's world database, a few event bosses by hand. Key: the creature's id, or minus the encounter's id for
    // one with no single creature. Its floor is its height's, unless given.
    sealed record Boss(int Key, double North, double West, double Up, int Floor = 0);
    // A part the minimap has no picture of: its rooms, and the bosses in it.
    sealed record Blank(string Text, int[] Groups, int[] Npcs);
    // A stretch of the way: its rooms, a room whose name the game shows there (-1: none of its own), the boss whose
    // death opens the next one, and where who is in it is drawn (the building's own coordinates).
    sealed record Stretch(int[] Groups, int NameOf, int Boss, (double X, double Y) Spot);
    // A building of the dungeon. Skip: rooms on the outer side of the portal, roofs and landscape.
    sealed record Part(int Building, int[]? Skip = null)
    {
        // The rooms of each floor over the first; or where each one begins (a room's lowest point).
        public int[][] Upper = [];
        public double[] Heights = [];
        // The room a picture's number stands for, where the table counts them otherwise (-1: none).
        public Func<int, int> Room = g => g;
        // Pictures to leave out of a room that is mostly landscape.
        public Func<int, int, int, bool> Block = (group, x, y) => true;
        // Where a named stretch is drawn (yards on the plan), when its middle is no floor to stand on.
        public (string Name, double X, double Y)[] Spots = [];
        public int Floors => 1 + Math.Max(Upper.Length, Heights.Length);
        public int FloorOf(int room, double low) => Heights.Length > 0 ? 1 + Heights.Count(h => low >= h) : 2 + Array.FindIndex(Upper, u => u.Contains(room));
    }
    // Without Stretches they are made from the rooms' names, and nobody is known to come after another.
    // Ordered: the stretches follow one another, so an unnamed one is known by the named one beside it.
    // Wings: each building is a floor of its own, by this name.
    sealed record Dungeon(int Map, string Key, Part[] Parts, Boss[] Entrances, Boss[] Bosses)
    {
        public Blank[] Blanks = [];
        public Stretch[]? Stretches;
        public bool Ordered;
        public string[]? Wings;
    }

    // Under the open sky: the part of the map that is the dungeon (world coordinates).
    sealed record Ground(int Map, string Key, double North, double South, double West, double East, Boss[] Entrances, Boss[] Bosses);

    static readonly Ground[] Open =
    [
        new(209, "zulfarrak", 1990, 1150, 1370, 560, [In(1213.5, 841.6, 9)],
            [new(7795, 1698, 1211, 9), new(7273, 1660, 1187, 9), new(8127, 1816, 670, 15), new(7272, 1778, 860, 9), new(7271, 1912, 1016, 12),
             new(7796, 1881, 1200, 9), new(7275, 1886, 1200, 9), new(7267, 1727, 1017, 55), new(10080, 1546, 1015, 9), new(10081, 1864, 1152, 13),
             new(10082, 1674, 905, 9), new(7274, 1887, 1290, 46)]),
        new(309, "zulgurub", -11430, -12440, -1150, -2080, [In(-11916.1, -1230.5, 92.5)],
            [new(14517, -12292, -1380, 145), new(14507, -12030, -1708, 39), new(14510, -12326, -1577, 134), new(11382, -12168, -1927, 154),
             new(14509, -11701, -1999, 62), new(14515, -11562, -1628, 41), new(11380, -11516, -1275, 80), new(14834, -11787, -1649, 54),
             new(15114, -11688, -1737, 10), new(-788, -11901, -1906, 65)]),
        new(509, "ruins-of-ahnqiraj", -8380, -9950, 2420, 1000, [In(-8429.7, 1512.1, 32)],
            [new(15348, -8822, 1626, 20), new(15341, -9130, 1603, 27), new(15340, -8846, 2260, 21), new(15370, -9236, 1234, -64),
             new(15369, -9720, 1515, 28), new(15339, -9503, 2043, 105)]),
        // New in WoW Forever: nobody has recorded their portals or their bosses.
        new(2998, "excavation-site-wetlands", -3500, -4230, -1430, -2530, [], []),
        new(2999, "ruins-of-lordaeron", 1900, 1300, 500, -40, [], []),
        new(2959, "city-of-dalaran", 520, -150, 650, -60, [], []),
    ];

    static Boss In(double north, double west, double up, int floor = 0) => new(0, north, west, up, floor);

    static readonly Dungeon[] All =
    [
        new(389, "ragefire-chasm", [new(109483, [5, 6, 7, 8, 9, 10])], [In(3.8, -14.8, -18)],
            [new(11517, -148, 39, -39), new(11520, -245, 150, -19), new(11518, -377, 209, -22), new(11519, -385, 146, 8)]),
        // New in WoW Forever: nobody has recorded its portal or its bosses.
        new(3065, "the-hall-of-thanes", [new(7732775) { Block = HallBlock }], [], []),
        new(36, "deadmines", [new(108483, [36, 37, 38, 39])], [In(-16.4, -383.1, 62)],
            [new(644, -193, -448, 54), new(643, -289.6, -513.4, 50), new(3586, -153, -526, 51), new(1763, -177, -574, 19)])
        {
            Blanks = [new("The cove with the ship", [27, 29, 31, 33, 42, 43], [646, 647, 639, 645])],
            Ordered = true,
            Stretches = [new([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 35], -1, 0, (228, -32)), new([41], 41, 643, (122, 152)), new([18, 19, 20], -1, 0, (52, 108)),
             new([21], 21, 1763, (71, 40)), new([13, 14, 15, 16], -1, 0, (2, -46)), new([17], 17, 0, (-40, -12))],
        },
        new(43, "wailing-caverns", [new(7952328, [10, 11])], [In(-163.5, 132.9, -74)],
            [new(3671, 15, 297, -88), new(3669, -151, 414, -73), new(3653, -64, 319, -107), new(3670, 37, -241, -79), new(3674, -286, -313, -69),
             new(3673, -120, -25, -29), new(5775, -82, 32, -31), new(3654, 115, 240, -94), new(5912, 0, -56, -67)]),
        // Its courtyard is open ground, with no picture. The tower: the stair and Fenrus's room, Nandos's over it.
        new(33, "shadowfang-keep", [new(109971) { Upper = [
                [0, 1, 3, 4, 5, 6, 7, 11, 12, 18, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 62, 63, 64, 65, 66, 67, 68, 69],
                [8, 9, 10, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 70], [57, 76, 77]] }],
            [In(-229.1, 2109.2, 77, 1)],
            [new(3914, -252, 2123, 81), new(3886, -203, 2258, 76), new(3887, -275, 2297, 76), new(4278, -223, 2259, 103), new(4279, -237, 2146, 100),
             new(4274, -136, 2169, 129), new(3927, -121, 2162, 156), new(4275, -77, 2152, 156), new(3872, -192, 2125, 97, 1)]),
        new(48, "blackfathom-deeps", [new(109197)], [In(-151.9, 107, -40)],
            [new(4887, -442, 212, -53), new(4831, -300, 414, -57), new(6243, -413, 41, -48), new(12902, -622, -10, -23), new(4830, -747, -169, -51),
             new(4832, -819, -156, -26), new(4829, -848, -454, -34), new(12876, -782, -64, -45)]),
        new(34, "stormwind-stockade", [new(108631, [0])], [In(54.2, 0.3, -18)],
            [new(1696, 160, 1, -26), new(1666, 143, -72, -35), new(1717, 106, -106, -35), new(1663, 167, 135, -34), new(1716, 90, -137, -34), new(1720, 160, 46, -35)]),
        new(90, "gnomeregan", [new(109621, [53, 63]) { Heights = [-234, -186] }], [In(-332.2, -2.3, -151), In(-736.5, 2.7, -250)],
            [new(7361, -515, -139, -152), new(7079, -471, 48, -208), new(6235, -552, 503, -217), new(6229, -889, 361, -273), new(7800, -531, 670, -325), new(6228, -718, 565, -289)]),
        // Group 19 is the ground outside and the thorns' tops.
        new(47, "razorfen-kraul", [new(109523, [19])], [In(1943, 1544.6, 82)],
            [new(6168, 2143, 1582, 80), new(4424, 2082, 1464, 73), new(4428, 2146, 1411, 74), new(4420, 2203, 1640, 86), new(4422, 1994, 1976, 63),
             new(4421, 2190, 1864, 79), new(4425, 2201, 1978, 57), new(4842, 2119, 1695, 80)]),
        // Four buildings far apart, each with its own copy of the hall outside its portal.
        new(189, "scarlet-monastery", [new(7958652, [0, 1, 6, 8, 22, 23]) { Block = (group, x, y) => group != 20 || x > 0 }, new(7958653, [13, 18, 20, 22, 23, 24, 25]), new(7958654, [13, 14, 15, 16, 17, 18, 19]), new(7958650, [0, 17, 18, 19, 20, 21, 22, 23])],
            [In(1689, 1053.5, 19), In(255.3, -209.1, 19), In(1610.8, -323.4, 19), In(855.7, 1321.5, 19)],
            [new(3983, 1787, 1124, 8), new(4543, 1820, 1417, -8), new(6488, 1756, 1345, 19), new(6489, 1750, 1247, 18), new(6490, 1851, 1393, 20),
             new(3974, 120, -261, 19), new(6487, 148, -429, 18), new(3975, 1965, -432, 6),
             new(4542, 1159, 1354, 30), new(3977, 1202, 1399, 29), new(3976, 1154, 1398, 33)])
        { Wings = ["Graveyard", "Library", "Armory", "Cathedral"] },
        // Group 10 is the thorns over it all.
        new(129, "razorfen-downs", [new(109503, [10])], [In(2592.6, 1107.5, 51)],
            [new(7355, 2552, 857, 51), new(7356, 2611, 731, 55), new(7357, 2467, 671, 63), new(7354, 2365, 905, 29), new(8567, 2469, 1007, 24), new(7358, 2403, 961, 55)]),
        // 2, 11 and 40 are what is over the ring and its two halls.
        new(70, "uldaman", [new(109782, [2, 6, 11, 40, 42, 43, 47, 48, 50])], [In(-226.8, 49.1, -46), In(-214, 383.6, -39)],
            [new(6910, -226, 161, -45), new(-548, -355, 120, -44), new(7228, -236, 310, -48), new(7023, -164, 388, -36), new(7206, -38, 221, -48),
             new(7291, -10, 415, -47), new(4854, 57, 455, -41), new(2748, 104, 272, -52)]),
        new(349, "maraudon", [new(109415, [9, 20])], [In(1019.7, -458.3, -43), In(752.9, -616.5, -33)],
            [new(13282, 1130, -191, -80), new(12258, 979, -10, -63), new(13601, 135, -314, -174), new(12236, 749, -220, -48), new(12225, 726, 78, -87),
             new(12203, 357, -185, -60), new(13596, 42, -66, -200), new(12201, 28, 83, -124), new(12237, 770, -74, -56)]),
        // Three rings around a pit; the game names each ring and each great room.
        new(109, "sunken-temple", [new(5742583) { Heights = [-112, -80] }], [In(-319.2, 99.9, -132, 1)],
            [new(8580, -480, 97, -190, 1), new(8443, -460, 276, -90, 2), new(5709, -658, -36, -91, 2), new(5722, -667, 81, -91, 2), new(5719, -668, 103, -91, 2),
             new(5720, -459, 128, -92, 2), new(5721, -453, 137, -91, 2), new(5710, -426, -86, -88, 2), new(5711, -426, -94, -88, 2)])
        {
            Stretches = [new([93, 102, 104, 105, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121], -1, 0, (345, -120)),
             new([3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 27, 28, 29, 30], 3, 0, (530, -170)),
             new([15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26], 15, 0, (530, -170)),
             new([91], 91, 0, (465, -110)), new([101], 101, 0, (495, -120)),
             new([0], 0, 0, (495, -290)), new([1], 1, 0, (680, 0)), new([2], 2, 0, (505, 60))],
        },
        new(230, "blackrock-depths", [new(8446058, [45]) { Spots = [("The Molten Core", 881, 397), ("Shrine of Thaurissan", 534, 916)], Upper = [[2, 6, 8, 9, 10, 11, 12, 15, 17, 18, 19, 20, 21, 22, 23, 24, 26, 38, 39, 40, 44, 47]] }],
            [In(456.9, 34.1, -68, 1)],
            [new(9018, 311, -146, -70), new(9025, 616, -267, -84), new(9319, 608, -175, -84, 1), new(-230, 596, -188, -54, 2), new(9024, 530, -244, -43, 2), new(9017, 894, -267, -72, 1),
             new(9041, 823, -342, -50, 2), new(9056, 963, -344, -72, 1), new(-2791, 803, -357, -49, 2), new(9016, 702, 184, -72, 1), new(9033, 652, 21, -60, 2), new(8983, 847, 16, -54, 2),
             new(9537, 878, -153, -50, 2), new(9502, 869, -225, -44, 2), new(9499, 888, -178, -43, 2), new(9156, 1010, -239, -61, 1), new(-243, 1246, -240, -86), new(9938, 1381, -659, -92),
             new(9019, 1380, -832, -88), new(8923, 1135, -163, -75, 1)]),
        // 28, 35, 36 and 99 are the city's sky and spires; 11, 29-33, 49, 63-73 and 80 the streets outside.
        new(429, "dire-maul", [new(109280, [10, 11, 28, 29, 30, 31, 32, 33, 35, 36, 49, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 80, 99]) { Upper = [
                [12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 34, 38, 40, 46, 47, 48, 50, 51, 52, 53, 81, 84, 85, 90, 97, 98]] }],
            [In(44.4, -154.8, -3, 2), In(-201.1, -328.7, -3, 2), In(9.3, -837.1, -33, 1), In(-63, 159.9, -3, 2), In(31.6, 159.5, -3, 2), In(255.2, -16.1, -3, 2)],
            [new(11490, -35, -448, -38, 1), new(13280, 5, -438, -60, 1), new(14327, -5, -441, 16, 2), new(14354, 86, -198, -4, 2), new(11492, 275, -427, -120, 1),
             new(11489, 14, 476, -23, 1), new(11488, -84, 544, 29, 2), new(11487, 33, 576, -4, 2), new(11496, -38, 812, -29, 1), new(11486, 133, 626, -48, 1),
             new(14326, 411, -3, -25, 2), new(14322, 491, 97, -3, 2), new(14321, 357, 258, 12, 2), new(14323, 550, 534, -25, 2), new(14325, 628, 482, 29, 2),
             new(11501, 828, 481, 37, 2), new(11467, 129, 562, -4, 2)]),
        // Lower: the city's streets and what is over them; upper: from the entrance hall's top. 66 and 68 are the mountain outside.
        new(229, "blackrock-spire", [new(7952332, [66, 67, 68]) { Upper = [[0, 2, 4, 44, 54, 55],
                [1, 5, 6, 7, 8, 9, 10, 12, 13, 14, 21, 32, 33, 48, 49, 50, 52, 53, 59, 61, 62, 69],
                [15, 16, 17, 18, 19, 20, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 35, 51, 56, 57, 58, 60, 63, 64, 65]] }],
            [In(78.5, -225, 50, 3)],
            [new(9196, -23, -301, 32, 2), new(9236, -121, -482, 25, 1), new(9237, -17, -459, -19, 1), new(10596, -136, -566, 10, 1), new(10584, -14, -396, 49, 1),
             new(9736, -190, -476, 87, 3), new(10220, -194, -338, 64, 3), new(9568, -23, -486, 91, 3), new(9816, 144, -258, 96, 4), new(10429, 159, -444, 122, 4),
             new(10339, 211, -398, 111, 4), new(10430, 124, -564, 107, 4), new(10363, 36, -286, 111, 4), new(9198, -48, -317, 43, 2), new(9219, -37, -442, 32, 2),
             new(10263, -112, -324, 64, 3), new(9217, -31, -361, 32, 2), new(9596, -27, -429, -19, 1), new(9718, -90, -291, 71, 3), new(10509, 165, -342, 111, 4),
             new(10264, 76, -335, 92, 4), new(10376, -106, -402, 34, 1), new(10899, 145, -243, 111, 4)]),
        new(289, "scholomance", [new(111490) { Upper = [[3, 4, 8, 10, 11, 12, 15, 16, 17, 18], [0, 1, 2, 5, 7, 9, 13, 14]] }], [In(196.4, 127, 135, 3)],
            [new(10506, 325, 94, 102, 3), new(10503, 268, 74, 96, 2), new(11622, 137, 172, 96, 2), new(10433, 150, 116, 105, 2), new(10432, 143, 99, 105, 2), new(10508, -25, 141, 84, 2),
             new(10505, 87, -2, 85, 2), new(11261, 182, -95, 85, 2), new(10901, 275, 1, 85, 2), new(10507, 103, -2, 75, 1), new(10504, 179, -91, 71, 1),
             new(10502, 266, 1, 75, 1), new(1853, 181, -5, 76, 2)]),
        // The table still counts seven small rooms the building no longer has (32 to 38).
        new(329, "stratholme", [new(7956013) { Room = g => g < 32 ? g : g < 39 ? -1 : g - 7 }], [In(3395.1, -3380.3, 143), In(3593.2, -3646.6, 139)],
            [new(10558, 3596, -3510, 138), new(10808, 3652, -3190, 127), new(11032, 3621, -3127, 136), new(10997, 3574, -2937, 125), new(10811, 3456, -3103, 137),
             new(10813, 3416, -3045, 137), new(10516, 3707, -3413, 132), new(10436, 3855, -3716, 148), new(10437, 3855, -3529, 144), new(10438, 4036, -3648, 136),
             new(10435, 3663, -3619, 138), new(10439, 4033, -3390, 120), new(10440, 4036, -3336, 115), new(10393, 3482, -3318, 131), new(10809, 4001, -3585, 129)]),
        new(409, "molten-core", [new(108286, [0, 1])], [In(1091.9, -467, -105)],
            [new(12118, 1037, -986, -182), new(11982, 1145, -1020, -186), new(12259, 898, -546, -203), new(12057, 691, -498, -214), new(12264, 587, -802, -205),
             new(12056, 748, -982, -178), new(12098, 601, -1179, -196), new(11988, 793, -998, -207), new(12018, 752, -1185, -118), new(11502, 838, -831, -232)]),
        new(249, "onyxias-lair", [new(109474, [3])], [In(29.2, -71.3, -8)], [new(10184, -11, -219, -88)]),
        new(469, "blackwing-lair", [new(108348, [1, 2, 3, 5, 13]) { Upper = [[10, 11, 12, 22], [0, 4, 14, 15, 16, 17, 18, 19, 20, 21]] }], [In(-7673, -1106.1, 397, 1)],
            [new(12435, -7571, -1090, 414, 1), new(13020, -7484, -1016, 409, 1), new(12017, -7574, -1034, 449, 2), new(11983, -7520, -1026, 449, 3), new(14601, -7358, -994, 477, 3),
             new(11981, -7408, -1031, 477, 3), new(14020, -7501, -1034, 477, 3), new(11583, -7588, -1261, 482, 3)]),
        // The way in is open ground. C'Thun's chamber is over the end of the tunnels.
        new(531, "ahnqiraj-temple", [new(109057) { Upper = [[1, 2, 22, 23, 24, 25, 26, 30, 31, 32, 34, 42, 44]] }], [In(-8231.3, 2010.6, 129, 2)],
            [new(15263, -8346, 2081, 126, 2), new(-710, -8588, 2174, -4, 1), new(15516, -8302, 1658, -30, 1), new(15510, -8085, 1197, -92, 1), new(15299, -7992, 908, -53, 1),
             new(15509, -8516, 1694, -90, 1), new(-715, -8946, 1191, -104, 1), new(15517, -9173, 2107, -65, 1), new(15727, -8579, 1986, 100, 2)]),
        // The second building is Sapphiron's lair and what is behind it, reached from the middle.
        new(533, "naxxramas", [new(110251), new(110048)], [In(3005.9, -3434.4, 294)],
            [new(15956, 3309, -3476, 287), new(15953, 3353, -3620, 261), new(15952, 3511, -3922, 300), new(15954, 2672, -3489, 261), new(15936, 2794, -3707, 277),
             new(16011, 2909, -3997, 274), new(16061, 2759, -3107, 268), new(16060, 2642, -3387, 285), new(-1121, 2521, -2955, 246), new(16028, 3256, -3230, 294),
             new(15931, 3228, -3378, 311), new(15932, 3283, -3157, 298), new(15928, 3514, -2927, 303), new(15989, 3522, -5237, 138), new(15990, 3750, -5114, 142)]),
    ];

    // Of the mountain around the Hall of Thanes only what the bridge to the round room crosses.
    static bool HallBlock(int group, int x, int y) => group != 14 || x is 2 or 3 && y is 1 or 2;

    sealed record Group(float[] Lo, float[] Hi, uint File)
    {
        // The room's id in WMOAreaTable, in its own file's header.
        public int Uid(Game game)
        {
            var b = game.File(File);
            return BitConverter.ToInt32(b, Chunks(b).First(c => c.Tag == "MOGP").At + 56);
        }
    }
    sealed record Tile(int File, double Left, double Top, double W, double H, double Z, int Stretch, int Floor, int Turn);
    readonly record struct Rect(double L, double T, double W, double H)
    {
        public bool Has(double e, double n, double slack) => e >= L - slack && e <= L + W + slack && n <= T + slack && n >= T - H - slack;
        public Rect With(Rect o)
        {
            double l = Math.Min(L, o.L), t = Math.Max(T, o.T);
            return new(l, t, Math.Max(L + W, o.L + o.W) - l, t - Math.Min(T - H, o.T - o.H));
        }
    }

    static readonly string[] Locales = ["enUS", "deDE", "esES", "esMX", "frFR", "koKR", "ptBR", "ruRU", "zhCN", "zhTW"];

    // A building where the map puts it. Its own floors start after First.
    sealed class Placed
    {
        public required Part Part;
        public required List<Group> Groups;
        public int Id, Turn, First;
        public double X, Z, Up, Slant;
        public double Left, Top; // of the plan, in this building's coordinates
        public readonly List<(int Group, int File, Rect Box)> Pictures = [];
        public readonly SortedDictionary<int, Rect> Rooms = [];

        // A point of the building -> east, north on the plan (the quarter turn).
        public (double E, double N) Turned(double x, double y) => Turn switch { 0 => (x, y), 1 => (-y, x), 2 => (-x, -y), _ => (y, -x) };
        public Rect Box(double x0, double y0, double x1, double y1)
        {
            var (a, b) = (Turned(x0, y0), Turned(x1, y1));
            return new(Math.Min(a.E, b.E), Math.Max(a.N, b.N), Math.Abs(a.E - b.E), Math.Abs(a.N - b.N));
        }
        public (double E, double N) World(double north, double west)
        {
            double e = Centre - west - X, n = north - (Centre - Z), s = Slant * Math.PI / 180;
            return (e * Math.Cos(s) - n * Math.Sin(s), e * Math.Sin(s) + n * Math.Cos(s));
        }
        public int FloorOf(int g) => First + Part.FloorOf(g, Groups[g].Lo[2]);
        // The room a spot is in: the highest that begins under it.
        public int RoomAt(Boss b)
        {
            var (e, n) = World(b.North, b.West);
            double up = b.Up - Up;
            return Rooms.Where(r => r.Value.Has(e, n, 3) && up >= Groups[r.Key].Lo[2] - 4 && up <= Groups[r.Key].Hi[2] + 4)
                .Where(r => b.Floor == 0 || FloorOf(r.Key) == b.Floor)
                .OrderByDescending(r => Groups[r.Key].Lo[2]).Select(r => r.Key).DefaultIfEmpty(-1).First();
        }
    }

    public static int Write(Game game, string repo)
    {
        var textures = game.Rows("WMOMinimapTexture").ToLookup(r => r.Int("WMOID"));
        var maps = game.Rows("Map").ToDictionary(r => r.Int("ID"));
        var names = Locales.ToDictionary(l => l, l => game.Table("WMOAreaTable", l).Values
            .ToLookup(r => (r.Int("WMOID"), r.Int("WMOGroupID")), r => r.Str("AreaName_lang")));
        var lua = new StringBuilder();
        lua.Append("-- Generated by tools/gamedata (`dotnet run --project tools/gamedata -- floors`) from the installed WoW Forever\n");
        lua.Append($"-- client's minimap pictures (wowf {game.Version}). Do not edit: run the tool again after a game update.\n");
        lua.Append("-- Floor plans of dungeons, north up, in yards from the plan's top left corner (UI/DungeonMap.lua draws them):\n");
        lua.Append("--   width, height; floors: how many, 1 the lowest; wings: their names, where they are places apart instead;\n");
        lua.Append("--   tiles = { { FileDataID, left, top, width, height, stretch (0: none), floor, the picture's quarter turns,\n");
        lua.Append("--     counterclockwise, the part of the picture shown where not all, { left, right, top, bottom }) }, ... },\n");
        lua.Append("--     the lowest room first; entrances = { { x, y, floor }, ... };\n");
        lua.Append("--   bosses = { [npc, or \"e\" and the encounter's id] = { x, y, floor } };\n");
        lua.Append("--   blanks: parts the game has no picture of, { left, top, width, height, text, npcs };\n");
        lua.Append("--   stretches: parts of the way, { x, y (where to draw who is in it), floor, boss = the one it ends with,\n");
        lua.Append("--     names = what the game calls the place, in every language; none where it has no name of its own };\n");
        lua.Append("--   ordered: the stretches follow one another; start: the one you come in by, where there is but one;\n");
        lua.Append("--   north, west: the building's world position; left, top: its place on the plan; slant: degrees the plan is off north.\n\n");
        lua.Append("local ADDON, ns = ...\n\nns.DungeonFloors = {\n");
        foreach (var d in All)
        {
            var parts = new List<Placed>();
            int floors = 0, missing = 0;
            foreach (var part in d.Parts)
            {
                var (id, groups) = Root(game.File((uint)part.Building));
                var (px, pz, up, rot) = Placement(game, (uint)maps[d.Map].Int("WdtFileDataID"), part.Building);
                double angle = rot - 90;
                int turn = (int)Math.Round(angle / 90);
                var p = new Placed { Part = part, Groups = groups, Id = id, X = px, Z = pz, Up = up, Slant = turn * 90 - angle, Turn = (turn % 4 + 4) % 4, First = floors };
                foreach (var t in textures[id])
                {
                    int g = part.Room(t.Int("GroupNum")), bx = t.Int("BlockX"), by = t.Int("BlockY");
                    if (g < 0 || g >= groups.Count || part.Skip?.Contains(g) == true || !part.Block(g, bx, by)) continue;
                    // A few pictures the table names are not in the client.
                    byte[] blp;
                    try { blp = game.File((uint)t.Int("FileDataID")); }
                    catch { missing++; continue; }
                    double w = BitConverter.ToUInt32(blp, 12) / 2.0, h = BitConverter.ToUInt32(blp, 16) / 2.0;
                    double x = groups[g].Lo[0] + bx * 128, y = groups[g].Lo[1] + by * 128;
                    p.Pictures.Add((g, t.Int("FileDataID"), p.Box(x, y, x + w, y + h)));
                    // The room as far as its pictures show it.
                    var hi = groups[g].Hi;
                    var shown = p.Box(x, y, Math.Min(x + 128, hi[0]), Math.Min(y + 128, hi[1]));
                    p.Rooms[g] = p.Rooms.TryGetValue(g, out var had) ? had.With(shown) : shown;
                }
                if (p.Pictures.Count == 0) { Console.WriteLine($"{d.Key}: no minimap pictures"); return 1; }
                floors += part.Floors;
                parts.Add(p);
            }
            // Whose building a spot is in, and on which floor.
            (Placed P, int Room, int Floor) Find(Boss b)
            {
                foreach (var p in parts) if (p.RoomAt(b) is >= 0 and var g) return (p, g, p.FloorOf(g));
                if (parts.Count > 1 || b.Floor == 0 && floors > 1) throw new InvalidDataException($"{d.Key}: {(b.Key == 0 ? "entrance" : b.Key)} at {b.North}, {b.West} is in no room");
                Console.WriteLine($"  {d.Key}: {(b.Key == 0 ? "entrance" : b.Key)} is in no room");
                return (parts[0], -1, Math.Max(1, b.Floor));
            }
            var blanks = d.Blanks.Select(b => (Blank: b, Box: parts[0].Box(b.Groups.Min(g => parts[0].Groups[g].Lo[0]), b.Groups.Min(g => parts[0].Groups[g].Lo[1]),
                b.Groups.Max(g => parts[0].Groups[g].Hi[0]), b.Groups.Max(g => parts[0].Groups[g].Hi[1])))).ToList();
            var spots = d.Entrances.Concat(d.Bosses).Select(b => (Boss: b, In: Find(b))).ToList();
            // Buildings share the plan, each in its middle.
            var bounds = parts.Select(p =>
            {
                var all = p.Rooms.Values.Concat(p == parts[0] ? blanks.Select(b => b.Box) : [])
                    .Concat(spots.Where(s => s.In.P == p).Select(s => { var (e, n) = p.World(s.Boss.North, s.Boss.West); return new Rect(e, n, 0, 0); })).ToList();
                double l = all.Min(r => r.L) - 4, t = all.Max(r => r.T) + 4;
                return new Rect(l, t, all.Max(r => r.L + r.W) + 4 - l, t - all.Min(r => r.T - r.H) + 4);
            }).ToList();
            double width = bounds.Max(b => b.W), height = bounds.Max(b => b.H);
            for (int i = 0; i < parts.Count; i++)
                (parts[i].Left, parts[i].Top) = (bounds[i].L - (width - bounds[i].W) / 2, bounds[i].T + (height - bounds[i].H) / 2);
            string At(Boss b)
            {
                var (p, _, floor) = spots.First(s => s.Boss == b).In;
                var (e, n) = p.World(b.North, b.West);
                return $"{{ {N(e - p.Left)}, {N(p.Top - n)}, {floor} }}";
            }

            // The stretches: as set, or a room name each, with one more for the unnamed rooms at the entrance.
            var stretches = new List<(string Lua, HashSet<(Placed, int)> Rooms)>();
            int start = 0;
            List<string> Named(Placed p, int g)
            {
                int uid = p.Groups[g].Uid(game);
                return Locales.SelectMany(l => names[l][(p.Id, uid)]).SelectMany(n => new[] { n, n.Trim() }).Where(n => n != "").Distinct().ToList();
            }
            string Line(Placed p, double e, double n, int floor, int boss, List<string>? called) =>
                $"{{ {N(e - p.Left)}, {N(p.Top - n)}, {floor}" + (boss != 0 ? $", boss = {boss}" : "")
                + (called != null ? $", names = {{ {string.Join(", ", called.Select(n => $"\"{n.Replace("\"", "\\\"")}\""))} }}" : "") + " }";
            if (d.Stretches != null)
            {
                start = 1;
                foreach (var s in d.Stretches)
                {
                    var p = parts[0];
                    var (e, n) = p.Turned(s.Spot.X, s.Spot.Y);
                    var called = s.NameOf >= 0 ? Named(p, s.NameOf) : null;
                    if (called?.Count == 0) { Console.WriteLine($"{d.Key}: room {s.NameOf} has no name"); return 1; }
                    stretches.Add((Line(p, e, n, p.FloorOf(s.Groups[0]), s.Boss, called), s.Groups.Select(g => (p, g)).ToHashSet()));
                }
            }
            else
            {
                var rooms = parts.SelectMany(p => p.Rooms.Keys.Select(g => (P: p, G: g, Names: Named(p, g)))).ToList();
                // A room called as the whole dungeon says nothing.
                string whole = maps[d.Map].Str("MapName_lang");
                bool Says(List<string> n) => n.Count > 0 && !n[0].Contains(whole);
                var byName = rooms.Where(r => Says(r.Names)).GroupBy(r => r.Names[0].Trim()).ToList();
                var unnamed = rooms.Where(r => !Says(r.Names)).Select(r => (r.P, r.G)).ToHashSet();
                if (byName.Count > 0)
                {
                    var door = d.Entrances.Length == 1 ? spots[0] : default;
                    if (d.Entrances.Length == 1 && (door.In.Room < 0 || unnamed.Contains((door.In.P, door.In.Room))))
                    {
                        var (e, n) = door.In.P.World(door.Boss.North, door.Boss.West);
                        stretches.Add((Line(door.In.P, e, n, door.In.Floor, 0, null), unnamed));
                    }
                    foreach (var g in byName)
                    {
                        // Drawn in its largest room.
                        var big = g.OrderByDescending(r => r.P.Rooms[r.G].W * r.P.Rooms[r.G].H).First();
                        var box = big.P.Rooms[big.G];
                        var (e, n) = (box.L + box.W / 2, box.T - box.H / 2);
                        foreach (var s in big.P.Part.Spots) if (s.Name == g.Key) (e, n) = (s.X + big.P.Left, big.P.Top - s.Y);
                        stretches.Add((Line(big.P, e, n, big.P.FloorOf(big.G), 0, g.SelectMany(r => r.Names).Distinct().ToList()), g.Select(r => (r.P, r.G)).ToHashSet()));
                    }
                    if (d.Entrances.Length == 1) start = 1 + stretches.FindIndex(s => s.Rooms.Contains((door.In.P, door.In.Room)));
                    if (d.Entrances.Length == 1 && start == 0) start = 1;
                }
            }

            lua.Append($"\t[\"{d.Key}\"] = {{\n\t\tmap = {d.Map}, width = {N(width)}, height = {N(height)}, floors = {floors}, ordered = {(d.Ordered ? "true" : "false")},{(start > 0 ? $" start = {start}," : "")}\n");
            if (d.Wings != null) lua.Append($"\t\twings = {{ {string.Join(", ", d.Wings.Select(w => $"\"{w}\""))} }},\n");
            if (parts.Count == 1)
                lua.Append($"\t\tnorth = {N(Centre - parts[0].Z)}, west = {N(Centre - parts[0].X)}, left = {N(parts[0].Left)}, top = {N(parts[0].Top)}, slant = {N(parts[0].Slant)},\n");
            lua.Append($"\t\tentrances = {{ {string.Join(", ", d.Entrances.Select(At))} }},\n\t\tbosses = {{\n");
            foreach (var b in d.Bosses) lua.Append($"\t\t\t{(b.Key < 0 ? $"e{-b.Key}" : $"[{b.Key}]")} = {At(b)},\n");
            lua.Append("\t\t},\n\t\tblanks = {\n");
            foreach (var (b, r) in blanks)
                lua.Append($"\t\t\t{{ {N(r.L - parts[0].Left)}, {N(parts[0].Top - r.T)}, {N(r.W)}, {N(r.H)}, text = \"{b.Text}\", npcs = {{ {string.Join(", ", b.Npcs)} }} }},\n");
            lua.Append("\t\t},\n\t\tstretches = {\n");
            foreach (var s in stretches) lua.Append($"\t\t\t{s.Lua},\n");
            lua.Append("\t\t},\n\t\ttiles = {\n");
            var tiles = parts.SelectMany(p => p.Pictures.Select(t => new Tile(t.File, t.Box.L - p.Left, p.Top - t.Box.T, t.Box.W, t.Box.H, p.Groups[t.Group].Lo[2],
                stretches.FindIndex(s => s.Rooms.Contains((p, t.Group))) + 1, p.FloorOf(t.Group), p.Turn))).ToList();
            foreach (var t in tiles.OrderBy(t => t.Z).ThenBy(t => t.File))
                lua.Append($"\t\t\t{{ {t.File}, {N(t.Left)}, {N(t.Top)}, {N(t.W)}, {N(t.H)}, {t.Stretch}, {t.Floor}, {t.Turn} }},\n");
            lua.Append("\t\t},\n\t},\n");
            Console.WriteLine($"{d.Key}: {tiles.Count} pictures, {floors} floors, {stretches.Count} stretches, {width:0}x{height:0} yd" + (missing > 0 ? $", {missing} pictures missing" : ""));
        }
        foreach (var g in Open) WriteGround(game, lua, g, maps[g.Map]);
        lua.Append("}\n");
        File.WriteAllText(Path.Combine(repo, "addon", "AzerothRoute", "Dungeons", "Floors.lua"), lua.ToString());
        return 0;
    }

    const double MapTile = 1600.0 / 3, Chunk = MapTile / 16; // yards

    static void WriteGround(Game game, StringBuilder lua, Ground g, DBCDRow map)
    {
        double width = g.West - g.East, height = g.North - g.South;
        var areas = Locales.ToDictionary(l => l, l => game.Table("AreaTable", l));
        string whole = map.Str("MapName_lang");
        var own = areas["enUS"].Values.Where(a => a.Str("AreaName_lang") == whole).Select(a => a.Int("ID")).ToHashSet();
        var tiles = new List<string>();
        var ground = new SortedDictionary<int, List<(double X, double Y)>>(); // an area -> the middles of its chunks
        var wdt = game.File((uint)map.Int("WdtFileDataID"));
        int maid = Chunks(wdt).First(c => c.Tag == "MAID").At;
        for (int i = 0; i < 4096; i++)
        {
            // The tile's corner on the plan, and what of it is inside.
            double left = g.West - (32 - i % 64) * MapTile, top = g.North - (32 - i / 64) * MapTile;
            double l = Math.Max(0, left), t = Math.Max(0, top), r = Math.Min(width, left + MapTile), b = Math.Min(height, top + MapTile);
            uint adt = BitConverter.ToUInt32(wdt, maid + i * 32), picture = BitConverter.ToUInt32(wdt, maid + i * 32 + 28);
            if (l >= r || t >= b || adt == 0 || picture == 0) continue;
            string Part(double v) => Math.Round(v / MapTile, 4).ToString(CultureInfo.InvariantCulture);
            tiles.Add($"{{ {picture}, {N(l)}, {N(t)}, {N(r - l)}, {N(b - t)}, 0, 1, 0, {{ {Part(l - left)}, {Part(r - left)}, {Part(t - top)}, {Part(b - top)} }} }}");
            var terrain = game.File(adt);
            foreach (var (tag, at, _) in Chunks(terrain))
            {
                if (tag != "MCNK") continue;
                int area = BitConverter.ToInt32(terrain, at + 0x34);
                double x = left + (BitConverter.ToInt32(terrain, at + 4) + 0.5) * Chunk, y = top + (BitConverter.ToInt32(terrain, at + 8) + 0.5) * Chunk;
                if (x < 0 || y < 0 || x > width || y > height || !areas["enUS"].TryGetValue(area, out var row) || !own.Contains(row.Int("ParentAreaID"))) continue;
                if (whole.Contains(row.Str("AreaName_lang"))) continue; // (called as the whole dungeon: it says nothing)
                if (!ground.TryGetValue(area, out var list)) ground[area] = list = [];
                list.Add((x, y));
            }
        }
        string At(Boss b) => $"{{ {N(g.West - b.West)}, {N(g.North - b.North)}, 1 }}";
        lua.Append($"\t[\"{g.Key}\"] = {{\n\t\tmap = {g.Map}, width = {N(width)}, height = {N(height)}, floors = 1, ordered = false,\n");
        lua.Append($"\t\tnorth = {N(g.North)}, west = {N(g.West)}, left = 0, top = 0, slant = 0,\n");
        lua.Append($"\t\tentrances = {{ {string.Join(", ", g.Entrances.Select(At))} }},\n\t\tbosses = {{\n");
        foreach (var b in g.Bosses) lua.Append($"\t\t\t{(b.Key < 0 ? $"e{-b.Key}" : $"[{b.Key}]")} = {At(b)},\n");
        lua.Append("\t\t},\n\t\tblanks = {\n\t\t},\n\t\tstretches = {\n");
        foreach (var (area, spots) in ground)
        {
            // Drawn on the area's own ground, the nearest to its middle.
            double mx = spots.Average(s => s.X), my = spots.Average(s => s.Y);
            var (x, y) = spots.OrderBy(s => (s.X - mx) * (s.X - mx) + (s.Y - my) * (s.Y - my)).First();
            var called = Locales.Where(l => areas[l].ContainsKey(area)).Select(l => areas[l][area].Str("AreaName_lang")).SelectMany(n => new[] { n, n.Trim() }).Where(n => n != "").Distinct();
            lua.Append($"\t\t\t{{ {N(x)}, {N(y)}, 1, names = {{ {string.Join(", ", called.Select(n => $"\"{n.Replace("\"", "\\\"")}\""))} }} }},\n");
        }
        lua.Append("\t\t},\n\t\ttiles = {\n");
        foreach (var t in tiles) lua.Append($"\t\t\t{t},\n");
        lua.Append("\t\t},\n\t},\n");
        Console.WriteLine($"{g.Key}: {tiles.Count} pictures of terrain, {ground.Count} stretches, {width:0}x{height:0} yd");
    }

    static string N(double v) => Math.Round(v, 1).ToString(CultureInfo.InvariantCulture);

    static IEnumerable<(string Tag, int At, int Size)> Chunks(byte[] b)
    {
        for (int o = 0; o + 8 <= b.Length;)
        {
            int size = BitConverter.ToInt32(b, o + 4);
            yield return (new string([(char)b[o + 3], (char)b[o + 2], (char)b[o + 1], (char)b[o]]), o + 8, size);
            o += 8 + size;
        }
    }

    static float[] Vec(byte[] b, int at) => [BitConverter.ToSingle(b, at), BitConverter.ToSingle(b, at + 4), BitConverter.ToSingle(b, at + 8)];

    // A building's id (WMOMinimapTexture's WMOID) and its rooms' bounds.
    static (int Id, List<Group> Groups) Root(byte[] b)
    {
        int id = 0;
        var groups = new List<Group>();
        var files = Chunks(b).Where(c => c.Tag == "GFID").Select(c => c.At).DefaultIfEmpty(-1).First();
        foreach (var (tag, at, size) in Chunks(b))
        {
            if (tag == "MOHD") id = BitConverter.ToInt32(b, at + 32);
            if (tag == "MOGI") for (int i = 0; i < size / 32; i++) groups.Add(new(Vec(b, at + i * 32 + 4), Vec(b, at + i * 32 + 16), files < 0 ? 0 : BitConverter.ToUInt32(b, files + i * 4)));
        }
        return (id, groups);
    }

    // Where the map puts the building: east and south from the map's corner, its height, and its turn in degrees.
    static (double X, double Z, double Up, double Rot) Placement(Game game, uint wdt, int building)
    {
        var root = game.File(wdt);
        var files = new List<byte[]> { root };
        foreach (var (tag, at, size) in Chunks(root))
            if (tag == "MAID")
                for (int i = 0; i < size / 32; i++)
                    if (BitConverter.ToUInt32(root, at + i * 32 + 4) is var obj and not 0) files.Add(game.File(obj));
        foreach (var b in files)
            foreach (var (tag, at, size) in Chunks(b))
                if (tag == "MODF")
                    for (int p = at; p + 64 <= at + size; p += 64)
                        if (BitConverter.ToInt32(b, p) == building)
                        {
                            var pos = Vec(b, p + 8);
                            // A map that is one building puts it at zero, which is the middle of the world.
                            if (pos[0] == 0 && pos[2] == 0) return (Centre, Centre, pos[1], Vec(b, p + 20)[1]);
                            return (pos[0], pos[2], pos[1], Vec(b, p + 20)[1]);
                        }
        throw new InvalidDataException($"building {building} is not on the map of WDT {wdt}");
    }
}
