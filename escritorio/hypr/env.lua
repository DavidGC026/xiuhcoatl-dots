hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

-- La sesión debe resolver el comando personal también fuera de una shell de login.
pcall(function()
  local localbin = os.getenv("HOME") .. "/.local/bin"
  local path = os.getenv("PATH") or "/usr/local/bin:/usr/bin"
  if path:sub(1, #localbin + 1) ~= localbin .. ":" then
    hl.env("PATH", localbin .. ":" .. path)
  end
end)
