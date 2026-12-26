# Raspberry Pi 4 karaoke machine: plug it into a TV over HDMI, and phones on
# the same network queue songs from the QR code on the splash screen.
#
# Build an SD card image (needs an aarch64-linux builder):
#   nix build .#nixosConfigurations.KaraokePi4.config.system.build.sdImage
# Update a running Pi over SSH:
#   nixos-rebuild switch --flake .#KaraokePi4 --target-host jslee@karaokepi4.local --sudo
{
  lib,
  modulesPath,
  ...
}:

{
  imports = [
    "${modulesPath}/installer/sd-card/sd-image-aarch64.nix"
    ../modules/pikaraoke.nix
  ];

  services.pikaraoke = {
    enable = true;
    openFirewall = true;
    # Splash screen fullscreen on the HDMI output, sound through the TV.
    kiosk.enable = true;
    # Shown on the splash screen; easier to type than the Pi's IP address.
    url = "http://karaokepi4.local:5555";
    songs = [
      {
        title = "Jamie Paige - BIRDBRAIN";
        # Autastic Karaoke's off-vocal version.
        youtubeId = "QCO-vmqdFE0";
      }
    ];
  };

  networking = {
    hostName = "karaokepi4";
    # Join Wi-Fi with `nmcli device wifi connect <SSID> --ask`; Ethernet just works.
    networkmanager.enable = true;
  };

  # Answer karaokepi4.local on the LAN.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
    };
  };

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
  };

  users.users.jslee = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCxI0CRq0bFG6/tjdRm+vQOMhGJ6Fi12QK0WH0PGP6kB7LRVZ1xPs1xpWmkPyVLCtJP//Glq4PR0Q+fzIv0kGAxMJdvu4su5qoMPV0HcuMP0xx6Xosvk0I7deHNBf5wuvoN42vF/AB1r8JdXzaCLCnW/PwqQ1GBLdi0Aj6MeFwgJhK7z9lfjm0uSoxAYvZ5Zs4WrBSXv7KwLIJBRVbTS5r9BYgeZRZ4dDSDPwAcE0AhtrdYZ/xyOpnb7+3z6d7/+2cJ354WUp+7P/744JPwbb0cAplYdaDqdTHmCFDCkvNfs3MVPlLwx5yiF21PNtCW7Ikv64WHCJ0uFkNckaHplLGmEQ3xH/BegCh+ZS4/DtgGuYbYwR9ui3H8nJ2byqemhbc/koN8cj1y0P+BhNvfavt2pqc0h1vFV9tOji0bp7RbKxXopXYu3U8OwWkur9bqpOvOzkGhjM05vzapkrfzTHyxCw3qewMOHBINfvSdhAvz+9HZruSOH/6YPjKlWSgexEs="
    ];
  };
  security.sudo.wheelNeedsPassword = false;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "@wheel" ];
  };

  # 1-2 GB Pis run out of memory transcoding while Chromium plays video.
  zramSwap.enable = true;

  # Write the image straight to the card with dd, no unzstd step.
  sdImage.compressImage = false;
  # The SD image profile pulls in ZFS, which nothing here uses.
  boot.supportedFilesystems.zfs = lib.mkForce false;

  time.timeZone = "America/Los_Angeles";

  system.stateVersion = "26.05";
}
