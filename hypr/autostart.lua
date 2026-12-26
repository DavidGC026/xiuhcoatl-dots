hl.on("hyprland.start", function()
  if os.getenv("XIUH_LAB") == "1" then
    hl.exec_cmd([["$HOME/.local/bin/xiuhcoatl" start]])
    return
  end
  -- Unlock the GNOME collection used by Brave when the session starts.
  hl.exec_cmd([[test ! -x "$HOME/.local/bin/dvg-default-keyring-tpm" || /usr/bin/systemd-cat -t dvg-default-keyring-tpm "$HOME/.local/bin/dvg-default-keyring-tpm" unlock]])
  -- Deliver the Hyprland session environment to the KWallet daemon started by PAM.
  hl.exec_cmd("test ! -x /usr/lib/pam_kwallet_init || /usr/lib/pam_kwallet_init")
  -- Use the sealed wallet key when PAM did not receive a login password.
  hl.exec_cmd([[test ! -x "$HOME/.local/bin/dvg-kwallet-tpm" || "$HOME/.local/bin/dvg-kwallet-tpm" unlock]])
  hl.exec_cmd("wl-paste --type text --watch cliphist store")
  hl.exec_cmd("wl-paste --type image --watch cliphist store")
  hl.exec_cmd([["$HOME/.local/bin/xiuhcoatl" start]])
end)
