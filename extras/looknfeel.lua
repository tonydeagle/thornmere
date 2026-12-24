
-- BEGIN Thornmere
do
  local file = io.open(os.getenv("HOME") .. "/.local/state/omarchy/current/theme.name", "r")
  if file then
    local theme = file:read("*l")
    file:close()
    if theme == "thornmere" or theme == "thornmere-nocturne" then
      hl.config({
        general = { border_size = 1, gaps_in = 4, gaps_out = 8 },
        decoration = { rounding = 0 },
      })
      o.window({ tag = "terminal" }, { opacity = "1 1" })
    end
  end
end
-- END Thornmere
