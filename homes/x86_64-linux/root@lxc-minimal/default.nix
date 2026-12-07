{ catteryNs, ... }:
{
  home.stateVersion = "27.05";

  ${catteryNs} = {
    room.container.enable = true;
    # convenient to check specifications during first installation
    cli-apps.tool = {
      fastfetch.enable = true;
      speedtest.enable = true;
    };
  };

}
