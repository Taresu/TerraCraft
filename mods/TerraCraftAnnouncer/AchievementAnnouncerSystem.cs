using Terraria;
using Terraria.Achievements;
using Terraria.ID;
using Terraria.ModLoader;

namespace TerraCraftAnnouncer;

public sealed class AchievementAnnouncerSystem : ModSystem
{
    public override void OnLoad()
    {
        if (Main.dedServ || Main.Achievements is null)
        {
            return;
        }

        Main.Achievements.OnAchievementCompleted += HandleAchievementCompleted;
    }

    public override void OnUnload()
    {
        if (Main.dedServ || Main.Achievements is null)
        {
            return;
        }

        Main.Achievements.OnAchievementCompleted -= HandleAchievementCompleted;
    }

    public override void OnWorldUnload()
    {
        TerraCraftAnnouncer.ClearAnnounced();
    }

    private void HandleAchievementCompleted(Achievement achievement)
    {
        if (achievement is null || Main.netMode != NetmodeID.MultiplayerClient)
        {
            return;
        }

        if (Mod is TerraCraftAnnouncer announcer)
        {
            announcer.SendAchievementUnlocked(achievement.Name);
        }
    }
}

public sealed class AchievementAnnouncerPlayer : ModPlayer
{
    public override void PlayerDisconnect()
    {
        if (Main.netMode == NetmodeID.Server)
        {
            TerraCraftAnnouncer.ClearPlayer(Player.whoAmI);
        }
    }
}
