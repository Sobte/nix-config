{ catteryNs, ... }:
{
  home.stateVersion = "27.05";

  ${catteryNs} = {
    room.server.enable = true;
    # convenient to check specifications during first installation
    cli-apps.tool = {
      fastfetch.enable = true;
      speedtest.enable = true;
    };
  };

}
