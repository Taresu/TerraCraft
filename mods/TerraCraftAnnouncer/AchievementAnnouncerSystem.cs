using System;
using System.Linq;
using Microsoft.Xna.Framework;
using Terraria;
using Terraria.Achievements;
using Terraria.ID;
using Terraria.ModLoader;

namespace TerraCraftAnnouncer;

public sealed class AchievementAnnouncerSystem : ModSystem
{
    internal const int EnterWorldDelayTicks = 300; // ~5 seconds after entering a world
    private const int SafPushDebounceTicks = 120;  // ~2 seconds after unlocking an achievement
    private const int SafPushCooldownTicks = 600;  // ~10 seconds minimum between pushes

    private sealed class SilentChatCommandCaller : CommandCaller
    {
        public CommandType CommandType => CommandType.Chat;
        public Player Player => Main.LocalPlayer;
        public void Reply(string text, Color color = default) { }
    }

    private static readonly SilentChatCommandCaller SafCaller = new();
    private static int pendingSafPushTicks = -1;
    private static int safPushCooldownTicks;

    public override void OnModLoad()
    {
        if (Main.dedServ || Main.Achievements is null)
        {
            return;
        }

        Main.Achievements.OnAchievementCompleted += HandleAchievementCompleted;
    }

    public override void OnModUnload()
    {
        pendingSafPushTicks = -1;
        safPushCooldownTicks = 0;

        if (Main.dedServ || Main.Achievements is null)
        {
            return;
        }

        Main.Achievements.OnAchievementCompleted -= HandleAchievementCompleted;
    }

    public override void OnWorldUnload()
    {
        pendingSafPushTicks = -1;
        safPushCooldownTicks = 0;
        TerraCraftAnnouncer.ClearAnnounced();
    }

    internal static void ScheduleSafPush(int delayTicks)
    {
        if (Main.dedServ || !ModLoader.HasMod("FixedAchievements"))
        {
            return;
        }

        if (pendingSafPushTicks < 0 || delayTicks < pendingSafPushTicks)
        {
            pendingSafPushTicks = delayTicks;
        }
    }

    public override void PostUpdateEverything()
    {
        if (Main.dedServ || Main.gameMenu || Main.LocalPlayer is null || !Main.LocalPlayer.active)
        {
            return;
        }

        if (safPushCooldownTicks > 0)
        {
            safPushCooldownTicks--;
        }

        if (pendingSafPushTicks > 0)
        {
            pendingSafPushTicks--;
            return;
        }

        if (pendingSafPushTicks == 0 && safPushCooldownTicks == 0)
        {
            pendingSafPushTicks = -1;
            safPushCooldownTicks = SafPushCooldownTicks;
            TryRunSafPush();
        }
    }

    private void TryRunSafPush()
    {
        if (!ModLoader.TryGetMod("FixedAchievements", out Mod fixedAchievements))
        {
            return;
        }

        try
        {
            // CommandLoader.GetCommand is internal to tModLoader, so look the command up through the public API.
            ModCommand safCommand = fixedAchievements.GetContent<ModCommand>()
                .FirstOrDefault(command => string.Equals(command.Command, "saf", StringComparison.OrdinalIgnoreCase));
            safCommand?.Action(SafCaller, "/saf push", new[] { "push" });
        }
        catch (Exception ex)
        {
            Mod.Logger.Warn($"Auto /saf push failed: {ex.Message}");
        }
    }

    private void HandleAchievementCompleted(Achievement achievement)
    {
        if (achievement is null || Main.dedServ)
        {
            return;
        }

        ScheduleSafPush(SafPushDebounceTicks);

        if (Main.netMode == NetmodeID.MultiplayerClient && Mod is TerraCraftAnnouncer announcer)
        {
            announcer.SendAchievementUnlocked(achievement.Name);
        }
    }
}

public sealed class AchievementAnnouncerPlayer : ModPlayer
{
    public override void OnEnterWorld()
    {
        if (!Main.dedServ)
        {
            AchievementAnnouncerSystem.ScheduleSafPush(AchievementAnnouncerSystem.EnterWorldDelayTicks);
        }
    }

    public override void PlayerDisconnect()
    {
        if (Main.netMode == NetmodeID.Server)
        {
            TerraCraftAnnouncer.ClearPlayer(Player.whoAmI);
        }
    }
}
