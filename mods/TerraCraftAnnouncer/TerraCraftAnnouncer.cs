using System;
using System.Collections.Generic;
using System.IO;
using System.Text.RegularExpressions;
using Microsoft.Xna.Framework;
using Terraria;
using Terraria.Chat;
using Terraria.ID;
using Terraria.Localization;
using Terraria.ModLoader;

namespace TerraCraftAnnouncer;

public sealed class TerraCraftAnnouncer : Mod
{
    internal enum PacketType : byte
    {
        AchievementUnlocked = 1,
    }

    private static readonly Regex ValidAchievementName = new("^[A-Za-z0-9_]{1,64}$", RegexOptions.Compiled);
    private static readonly Color AnnouncementColor = new(242, 193, 78);
    private static readonly Dictionary<int, HashSet<string>> AnnouncedByPlayer = new();

    public override void Unload()
    {
        ClearAnnounced();
    }

    internal static void ClearAnnounced()
    {
        AnnouncedByPlayer.Clear();
    }

    internal static void ClearPlayer(int whoAmI)
    {
        AnnouncedByPlayer.Remove(whoAmI);
    }

    internal void SendAchievementUnlocked(string achievementName)
    {
        if (Main.netMode != NetmodeID.MultiplayerClient)
        {
            return;
        }

        if (string.IsNullOrEmpty(achievementName) || !ValidAchievementName.IsMatch(achievementName))
        {
            return;
        }

        ModPacket packet = GetPacket();
        packet.Write((byte)PacketType.AchievementUnlocked);
        packet.Write(achievementName);
        packet.Send();
    }

    public override void HandlePacket(BinaryReader reader, int whoAmI)
    {
        byte packetType = reader.ReadByte();
        if (packetType != (byte)PacketType.AchievementUnlocked || Main.netMode != NetmodeID.Server)
        {
            return;
        }

        string achievementName = reader.ReadString();
        if (whoAmI < 0 || whoAmI >= Main.maxPlayers)
        {
            return;
        }

        Player player = Main.player[whoAmI];
        if (player is null || !player.active)
        {
            return;
        }

        if (string.IsNullOrEmpty(achievementName) || !ValidAchievementName.IsMatch(achievementName))
        {
            return;
        }

        string localizationKey = $"Achievements.{achievementName}_Name";
        if (!Language.Exists(localizationKey))
        {
            return;
        }

        if (!AnnouncedByPlayer.TryGetValue(whoAmI, out HashSet<string> announced))
        {
            announced = new HashSet<string>();
            AnnouncedByPlayer[whoAmI] = announced;
        }

        if (!announced.Add(achievementName))
        {
            return;
        }

        NetworkText achievementText = NetworkText.FromKey(localizationKey);
        NetworkText message = NetworkText.FromKey("Mods.TerraCraftAnnouncer.Announcement", player.name, achievementText);
        ChatHelper.BroadcastChatMessage(message, AnnouncementColor);
        // The broadcast only reaches players; the dashboard reads the server console.
        Console.WriteLine(message.ToString());
    }
}
