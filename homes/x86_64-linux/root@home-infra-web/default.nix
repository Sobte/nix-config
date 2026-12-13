{ catteryNs, namespace, ... }:
{
  ${namespace}.cli-apps.orca-remote.enable = true;

  ${catteryNs} = {
    room.container.enable = true;
  };

}
